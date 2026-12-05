# Olist SQL Server Implementation Plan v2

**Status:** proposed for team/TA review. This is a design and DDL deliverable only; no SQL was executed and no database was created. The DDL is statically validated against the source CSVs (284 checks, no findings; see the README) and the diagrams are in `Olist_ERD.md`.

## Inputs reviewed

- Nine CSV files in `D:\UNI\Fifth Semester\DM\Project\01_Source_Data`.
- `Olist_Data_Design_Decisions.md`, `Olist_SQL_Server_Proposed_DDL.sql`, `Olist_Data_Profiling_Report.md`, and `Olist_Data_Dictionary.xlsx` in `04_Documentation`.
- The workbook has the sheets `Data Dictionary`, `Relationships`, and `Data Quality Notes`; its dictionary fields are Source table, Column name, Suggested SQL Server data type, Description in simple English, Nullable, Primary key / Foreign key / Neither, Referenced table and column, and Data quality notes.

No official assignment/team breakdown PDF was found. Three course chapter PDFs were present beside the project; their extracted contents did not include assignment requirements or team-role instructions. The required SSIS list in the request was used as the assignment requirement.

## Deliverables

- `Olist_SQL_Server_Implementation_v2.sql` creates the `audit`, `raw`, `core`, and `mart` schemas and the tables below. It is non-destructive and skips already-existing objects. On a clean target, rerunning it is safe; if an earlier version has already created objects, this script will not alter them, so compare/migrate those objects before using v2.
- This plan documents load order, fact grains, validation, SSIS usage, and open decisions. Prior decision, dictionary, profiling, proposed-DDL, and source files were left unchanged.

## Table design and grain

### `raw`: faithful landing

One nullable `NVARCHAR(MAX)` column per CSV source field, with the exact source header spelling and order, plus ETL metadata `ETLRunID` and `LoadedAt`. Keep empty fields, duplicate rows, and all geolocation rows as delivered. No source field is inferred or added. The raw geolocation table remains unkeyed. Run metadata is recorded in `audit.ETLRun`; row-level conversion or relationship failures go to `audit.ETLRowError`. The workbook dictionary may be snapshotted into `audit.SourceColumnMapSnapshot` as metadata, never as business data.

### `core`: typed relational tables

| Core table | Grain and key | CSV source |
|---|---|---|
| `Customer` | One `customer_id` | customers |
| `Seller` | One `seller_id` | sellers |
| `ProductCategory` | One Portuguese category label; English translation nullable | translation + distinct nonblank product category labels |
| `Product` | One `product_id`; nullable category FK | products |
| `OrderHeader` | One `order_id`; customer FK | orders |
| `OrderItem` | One order line; (`order_id`, `order_item_id`) | order items |
| `OrderPayment` | One payment sequence row; (`order_id`, `payment_sequential`) | payments |
| `OrderReview` | One review row per (`review_id`, `order_id`) | reviews |

No curated geolocation table or ZIP-prefix FK is included: ZIP prefixes are not unique and the source has 261,831 excess exact duplicate rows. No synthetic quantity column is included: `order_item_id` is a line sequence, and none of the nine CSVs supplies quantity. `customer_unique_id` remains an attribute because it repeats.

### `mart`: dimensional model

Dimensions: `DimDate`, `DimCustomer`, `DimSeller`, `DimProductCategory`, `DimProduct`, `DimOrderStatus`, and `DimPaymentType`. The product dimension references category; missing categories map to category key 0, while `core.Product.product_category_name` stays NULL. Other dimensions reserve surrogate key 0 for unknown members. `DimDate.DateKey` uses `YYYYMMDD`; 0 is unknown. Populate actual calendar rows for dates used by the current facts: purchase, estimated delivery, actual delivery, and review creation.

| Fact | Defensible grain | Additive measures / use |
|---|---|---|
| `FactOrderItem` | One row per (`order_id`, `order_item_id`) | `ItemPrice`, `FreightValue`, and `ItemLineCount=1`. Item price is the supplied line amount; do not call it quantity or multiply by a made-up quantity. |
| `FactPayment` | One row per (`order_id`, `payment_sequential`) | `PaymentValue`, `PaymentInstallments`, and `PaymentRowCount=1`. |
| `FactReview` | One row per (`review_id`, `order_id`) | `ReviewScore` and `ReviewRowCount=1`; compute average score as `SUM(ReviewScore) / SUM(ReviewRowCount)`. |
| `FactOrderDelivery` | One row per `order_id` | `OrderCount=1`, `DeliveryDays`, `DaysLate`; dates and metrics may be NULL when timestamps are absent. |

