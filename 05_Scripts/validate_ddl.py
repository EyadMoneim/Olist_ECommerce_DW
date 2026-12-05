#!/usr/bin/env python3
"""Static validation of the Olist DDL against itself and against the source CSVs.

Checks performed (no SQL Server required):
  1. every table has a primary key, no duplicate object names;
  2. every FK points at a table and columns that exist, are created earlier in
     the script, and are a PK or UNIQUE key of the referenced table (SQL Server
     error 1753 if not);
  3. FK column types match the referenced column types (SQL Server error 1753);
  4. raw staging columns match each CSV header exactly, in the same order;
  5. every CSV column is either mapped into a typed table or listed as an
     intentional omission (no invented source columns);
  6. NOT NULL columns have no blank values in the CSV snapshot;
  7. DECIMAL precision/scale and character widths fit the observed values.

Usage:  python3 05_Scripts/validate_ddl.py
Exit code 0 = all checks passed, 1 = at least one finding.
"""

import csv
import decimal
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from ddl_model import parse  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DDL = os.path.join(ROOT, "04_Documentation", "Olist_SQL_Server_Implementation_v2.sql")
DATA = os.path.join(ROOT, "01_Source_Data")

# CSV column -> (typed table, typed column).  Anything not listed here must be
# named in INTENTIONAL_OMISSIONS below.
MAPPING = {
    "olist_customers_dataset.csv": {
        "customer_id": ("core.Customer", "customer_id"),
        "customer_unique_id": ("core.Customer", "customer_unique_id"),
        "customer_zip_code_prefix": ("core.Customer", "customer_zip_code_prefix"),
        "customer_city": ("core.Customer", "customer_city"),
        "customer_state": ("core.Customer", "customer_state"),
    },
    "olist_sellers_dataset.csv": {
        "seller_id": ("core.Seller", "seller_id"),
        "seller_zip_code_prefix": ("core.Seller", "seller_zip_code_prefix"),
        "seller_city": ("core.Seller", "seller_city"),
        "seller_state": ("core.Seller", "seller_state"),
    },
    "olist_products_dataset.csv": {
        "product_id": ("core.Product", "product_id"),
        "product_category_name": ("core.Product", "product_category_name"),
        "product_name_lenght": ("core.Product", "product_name_lenght"),
        "product_description_lenght": ("core.Product", "product_description_lenght"),
        "product_photos_qty": ("core.Product", "product_photos_qty"),
        "product_weight_g": ("core.Product", "product_weight_g"),
        "product_length_cm": ("core.Product", "product_length_cm"),
        "product_height_cm": ("core.Product", "product_height_cm"),
        "product_width_cm": ("core.Product", "product_width_cm"),
    },
    "olist_orders_dataset.csv": {
        "order_id": ("core.OrderHeader", "order_id"),
        "customer_id": ("core.OrderHeader", "customer_id"),
        "order_status": ("core.OrderHeader", "order_status"),
        "order_purchase_timestamp": ("core.OrderHeader", "order_purchase_timestamp"),
        "order_approved_at": ("core.OrderHeader", "order_approved_at"),
        "order_delivered_carrier_date": ("core.OrderHeader", "order_delivered_carrier_date"),
        "order_delivered_customer_date": ("core.OrderHeader", "order_delivered_customer_date"),
        "order_estimated_delivery_date": ("core.OrderHeader", "order_estimated_delivery_date"),
    },
    "olist_order_items_dataset.csv": {
        "order_id": ("core.OrderItem", "order_id"),
        "order_item_id": ("core.OrderItem", "order_item_id"),
        "product_id": ("core.OrderItem", "product_id"),
        "seller_id": ("core.OrderItem", "seller_id"),
        "shipping_limit_date": ("core.OrderItem", "shipping_limit_date"),
        "price": ("core.OrderItem", "price"),
        "freight_value": ("core.OrderItem", "freight_value"),
    },
    "olist_order_payments_dataset.csv": {
        "order_id": ("core.OrderPayment", "order_id"),
        "payment_sequential": ("core.OrderPayment", "payment_sequential"),
        "payment_type": ("core.OrderPayment", "payment_type"),
        "payment_installments": ("core.OrderPayment", "payment_installments"),
        "payment_value": ("core.OrderPayment", "payment_value"),
    },
    "olist_order_reviews_dataset.csv": {
        "review_id": ("core.OrderReview", "review_id"),
        "order_id": ("core.OrderReview", "order_id"),
        "review_score": ("core.OrderReview", "review_score"),
        "review_comment_title": ("core.OrderReview", "review_comment_title"),
        "review_comment_message": ("core.OrderReview", "review_comment_message"),
        "review_creation_date": ("core.OrderReview", "review_creation_date"),
        "review_answer_timestamp": ("core.OrderReview", "review_answer_timestamp"),
    },
    "product_category_name_translation.csv": {
        "product_category_name": ("core.ProductCategory", "product_category_name"),
        "product_category_name_english": (
            "core.ProductCategory",
            "product_category_name_english",
        ),
    },
    "olist_geolocation_dataset.csv": {},
}

