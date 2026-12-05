"""Parse the Olist SQL Server DDL script into a small table / column / key model.

The parser is deliberately narrow: it understands exactly the subset of T-SQL
used by 04_Documentation/Olist_SQL_Server_Implementation_v2.sql (CREATE TABLE
with inline column constraints plus table-level CONSTRAINT clauses).  It is used
by validate_ddl.py (checks) and generate_erd.py (diagrams) so that both read the
same source of truth: the DDL itself.
"""

import re

TABLE_RE = re.compile(
    r"CREATE TABLE\s+(?P<schema>\w+)\.(?P<name>\w+)\s*\((?P<body>.*?)\n\);",
    re.S,
)
COLUMN_RE = re.compile(
    r"^(?P<name>\w+)\s+(?P<type>[A-Za-z_][A-Za-z0-9_]*"
    r"(?:\s*\(\s*(?:\d+|MAX)\s*(?:,\s*\d+\s*)?\))?)\s*(?P<rest>.*)$",
    re.S,
)
CONSTRAINT_RE = re.compile(r"^CONSTRAINT\s+(?P<cname>\w+)\s+(?P<rest>.*)$", re.S)
FK_RE = re.compile(
    r"FOREIGN KEY\s*\((?P<cols>[^)]*)\)\s*REFERENCES\s+(?P<rschema>\w+)\.(?P<rtable>\w+)\s*\((?P<rcols>[^)]*)\)",
    re.S,
)
PK_RE = re.compile(r"PRIMARY KEY\s*\((?P<cols>[^)]*)\)", re.S)
UQ_RE = re.compile(r"UNIQUE\s*\((?P<cols>[^)]*)\)", re.S)
DEFAULT_RE = re.compile(r"DEFAULT\s*\((?P<expr>[^)]*)\)", re.S)


def _split_top_level(body):
    """Split a CREATE TABLE body on commas that are not inside parentheses."""
    parts, depth, cur = [], 0, ""
    for ch in body:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append(cur)
            cur = ""
        else:
            cur += ch
    if cur.strip():
        parts.append(cur)
    return [p.strip() for p in parts if p.strip()]


def _cols(text):
    return [c.strip() for c in text.split(",") if c.strip()]


class Column:
    def __init__(self, name, sql_type, nullable, pk=False, unique=False, default=None):
        self.name = name
        self.sql_type = sql_type
        self.nullable = nullable
        self.pk = pk
        self.unique = unique
        self.default = default

    @property
    def base_type(self):
        return re.sub(r"\s*\(.*\)$", "", self.sql_type).upper()

    def __repr__(self):
        return f"<Column {self.name} {self.sql_type}>"


class ForeignKey:
    def __init__(self, name, columns, ref_schema, ref_table, ref_columns):
        self.name = name
        self.columns = columns
        self.ref_schema = ref_schema
        self.ref_table = ref_table
        self.ref_columns = ref_columns

    @property
    def ref_key(self):
        return (self.ref_schema, self.ref_table)


class Table:
    def __init__(self, schema, name):
        self.schema = schema
        self.name = name
        self.columns = []
        self.primary_key = []
        self.uniques = []
        self.fks = []
        self.indexes = []

    @property
    def key(self):
        return (self.schema, self.name)

    @property
    def full_name(self):
        return f"{self.schema}.{self.name}"

    def column(self, name):
        for c in self.columns:
            if c.name.lower() == name.lower():
                return c
        return None

    @property
    def fk_columns(self):
        out = []
        for fk in self.fks:
            out.extend(fk.columns)
        return out

    def __repr__(self):
        return f"<Table {self.full_name} cols={len(self.columns)}>"


def parse(sql_text):
    """Return (ordered list of Table, dict key -> Table)."""
    tables, by_key = [], {}
    for m in TABLE_RE.finditer(sql_text):
        t = Table(m.group("schema"), m.group("name"))
        for part in _split_top_level(m.group("body")):
            cm = CONSTRAINT_RE.match(part)
            if cm:
                cname, rest = cm.group("cname"), cm.group("rest")
                fk = FK_RE.search(rest)
                if fk:
                    t.fks.append(
                        ForeignKey(
                            cname,
                            _cols(fk.group("cols")),
                            fk.group("rschema"),
                            fk.group("rtable"),
                            _cols(fk.group("rcols")),
                        )
                    )
                    continue
                pk = PK_RE.search(rest)
                if pk:
                    t.primary_key = _cols(pk.group("cols"))
                    continue
                uq = UQ_RE.search(rest)
                if uq:
                    t.uniques.append(_cols(uq.group("cols")))
                    continue
                continue
            col = COLUMN_RE.match(part)
            if not col:
                raise ValueError(f"unparsed table element in {t.full_name}: {part!r}")
            rest = col.group("rest")
            default = DEFAULT_RE.search(rest)
            c = Column(
                col.group("name"),
                re.sub(r"\s+", "", col.group("type")),
                nullable=not re.search(r"NOT\s+NULL", rest, re.I),
                pk=bool(re.search(r"PRIMARY\s+KEY", rest, re.I)),
                unique=bool(re.search(r"(?<!PRIMARY )\bUNIQUE\b", rest, re.I)),
                default=default.group("expr").strip() if default else None,
            )
            t.columns.append(c)
            if c.pk:
                t.primary_key.append(c.name)
            if c.unique:
                t.uniques.append([c.name])
        tables.append(t)
        by_key[t.key] = t

    for m in re.finditer(
        r"CREATE\s+(?:UNIQUE\s+)?INDEX\s+(?P<name>\w+)\s+ON\s+(?P<schema>\w+)\.(?P<name2>\w+)",
        sql_text,
        re.I,
    ):
        key = (m.group("schema"), m.group("name2"))
        if key in by_key:
            by_key[key].indexes.append(m.group("name"))

    return tables, by_key