Keep the fact tables separate in reporting. Do not join payments or reviews onto `FactOrderItem`: both have multiple rows per order and would multiply item amounts. Do not sum order-level delivery duration after expanding to item rows; use `FactOrderDelivery` at its order grain.

**Delivery metrics:** derive from the source order timestamps after the team confirms timezone and timestamp semantics. `DeliveryDays = DATEDIFF(day, CAST(order_purchase_timestamp AS date), CAST(order_delivered_customer_date AS date))`. `DaysLate = DATEDIFF(day, CAST(order_estimated_delivery_date AS date), CAST(order_delivered_customer_date AS date))`; positive means late, zero on the estimated date, negative means early. Set both to NULL unless actual delivery and the needed comparison dates exist. Report delivery rate as delivered orders divided by all orders, using `SUM(CASE WHEN ActualDeliveryDateKey IS NOT NULL THEN 1 ELSE 0 END) / SUM(OrderCount)`; report average days late only for delivered rows with both actual and estimate dates. Do not fill missing dates. These are calendar-day metrics, not elapsed 24-hour durations.

## SSIS implementation plan

Use a package per source domain or one package with a source-file parameter; each run creates an `audit.ETLRun` row, keeps the raw landing, and writes rejected conversions/keys to `audit.ETLRowError`.

| Required component | Realistic use |
|---|---|
| Excel Source | Read `Data Dictionary!A5:H57` from the existing workbook into `audit.SourceColumnMapSnapshot`; row 5 contains the eight actual metadata headers and rows 6–57 contain the 52 source-column records. Exclude row 59, which is a data-quality note rather than a dictionary record. It must not be treated as Olist business data. |
| Flat File Source | Read each of the nine CSVs with the exact checked headers; preserve the original text before conversion. `product_category_name_translation.csv` is the only file that starts with a UTF-8 byte-order mark: strip it in the reader, otherwise the first header arrives as `\ufeffproduct_category_name` and the column mapping fails. |
| OLE DB Source | Read validated parent/core rows for dimensional loads and lookups, or read existing dimension keys for fact loads. |
| Data Conversion | Convert source text to the target integer, decimal, date/time, and Unicode types; send conversion failures to the error path. |
| Derived Column | Add ETL run metadata and derive date keys (`YYYYMMDD`) from supplied dates. Calculate delivery-day metrics with SQL `DATEDIFF(day, ...)` while loading the order-grain delivery fact. |
| Lookup | Resolve customer, product, seller, category, status, payment-type, and date surrogate keys. Direct a no-match to key 0 only for genuinely missing dimension values; unmatched nonblank business keys are errors. |
| Conditional Split | Route malformed required values, duplicate candidate keys, and missing parent IDs to `audit.ETLRowError`; send valid rows onward. Do not reject solely on observed zero values or timestamp-order anomalies. |
| Union All | Combine translated category rows with distinct nonblank category labels from products before building `core.ProductCategory`/`DimProductCategory`; set the product-only branch English label to NULL and preserve actual translations. |
| Row Count | Capture read, accepted, and rejected counts into SSIS variables, then update `audit.ETLRun` at package completion. |
| OLE DB Destination | Load the corresponding raw, core, dimension, fact, audit, and error tables after their validation gates. |

The Excel branch loads only documented dictionary metadata. No fictional CSV fields are required. The category `Union All` uses the actual translation headers and `product_category_name` from products.

## Load order and validation gates

