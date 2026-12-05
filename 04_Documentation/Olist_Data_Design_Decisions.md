# Olist Data Design Decisions

**Status:** proposed for team approval; based on the current nine CSV files and the existing profiling report.  
**Scope:** design only. No database was created and no SQL was executed. The DDL is statically validated against the source CSVs (284 checks, no findings; see the README).  
**Diagrams:** `Olist_ERD.md` in this folder, generated from the DDL by `05_Scripts/generate_erd.py`.

## Files inspected

- Source CSVs: `D:\UNI\Fifth Semester\DM\Project\01_Source_Data` (all nine expected files present).
- Existing references, read without changing them: `Olist_Data_Dictionary.xlsx` and `Olist_Data_Profiling_Report.md` in this folder.
- Source inventory and profiling counts below are copied from the report and checked against the source schemas. Numeric storage ranges, string widths, and timestamp text shape were also sampled from all CSV rows.

## Recommended design

Use two layers:

1. **`raw` staging:** one table per CSV, every source field stored as text, nullable, without keys or relationships. Load every CSV row, including duplicate rows and empty text, and do not update these tables. This makes a faithful landing area and lets the team replay cleaning decisions. Keep source files as the permanent original copy too.
2. **`core` relational model:** typed tables for customers, sellers, products, categories, orders, order items, payments, and reviews. This is the clean, joinable model for SQL and reporting. The DDL chooses primary and foreign keys only in this layer, after each load has passed the stated checks. It leaves geolocation in raw staging for now because the file has over one million rows, 261,831 exact duplicate excess rows, and repeated ZIP prefixes; the data does not support a single location row per ZIP.

The model keeps separate row grains for order items, payment installments/records, and reviews. This avoids joining multiple child tables into one wide fact and accidentally multiplying amounts or review counts.

## Grain and key decisions

| Table | One row means | Proposed key | Evidence and approval note |
|---|---|---|---|
| `core.Customer` | One customer record (`customer_id`) | `customer_id` | Unique in the snapshot. `customer_unique_id` repeats (3,345 excess rows across 2,997 repeated values), so keep it as an attribute, not a primary key. |
| `core.Seller` | One seller record (`seller_id`) | `seller_id` | Unique in the snapshot. |
| `core.Product` | One product record (`product_id`) | `product_id` | Unique in the snapshot. Product descriptions and measurements can be null. |
| `core.ProductCategory` | One original Portuguese category label, plus its available English translation | `product_category_name` | Translation source has 71 unique labels. Add the two observed untranslated labels with English label left null; do not invent translations. Keep null product categories null. |
| `core.OrderHeader` | One order (`order_id`) | `order_id` | Unique in the snapshot. Each order references one customer record; all checked IDs matched. |
| `core.OrderItem` | One item line in an order | (`order_id`, `order_item_id`) | Composite is unique. `order_item_id` is a line number, not quantity; the files provide no quantity field. |
| `core.OrderPayment` | One payment sequence row for an order | (`order_id`, `payment_sequential`) | Composite is unique. Do not combine its grain with item lines. |
| `core.OrderReview` | One review row linked to an order | (`review_id`, `order_id`) | `review_id` alone repeats in 789 groups (814 excess rows); the pair is unique. `order_id` alone also repeats in reviews. Use the pair as the proposed key, subject to team agreement on source review grain. |
| Raw geolocation | One source CSV row | No key | ZIP prefix and ZIP+coordinate combinations repeat; exact duplicate rows are present. Do not deduplicate or join this table directly to customers/sellers. |
| `raw.product_category_name_translation` | One source translation row | No enforced key in staging | The source category appears unique in this snapshot; the typed category lookup can use it as a key after load validation. |

## Relationship decisions

Enforce these relationships only in `core`, after rejecting/quarantining rows that fail key checks: Orders → Customers; Order Items → Orders, Products, and Sellers; Payments → Orders; Reviews → Orders; Products → ProductCategory for nonblank source categories. The report found zero unmatched rows for these ID relationships in the snapshot.

Do **not** create a foreign key from customer or seller ZIP prefix to geolocation. Prefixes are not unique and the lookup grain is unsettled. Retain the five-character prefix as text so leading zeroes survive. For future location analytics, first validate coordinate outliers and decide an aggregation rule; keep the full source geolocation in raw staging.

