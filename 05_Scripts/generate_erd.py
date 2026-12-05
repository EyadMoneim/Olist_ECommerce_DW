#!/usr/bin/env python3
"""Generate the ERD diagrams for the Olist warehouse directly from the DDL.

Outputs into 04_Documentation/:
  Olist_ERD_overview.svg / .png   all four schemas, tables without columns
  Olist_ERD_core.svg     / .png   typed relational layer with columns and keys
  Olist_ERD_mart.svg     / .png   star schema with columns and keys

Requires Graphviz (`dot`) on PATH.  Usage: python3 05_Scripts/generate_erd.py
The diagrams are regenerated from the DDL, so they cannot drift from the script.
"""

import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ddl_model import parse  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DDL = os.path.join(ROOT, "04_Documentation", "Olist_SQL_Server_Implementation_v2.sql")
OUT = os.path.join(ROOT, "04_Documentation")

SCHEMA_STYLE = {
    "audit": ("#5a5a5a", "#ececec"),
    "raw": ("#8a8a8a", "#f7f7f7"),
    "core": ("#1f4e79", "#dce9f5"),
    "mart": ("#2e6b30", "#e2f0e2"),
}
SCHEMA_TITLE = {
    "audit": "audit — run log and rejected rows",
    "raw": "raw — one text staging table per source CSV",
    "core": "core — typed relational layer (PK/FK enforced)",
    "mart": "mart — star schema (dimensions and facts)",
}


def esc(text):
    return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def column_label(t, col, show_columns):
    marks = []
    if col.name in t.primary_key:
        marks.append("PK")
    if col.name in t.fk_columns:
        marks.append("FK")
    if col.name in [c for u in t.uniques for c in u] and "PK" not in marks:
        marks.append("UQ")
    suffix = f' <FONT COLOR="#666666">{esc(col.sql_type)}{" " + " ".join(marks) if marks else ""}</FONT>'
    if not col.nullable:
        suffix += ' <FONT COLOR="#666666">NOT NULL</FONT>'
    if "PK" in marks:
        return f'<TR><TD ALIGN="LEFT" PORT="{col.name}"><B>{esc(col.name)}</B>{suffix}</TD></TR>'
    return f'<TR><TD ALIGN="LEFT" PORT="{col.name}">{esc(col.name)}{suffix}</TD></TR>'


def node_def(t, show_columns):
    stroke, fill = SCHEMA_STYLE[t.schema]
    rows = [
        f'<TR><TD BGCOLOR="{stroke}" ALIGN="LEFT">'
        f'<FONT COLOR="white"><B>{esc(t.full_name)}</B></FONT></TD></TR>'
    ]
    if show_columns:
        rows += [column_label(t, c, show_columns) for c in t.columns]
    label = (
        f'<<TABLE BORDER="0" CELLBORDER="1" CELLSPACING="0" CELLPADDING="3" BGCOLOR="{fill}">'
        + "".join(rows)
        + "</TABLE>>"
    )
    return f'"{t.full_name}" [label={label}];'


def build_dot(tables, by_key, schemas, show_columns, rankdir, skip_schema_edges=()):
    lines = [
        "digraph erd {",
        f'  graph [rankdir={rankdir}, fontname="Helvetica", fontsize=11, nodesep=0.30,'
        ' ranksep=0.55, pad=0.25, compound=true];',
        '  node [shape=plaintext, fontname="Helvetica", fontsize=9, margin=0];',
        '  edge [color="#606060", penwidth=1.0, arrowsize=0.75, fontname="Helvetica", fontsize=8];',
    ]
    for schema in schemas:
        stroke, _ = SCHEMA_STYLE[schema]
        lines.append(f'  subgraph cluster_{schema} {{')
        lines.append(f'    label=<<B>{esc(SCHEMA_TITLE[schema])}</B>>;')
        lines.append(f'    fontsize=13; fontcolor="{stroke}"; style="rounded"; color="{stroke}";')
        lines.append('    penwidth=1.6; margin=14;')
        for t in tables:
            if t.schema == schema:
                lines.append("    " + node_def(t, show_columns))
        lines.append("  }")
    for t in tables:
        for fk in t.fks:
            if fk.ref_key not in by_key or by_key[fk.ref_key].schema not in schemas:
                continue
            if t.schema in skip_schema_edges:
                continue
            attrs = ['dir="both"', 'arrowtail="crow"', 'arrowhead="none"']
            if show_columns:
                src = ":".join(f'"{t.full_name}":{c}' for c in fk.columns)
                dst = ":".join(f'"{by_key[fk.ref_key].full_name}":{c}' for c in fk.ref_columns)
                lines.append(f"  {src} -> {dst} [{', '.join(attrs)}];")
            else:
                lines.append(
                    f'  "{t.full_name}" -> "{by_key[fk.ref_key].full_name}" [{", ".join(attrs)}];'
                )
    lines.append("}")
    return "\n".join(lines)


def render(dot_src, stem):
    dot_path = os.path.join(OUT, stem + ".dot")
    with open(dot_path, "w", encoding="utf-8") as fh:
        fh.write(dot_src)
    for fmt, extra in (("svg", []), ("png", ["-Gdpi=140"])):
        target = os.path.join(OUT, f"{stem}.{fmt}")
        subprocess.run(["dot", f"-T{fmt}", dot_path, "-o", target, *extra], check=True)
        print(f"  wrote {os.path.relpath(target, ROOT)}")
    os.remove(dot_path)


def main():
    with open(DDL, encoding="utf-8") as fh:
        tables, by_key = parse(fh.read())
    print(f"Rendering ERD for {len(tables)} tables")
    overview = build_dot(
        tables, by_key, ["audit", "raw", "core", "mart"], False, "LR", skip_schema_edges=("raw",)
    )
    overview = overview.replace(
        "digraph erd {",
        'digraph erd {\n  labelloc="b";\n  fontsize=10;\n'
        '  label="Each of the nine raw staging tables also carries ETLRunID -> audit.ETLRun; '
        'those identical lineage edges are left out of this overview to keep it readable.";',
    )
    render(overview, "Olist_ERD_overview")
    render(build_dot(tables, by_key, ["core"], True, "LR"), "Olist_ERD_core")
    render(build_dot(tables, by_key, ["mart"], True, "LR"), "Olist_ERD_mart")


if __name__ == "__main__":
    main()