1. Start `audit.ETLRun`; verify file exists, encoding/delimiter/header, and dictionary header/column coverage. Do not discard source files.
2. Land all nine files in `raw` as text, preserving duplicates and blanks. Record the run ID. Compare read/landed counts and log the run.
3. Check candidate keys before typed loads: customer, seller, product, category, order; item (`order_id`, `order_item_id`); payment (`order_id`, `payment_sequential`); review (`review_id`, `order_id`). Quarantine malformed keys and duplicate key rows instead of silently deduplicating.
4. Load category lookup from the union of translation keys and distinct nonblank product category names. Keep untranslated names as Portuguese with English NULL; keep missing product categories NULL.
5. Load core parents before children: Customer, Seller, ProductCategory, Product, OrderHeader, then OrderItem, OrderPayment, OrderReview. Verify FK matches before inserts. Preserve zero values and unresolved timestamps; map only blank/whitespace-only optional fields to NULL.
6. Populate `DimDate`, then other dimensions and unknown members; then facts. FactItem comes from item + its one order header and product/seller/customer/status lookups only. FactPayment comes from payments + its order header and payment/status/customer/date lookups. FactReview comes from reviews + order/customer/date lookups. FactOrderDelivery uses one order header row. Never join payment/review records into the item flow.
7. Complete run counts/status. Reconcile raw and typed row counts, key totals, rejects, and measures at their own grain. A rerun must avoid duplicate business keys in core/mart; facts use their declared source composite or order key as the target key.

Type conversion must be guarded (e.g., `TRY_CONVERT` or SSIS error outputs) so malformed nonblank values are quarantined instead of silently becoming NULL. The script defines constraints but intentionally does not add CHECK rules for amount positivity, scores, installments, timestamps, or product dimensions pending team approval.

## Assumptions and team/TA confirmations

- Approve `review_id + order_id` as review grain/key; approve item and payment composite keys and their enforcement.
- Confirm currency/unit before naming or comparing monetary values; the CSVs do not declare currency. The current DDL uses `DECIMAL(12,2)` as proposed in prior decisions.
- Confirm source timezone and timestamp meaning before UTC conversion, timestamp ordering rules, or delivery KPI interpretation. Source values are naive timestamps.
- Confirm nullability and length/type choices against the assignment's SQL Server version and any future files; the current DDL follows the inspected snapshot and existing proposed decisions.
- Approve untranslated-category behavior and retaining blank categories as NULL. Keep the two observed missing English translations unmapped.
- Decide whether geolocation is needed in the analytical model and, if so, validate coordinate bounds and agree an aggregation grain before joining.
- Confirm the assignment/team breakdown PDFs' extra deliverable requirements when those PDFs are available; they were not found in the project folder.
- Agree whether a `RunStatus` controlled vocabulary or retention policy for error `RawFieldValue` is required before deployment. Error rows should be access-restricted because a bad field could contain review text.

## Validation performed for this draft

- Checked every CSV record against its header: all rows have the expected field count. The 52 column records in the workbook match the nine CSV headers exactly, including spelling/order such as `product_name_lenght`.

| CSV | Data rows | Columns | Rows with wrong field count |
|---|---:|---:|---:|
| `olist_customers_dataset.csv` | 99,441 | 5 | 0 |
| `olist_geolocation_dataset.csv` | 1,000,163 | 5 | 0 |
| `olist_order_items_dataset.csv` | 112,650 | 7 | 0 |
| `olist_order_payments_dataset.csv` | 103,886 | 5 | 0 |
| `olist_order_reviews_dataset.csv` | 99,224 | 7 | 0 |
| `olist_orders_dataset.csv` | 99,441 | 8 | 0 |
| `olist_products_dataset.csv` | 32,951 | 9 | 0 |
| `olist_sellers_dataset.csv` | 3,095 | 4 | 0 |
| `product_category_name_translation.csv` | 71 | 2 | 0 |

- Checked that the DDL's raw source columns and typed core columns correspond to CSV headers; every fact/dimension reference is described above and declared in the DDL.
- Reviewed PK/FK parent-before-child order and distinct grains; no SQL execution or database creation was performed.
- `05_Scripts/validate_ddl.py` re-checks the DDL from its own text: 284 checks, no findings. It covers primary keys, duplicate object names, every FK target existing and being a PK/UNIQUE key, FK type matches, parent-before-child creation order, `raw` columns against the CSV headers, typed coverage of every source column, `NOT NULL` columns against blank values, and character widths, `DECIMAL` precision and integer ranges against the observed values.
- The whole script parses as T-SQL in 44 `GO` batches with no syntax error; the six `IF NOT EXISTS ... BEGIN ... END` seed blocks are opaque to that parser and were reviewed by hand instead.
- Still unverified: no SQL Server instance has run this script, so runtime errors, permissions, collation and load behaviour remain open.