For the category lookup, build `core.ProductCategory` from the union of translated category names and distinct nonblank product category names. Set the English name from the translation when available; leave it null for `pc_gamer` and `portateis_cozinha_e_preparadores_de_alimentos`. This allows all source categories to join without fabricating English labels. Product rows with blank category remain null and are not assigned to an invented “Unknown” category.

## Missing values, duplicates, and anomalies

- Raw staging retains original text, including blank and whitespace-only fields. In typed tables, convert empty/whitespace-only optional text to SQL `NULL`; do not replace it with made-up text. Keep review rows even when comments are absent.
- Keep order timestamps nullable. Missing approval/carrier/delivery times depend on status; do not require a delivery time for every order and do not fill timestamps from other fields. Keep `order_status` as the source label.
- Keep the 1,359 approval-after-carrier and 23 carrier-after-delivery cases unchanged in the source layer. Record them for investigation; do not block the core load with date-order checks until timestamp semantics are approved. The 7,827 deliveries after the estimate are a late-delivery measure only after the team confirms the time convention.
- Keep all 261,831 exact duplicate geolocation rows in staging. No deduplication rule is supported yet.
- Preserve the two untranslated category labels in Portuguese. Preserve product rows whose category is missing.
- Keep zero freight (383 rows), zero payment (9 rows), zero installments (2 rows), and zero product weights (4 rows). Do not add positivity checks yet. IQR outliers are review signals, not automatic errors.

## Proposed SQL types and nullability

- IDs are `CHAR(32)` because the observed identifiers are fixed-width 32-character ASCII strings. ZIP prefixes are `CHAR(5)` to preserve leading zeroes. Use Unicode for human text (`NVARCHAR`). These sizes fit the inspected snapshot; raw staging remains wider.
- Amounts use `DECIMAL(12,2)`, enough for the observed maximum payment value (13,664.08) and item price (6,735.00). The source does not declare a currency, so the model must not label these as a specific currency until the team confirms it.
- Product counts and dimensions use integer types based on the source values; weight uses `DECIMAL(10,2)` grams to allow future fractional measures. Keep nulls where the source has blanks.
- Coordinates have no curated type/table yet because the raw source contains repeated points and coordinate values outside expected Brazilian bounds; preserve their original text in staging pending validation.
- Source timestamps are `YYYY-MM-DD HH:MM:SS` with no timezone marker. Use `DATETIME2(0)` only as a timezone-naive value; do not call it UTC or convert it until the source timezone is confirmed.
- `NOT NULL` in the typed model follows fields with no blanks in this snapshot and needed keys. Optional comments, category, product metadata/measures, and lifecycle timestamps are nullable. Confirm as a business contract before production use.
- No `CHECK` constraints are added for status labels, scores, installments, amounts, dates, or dimensions. Some observed zero values are ambiguous and the timestamp anomalies are unresolved. Revisit checks after the team approves those meanings.

## Load and validation order

1. Load CSV values into `raw` as text without dropping rows. Preserve empty fields as empty strings in raw where the chosen import process allows it.
2. Check duplicate candidate keys and all ID references against the current batch. Do not truncate or silently overwrite existing approved data.
3. Build the category lookup from translation rows plus source product category labels; keep the two missing English translations null.
4. Convert fields into `core`, mapping empty/whitespace-only optional values and blank timestamps to null. Quarantine malformed nonblank numeric or timestamp values instead of silently coercing them.
5. Enable core PK/FK constraints only after the batch checks succeed. Keep the raw data even if a core row cannot be typed or related.

## Team approval checklist

1. Approve `review_id + order_id` as the review-row primary key and the item/payment composite keys.
2. Approve enforcing the checked ID foreign keys in `core` after validation.
3. Confirm the source timezone and timestamp meaning before date constraints or UTC conversion.
4. Confirm whether amounts are in Brazilian reais (or another unit), and whether zero payment/freight/installments/weight values are acceptable.
5. Confirm that untranslated category names remain Portuguese with English null, and that blank categories remain null.
6. Decide whether geolocation needs an analytical aggregate and, if so, its grain and coordinate validation rules.
7. Approve nullable columns and text-size policy for future files.

## Next step

Person 2 should review this proposal with the team, record approval or edits to the checklist above, and then adapt the separate DDL draft into the project’s load process. No database action is required for this review.