INTENTIONAL_OMISSIONS = {
    "olist_geolocation_dataset.csv": (
        "kept in raw staging only: 261,831 duplicate rows, no unique row key, "
        "and ZIP prefixes are not unique (see Design Decisions)"
    ),
}

findings = []
checks = 0


def ok(msg):
    global checks
    checks += 1


def fail(msg):
    global checks
    checks += 1
    findings.append(msg)


_CSV_CACHE = {}


def read_csv(name):
    if name in _CSV_CACHE:
        return _CSV_CACHE[name]
    path = os.path.join(DATA, name)
    with open(path, newline="", encoding="utf-8-sig") as fh:
        reader = csv.DictReader(fh)
        rows = list(reader)
        result = ([h.lstrip("\ufeff") for h in reader.fieldnames], rows)
    _CSV_CACHE[name] = result
    return result


def main():
    with open(DDL, encoding="utf-8") as fh:
        sql = fh.read()
    tables, by_key = parse(sql)
    print(f"Parsed {len(tables)} tables from {os.path.basename(DDL)}")

    # 1. primary keys and duplicate names
    seen = {}
    for t in tables:
        if not t.primary_key:
            # raw staging is intentionally keyless (faithful landing of every row)
            if t.schema == "raw":
                ok("")
            else:
                fail(f"{t.full_name}: no primary key")
        else:
            ok("")
        if t.full_name.lower() in seen:
            fail(f"duplicate table {t.full_name}")
        seen[t.full_name.lower()] = t
    names = set()
    for t in tables:
        for fk in t.fks:
            if fk.name.lower() in names:
                fail(f"duplicate constraint name {fk.name}")
            names.add(fk.name.lower())
    print(f"Schemas: {sorted({t.schema for t in tables})}")

    # 2 + 3. foreign keys: target exists, created earlier, is a key, types match
    order = {t.key: i for i, t in enumerate(tables)}
    for t in tables:
        for fk in t.fks:
            ref = by_key.get(fk.ref_key)
            if ref is None:
                fail(f"{t.full_name}.{fk.name}: references missing table {fk.ref_schema}.{fk.ref_table}")
                continue
            ok("")
            if order[fk.ref_key] > order[t.key]:
                fail(f"{t.full_name}.{fk.name}: references {ref.full_name}, created later in the script")
            else:
                ok("")
            key_sets = [ [c.lower() for c in ref.primary_key] ] + [
                [c.lower() for c in u] for u in ref.uniques
            ]
            if [c.lower() for c in fk.ref_columns] not in key_sets:
                fail(
                    f"{t.full_name}.{fk.name}: referenced columns "
                    f"{fk.ref_columns} are not a PK/UNIQUE key of {ref.full_name}"
                )
            else:
                ok("")
            if len(fk.columns) != len(fk.ref_columns):
                fail(f"{t.full_name}.{fk.name}: column count mismatch")
                continue
            for child_col, parent_col in zip(fk.columns, fk.ref_columns):
                cc, pc = t.column(child_col), ref.column(parent_col)
                if cc is None or pc is None:
                    fail(f"{t.full_name}.{fk.name}: missing column {child_col} or {parent_col}")
                    continue
                if cc.sql_type.upper().replace(" ", "") != pc.sql_type.upper().replace(" ", ""):
                    fail(
                        f"{t.full_name}.{fk.name}: type mismatch {child_col} "
                        f"{cc.sql_type} vs {ref.full_name}.{parent_col} {pc.sql_type}"
                    )
                else:
                    ok("")

    # 4 + 5. raw columns vs CSV headers; typed coverage
    for csv_name, headers in ((n, read_csv(n)[0]) for n in sorted(MAPPING)):
        raw_table = by_key.get(("raw", os.path.splitext(csv_name)[0]))
        if raw_table is None:
            fail(f"{csv_name}: no raw staging table")
            continue
        ok("")
        raw_cols = [c.name for c in raw_table.columns if c.name not in ("ETLRunID", "LoadedAt")]
        if raw_cols != headers:
            fail(f"{csv_name}: raw columns do not match CSV header/order\n   raw: {raw_cols}\n   csv: {headers}")
        else:
            ok("")
        mapping = MAPPING[csv_name]
        missing = [h for h in headers if h not in mapping]
        if missing and csv_name not in INTENTIONAL_OMISSIONS:
            fail(f"{csv_name}: columns with no typed destination: {missing}")
        else:
            ok("")

    # 6 + 7. data-driven type and nullability checks
    def check_column(csv_name, csv_col, table_name, col_name):
        headers, rows = read_csv(csv_name)
        if csv_col not in headers:
            fail(f"{csv_name}: missing column {csv_col}")
            return
        schema, tname = table_name.split(".")
        table = by_key[(schema, tname)]
        col = table.column(col_name)
        if col is None:
            fail(f"{table_name}.{col_name} does not exist")
            return
        values = [(r.get(csv_col) or "").strip() for r in rows]
        blanks = sum(1 for v in values if v == "")
        if blanks and not col.nullable:
            fail(f"{table_name}.{col_name} is NOT NULL but {blanks} blank values in {csv_name}")
        else:
            ok("")
        nonblank = [v for v in values if v != ""]
        if not nonblank:
            return
        m = re.match(r"(?i)(NVARCHAR|VARCHAR|CHAR|NCHAR)\s*\(\s*(\d+|MAX)\s*\)", col.sql_type)
        if m and m.group(2).upper() != "MAX":
            width = int(m.group(2))
            longest = max(len(v) for v in nonblank)
            if longest > width:
                fail(f"{table_name}.{col_name} {col.sql_type} too narrow: longest value {longest}")
            else:
                ok("")
        m = re.match(r"(?i)DECIMAL\s*\(\s*(\d+)\s*,\s*(\d+)\s*\)", col.sql_type)
        if m:
            precision, scale = int(m.group(1)), int(m.group(2))
            try:
                vals = [decimal.Decimal(v) for v in nonblank]
            except decimal.InvalidOperation:
                fail(f"{table_name}.{col_name}: non-numeric values in {csv_name}.{csv_col}")
                return
            biggest = max(vals)
            int_digits = max(len(str(abs(int(v)))) for v in vals)
            frac = max((abs(v).as_tuple().exponent * -1) for v in vals)
            if int_digits + frac > precision or frac > scale:
                fail(
                    f"{table_name}.{col_name} {col.sql_type} cannot hold {biggest} "
                    f"(needs DECIMAL({int_digits + frac},{frac}))"
                )
            else:
                ok("")
        m = re.match(r"(?i)(TINYINT|SMALLINT|INT|BIGINT)", col.sql_type)
        if m:
            limits = {"TINYINT": (0, 255), "SMALLINT": (-32768, 32767),
                      "INT": (-2147483648, 2147483647), "BIGINT": (-2**63, 2**63 - 1)}
            lo, hi = limits[m.group(1).upper()]
            try:
                vals = [int(decimal.Decimal(v)) for v in nonblank]
            except decimal.InvalidOperation:
                fail(f"{table_name}.{col_name}: non-integer values in {csv_name}.{csv_col}")
                return
            if min(vals) < lo or max(vals) > hi:
                fail(f"{table_name}.{col_name} {col.sql_type} range violated: {min(vals)}..{max(vals)}")
            else:
                ok("")

    for csv_name, mapping in MAPPING.items():
        for csv_col, (table_name, col_name) in mapping.items():
            check_column(csv_name, csv_col, table_name, col_name)

    print(f"\n{checks} checks run")
    if findings:
        print(f"{len(findings)} FINDING(S):")
        for f in findings:
            print("  - " + f)
        return 1
    print("All checks passed: no findings.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
