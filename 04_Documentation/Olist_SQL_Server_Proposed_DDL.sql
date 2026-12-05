/*
  Olist proposed SQL Server DDL — DRAFT ONLY
  SUPERSEDED by Olist_SQL_Server_Implementation_v2.sql. Kept for history only;
  do not run this file. It has no audit schema, no ETL metadata columns and no
  mart layer, and it creates schemas without the IF-missing guard.
  No database was created and this script was not executed.

  raw: text landing tables. Load all CSV rows, including duplicates; no keys.
  core: typed relational tables. Load only after validating keys/references.

  Before production: confirm timezone, currency, nullable policy, category
  handling, and candidate key approval in Olist_Data_Design_Decisions.md.
*/

CREATE SCHEMA raw;
GO
CREATE SCHEMA core;
GO

-- Raw landing tables: retain source values as text. Configure CSV import to preserve
-- empty fields as empty strings if exact blank representation matters.
CREATE TABLE raw.olist_customers_dataset (
    customer_id NVARCHAR(MAX) NULL,
    customer_unique_id NVARCHAR(MAX) NULL,
    customer_zip_code_prefix NVARCHAR(MAX) NULL,
    customer_city NVARCHAR(MAX) NULL,
    customer_state NVARCHAR(MAX) NULL
);
GO
CREATE TABLE raw.olist_geolocation_dataset (
    geolocation_zip_code_prefix NVARCHAR(MAX) NULL,
    geolocation_lat NVARCHAR(MAX) NULL,
    geolocation_lng NVARCHAR(MAX) NULL,
    geolocation_city NVARCHAR(MAX) NULL,
    geolocation_state NVARCHAR(MAX) NULL
);
GO
CREATE TABLE raw.olist_order_items_dataset (
    order_id NVARCHAR(MAX) NULL,
    order_item_id NVARCHAR(MAX) NULL,
    product_id NVARCHAR(MAX) NULL,
    seller_id NVARCHAR(MAX) NULL,
    shipping_limit_date NVARCHAR(MAX) NULL,
    price NVARCHAR(MAX) NULL,
    freight_value NVARCHAR(MAX) NULL
);
GO
CREATE TABLE raw.olist_order_payments_dataset (
    order_id NVARCHAR(MAX) NULL,
    payment_sequential NVARCHAR(MAX) NULL,
    payment_type NVARCHAR(MAX) NULL,
    payment_installments NVARCHAR(MAX) NULL,
    payment_value NVARCHAR(MAX) NULL
);
GO
CREATE TABLE raw.olist_order_reviews_dataset (
    review_id NVARCHAR(MAX) NULL,
    order_id NVARCHAR(MAX) NULL,
    review_score NVARCHAR(MAX) NULL,
    review_comment_title NVARCHAR(MAX) NULL,
    review_comment_message NVARCHAR(MAX) NULL,
    review_creation_date NVARCHAR(MAX) NULL,
    review_answer_timestamp NVARCHAR(MAX) NULL
);
GO
CREATE TABLE raw.olist_orders_dataset (
    order_id NVARCHAR(MAX) NULL,
    customer_id NVARCHAR(MAX) NULL,
    order_status NVARCHAR(MAX) NULL,
    order_purchase_timestamp NVARCHAR(MAX) NULL,
    order_approved_at NVARCHAR(MAX) NULL,
    order_delivered_carrier_date NVARCHAR(MAX) NULL,
    order_delivered_customer_date NVARCHAR(MAX) NULL,
    order_estimated_delivery_date NVARCHAR(MAX) NULL
);
GO
CREATE TABLE raw.olist_products_dataset (
    product_id NVARCHAR(MAX) NULL,
    product_category_name NVARCHAR(MAX) NULL,
    product_name_lenght NVARCHAR(MAX) NULL,
    product_description_lenght NVARCHAR(MAX) NULL,
    product_photos_qty NVARCHAR(MAX) NULL,
    product_weight_g NVARCHAR(MAX) NULL,
    product_length_cm NVARCHAR(MAX) NULL,
    product_height_cm NVARCHAR(MAX) NULL,
    product_width_cm NVARCHAR(MAX) NULL
);
GO
CREATE TABLE raw.olist_sellers_dataset (
    seller_id NVARCHAR(MAX) NULL,
    seller_zip_code_prefix NVARCHAR(MAX) NULL,
    seller_city NVARCHAR(MAX) NULL,
    seller_state NVARCHAR(MAX) NULL
);
GO
CREATE TABLE raw.product_category_name_translation (
    product_category_name NVARCHAR(MAX) NULL,
    product_category_name_english NVARCHAR(MAX) NULL
);
GO

