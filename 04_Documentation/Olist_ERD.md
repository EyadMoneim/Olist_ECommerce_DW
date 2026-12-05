# Olist Warehouse ERD

These diagrams are generated from `Olist_SQL_Server_Implementation_v2.sql` itself, so they
cannot drift from the script. To regenerate after a DDL change:

```bash
python3 05_Scripts/generate_erd.py
```

It reads every `CREATE TABLE`, key and foreign key in the script and writes
`Olist_ERD_overview`, `Olist_ERD_core` and `Olist_ERD_mart` as `.svg` and `.png`.
The diagram shows what the script declares, not what a server has actually created: the
script has not been executed yet.

**How to read a box:** the header is `schema.Table`. Each row is one column, with its SQL
Server type and the markers `PK` (primary key), `FK` (foreign key) and `UQ` (unique).
`NOT NULL` is shown where the column is mandatory. Lines run from the child table to the
parent table, with the crow's foot on the many side.

---

## 1. Overview: the four layers

![Warehouse overview](Olist_ERD_overview.svg)

| Layer | Role |
|---|---|
| `audit` | Every load writes an `ETLRun` row; rejected rows go to `ETLRowError`; the workbook dictionary can be snapshotted into `SourceColumnMapSnapshot`. |
| `raw` | One table per CSV, all columns `NVARCHAR(MAX)` and nullable, no keys, no deduplication. Every raw table carries `ETLRunID` back to `audit.ETLRun`. |
| `core` | The typed, key-enforced relational model. This is where joins and validation live. |
| `mart` | Star schema for reporting: seven dimensions and four facts. |

Data flows one way: `raw` to `core` to `mart`. Nothing reads back upwards, and `raw` keeps
the original text so any cleaning decision can be replayed.

---

## 2. `core`: the typed relational model

![Core ERD](Olist_ERD_core.svg)

| Table | One row means | Primary key | Foreign keys |
|---|---|---|---|
| `core.Customer` | one customer record | `customer_id` | none |
| `core.Seller` | one seller record | `seller_id` | none |
| `core.ProductCategory` | one Portuguese category label plus its English name if one exists | `product_category_name` | none |
| `core.Product` | one product | `product_id` | `product_category_name` to `ProductCategory` |
| `core.OrderHeader` | one order | `order_id` | `customer_id` to `Customer` |
| `core.OrderItem` | one item line inside an order | (`order_id`, `order_item_id`) | `order_id` to `OrderHeader`, `product_id` to `Product`, `seller_id` to `Seller` |
| `core.OrderPayment` | one payment record for an order | (`order_id`, `payment_sequential`) | `order_id` to `OrderHeader` |
| `core.OrderReview` | one review row | (`review_id`, `order_id`) | `order_id` to `OrderHeader` |

Two design points worth defending in the presentation:

- **`OrderItem` keeps `seller_id`.** An order can contain items from different sellers, so
  seller is a property of the item line, not of the order. Putting one seller on the order
  would lose data, and collapsing the item lines into one order row would either drop a
  seller or repeat the order total once per item.
- **`Product.product_category_name` is nullable.** 610 products have a blank category, and
  two category labels (`pc_gamer`, `portateis_cozinha_e_preparadores_de_alimentos`) have no
  English translation. Neither is filled in with an invented value.

Geolocation has no `core` table: 261,831 duplicate rows, no unique row key, and ZIP prefixes
that repeat, so it stays in `raw` until the team decides on an aggregation grain.

---

## 3. `mart`: the star schema

![Mart ERD](Olist_ERD_mart.svg)

| Fact | One row means | Key | Measures |
|---|---|---|---|
| `mart.FactOrderItem` | one item line | (`order_id`, `order_item_id`) | `ItemPrice`, `FreightValue`, `ItemLineCount = 1` |
| `mart.FactPayment` | one payment record | (`order_id`, `payment_sequential`) | `PaymentValue`, `PaymentInstallments`, `PaymentRowCount = 1` |
| `mart.FactReview` | one review row | (`review_id`, `order_id`) | `ReviewScore`, `ReviewRowCount = 1` |
| `mart.FactOrderDelivery` | one order | `order_id` | `DeliveryDays`, `DaysLate`, `OrderCount = 1` |

Dimensions: `DimDate`, `DimCustomer`, `DimSeller`, `DimProductCategory`, `DimProduct`,
`DimOrderStatus`, `DimPaymentType`. Surrogate key `0` is reserved for unknown or missing
dimension members; `DimDate.DateKey` is `YYYYMMDD`.

Three rules the star schema depends on:

1. **Never join the facts to each other.** Payments and reviews have several rows per order,
   so joining them onto item rows multiplies item amounts and review counts. Report each
   fact at its own grain, or pre-aggregate to order level first.
2. **Order-level measures stay at order grain.** `DeliveryDays` and `DaysLate` live in
   `FactOrderDelivery`. Do not sum them after expanding to item rows.
3. **The counters are additive.** `ItemLineCount`, `PaymentRowCount`, `ReviewRowCount` and
   `OrderCount` are always 1, so `SUM()` of them counts rows at the fact's own grain.
   Average review score is `SUM(ReviewScore) / SUM(ReviewRowCount)`, not `AVG()` over a
   joined result.