-- Curated relational model. PK/FK choices are proposals supported by uniqueness
-- and link checks in the current snapshot; validate every incoming batch first.
CREATE TABLE core.Customer (
    customer_id CHAR(32) NOT NULL,
    customer_unique_id CHAR(32) NOT NULL,
    customer_zip_code_prefix CHAR(5) NOT NULL,
    customer_city NVARCHAR(100) NOT NULL,
    customer_state CHAR(2) NOT NULL,
    CONSTRAINT PK_Customer PRIMARY KEY (customer_id)
);
GO
CREATE TABLE core.Seller (
    seller_id CHAR(32) NOT NULL,
    seller_zip_code_prefix CHAR(5) NOT NULL,
    seller_city NVARCHAR(100) NOT NULL,
    seller_state CHAR(2) NOT NULL,
    CONSTRAINT PK_Seller PRIMARY KEY (seller_id)
);
GO
CREATE TABLE core.ProductCategory (
    product_category_name NVARCHAR(100) NOT NULL,
    product_category_name_english NVARCHAR(100) NULL,
    CONSTRAINT PK_ProductCategory PRIMARY KEY (product_category_name)
);
GO
CREATE TABLE core.Product (
    product_id CHAR(32) NOT NULL,
    product_category_name NVARCHAR(100) NULL,
    product_name_lenght INT NULL,
    product_description_lenght INT NULL,
    product_photos_qty INT NULL,
    product_weight_g DECIMAL(10,2) NULL,
    product_length_cm DECIMAL(10,2) NULL,
    product_height_cm DECIMAL(10,2) NULL,
    product_width_cm DECIMAL(10,2) NULL,
    CONSTRAINT PK_Product PRIMARY KEY (product_id),
    CONSTRAINT FK_Product_ProductCategory FOREIGN KEY (product_category_name)
        REFERENCES core.ProductCategory (product_category_name)
);
GO
CREATE TABLE core.OrderHeader (
    order_id CHAR(32) NOT NULL,
    customer_id CHAR(32) NOT NULL,
    order_status NVARCHAR(20) NOT NULL,
    order_purchase_timestamp DATETIME2(0) NOT NULL,
    order_approved_at DATETIME2(0) NULL,
    order_delivered_carrier_date DATETIME2(0) NULL,
    order_delivered_customer_date DATETIME2(0) NULL,
    order_estimated_delivery_date DATETIME2(0) NOT NULL,
    CONSTRAINT PK_OrderHeader PRIMARY KEY (order_id),
    CONSTRAINT FK_OrderHeader_Customer FOREIGN KEY (customer_id)
        REFERENCES core.Customer (customer_id)
);
GO
CREATE TABLE core.OrderItem (
    order_id CHAR(32) NOT NULL,
    order_item_id INT NOT NULL,
    product_id CHAR(32) NOT NULL,
    seller_id CHAR(32) NOT NULL,
    shipping_limit_date DATETIME2(0) NOT NULL,
    price DECIMAL(12,2) NOT NULL,
    freight_value DECIMAL(12,2) NOT NULL,
    CONSTRAINT PK_OrderItem PRIMARY KEY (order_id, order_item_id),
    CONSTRAINT FK_OrderItem_OrderHeader FOREIGN KEY (order_id)
        REFERENCES core.OrderHeader (order_id),
    CONSTRAINT FK_OrderItem_Product FOREIGN KEY (product_id)
        REFERENCES core.Product (product_id),
    CONSTRAINT FK_OrderItem_Seller FOREIGN KEY (seller_id)
        REFERENCES core.Seller (seller_id)
);
GO
CREATE TABLE core.OrderPayment (
    order_id CHAR(32) NOT NULL,
    payment_sequential INT NOT NULL,
    payment_type NVARCHAR(20) NOT NULL,
    payment_installments INT NOT NULL,
    payment_value DECIMAL(12,2) NOT NULL,
    CONSTRAINT PK_OrderPayment PRIMARY KEY (order_id, payment_sequential),
    CONSTRAINT FK_OrderPayment_OrderHeader FOREIGN KEY (order_id)
        REFERENCES core.OrderHeader (order_id)
);
GO
CREATE TABLE core.OrderReview (
    review_id CHAR(32) NOT NULL,
    order_id CHAR(32) NOT NULL,
    review_score TINYINT NOT NULL,
    review_comment_title NVARCHAR(255) NULL,
    review_comment_message NVARCHAR(1000) NULL,
    review_creation_date DATETIME2(0) NOT NULL,
    review_answer_timestamp DATETIME2(0) NOT NULL,
    CONSTRAINT PK_OrderReview PRIMARY KEY (review_id, order_id),
    CONSTRAINT FK_OrderReview_OrderHeader FOREIGN KEY (order_id)
        REFERENCES core.OrderHeader (order_id)
);
GO

/*
  Intentionally no curated geolocation table or ZIP foreign key yet: source rows
  and ZIP prefixes repeat, and coordinates require validation before aggregation.
  No CHECK constraints are included for ranges or timestamp order until the team
  approves business meanings. Empty/whitespace-only optional text maps to NULL in
  core; raw keeps the source text. Build ProductCategory from the union of
  translation keys and distinct nonblank product category names, leaving the
  English value NULL for the two untranslated categories.
*/
