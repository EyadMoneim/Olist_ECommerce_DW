/*
  Olist SQL Server implementation v2 — DDL only.
  Not yet executed against a live SQL Server instance: the first real run is still
  an open task. Statically validated against the source CSVs (284 checks, no
  findings) and parsed as T-SQL without syntax errors; see the README, Validation.
  Idempotent on a clean target: creates missing schemas/tables and never drops data.
  If an older object with one of these names already exists, this script skips it;
  inspect and migrate that object deliberately before relying on this version.

  Inputs: the nine CSVs and Olist_Data_Dictionary.xlsx. Source column names,
  including product_name_lenght, are preserved. Currency/timezone are not assumed.
*/

IF SCHEMA_ID(N'audit') IS NULL EXEC(N'CREATE SCHEMA audit');
GO
IF SCHEMA_ID(N'raw') IS NULL EXEC(N'CREATE SCHEMA raw');
GO
IF SCHEMA_ID(N'core') IS NULL EXEC(N'CREATE SCHEMA core');
GO
IF SCHEMA_ID(N'mart') IS NULL EXEC(N'CREATE SCHEMA mart');
GO

/* Audit tables are created first so every load can be recorded. */
IF OBJECT_ID(N'audit.ETLRun', N'U') IS NULL
CREATE TABLE audit.ETLRun (
    RunID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ETLRun PRIMARY KEY,
    PackageName NVARCHAR(128) NOT NULL,
    SourceFileName NVARCHAR(260) NULL,
    StartedAt DATETIME2(0) NOT NULL CONSTRAINT DF_ETLRun_StartedAt DEFAULT (SYSDATETIME()),
    EndedAt DATETIME2(0) NULL,
    RunStatus NVARCHAR(20) NOT NULL,
    RowsRead BIGINT NOT NULL CONSTRAINT DF_ETLRun_RowsRead DEFAULT (0),
    RowsLoaded BIGINT NOT NULL CONSTRAINT DF_ETLRun_RowsLoaded DEFAULT (0),
    RowsRejected BIGINT NOT NULL CONSTRAINT DF_ETLRun_RowsRejected DEFAULT (0),
    Notes NVARCHAR(2000) NULL
);
GO
IF OBJECT_ID(N'audit.ETLRowError', N'U') IS NULL
CREATE TABLE audit.ETLRowError (
    ErrorID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ETLRowError PRIMARY KEY,
    RunID BIGINT NOT NULL,
    SourceFileName NVARCHAR(260) NOT NULL,
    SourceRowNumber BIGINT NULL,
    SourceEntity NVARCHAR(128) NOT NULL,
    BusinessKey NVARCHAR(200) NULL,
    ColumnName NVARCHAR(128) NULL,
    ErrorCode NVARCHAR(80) NOT NULL,
    ErrorDescription NVARCHAR(2000) NOT NULL,
    RawFieldValue NVARCHAR(1000) NULL,
    LoggedAt DATETIME2(0) NOT NULL CONSTRAINT DF_ETLRowError_LoggedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_ETLRowError_ETLRun FOREIGN KEY (RunID) REFERENCES audit.ETLRun(RunID)
);
GO

IF OBJECT_ID(N'audit.SourceColumnMapSnapshot', N'U') IS NULL
CREATE TABLE audit.SourceColumnMapSnapshot (
    MapSnapshotID BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_SourceColumnMapSnapshot PRIMARY KEY,
    RunID BIGINT NOT NULL, SourceTable NVARCHAR(128) NOT NULL,
    ColumnName NVARCHAR(128) NOT NULL, SuggestedSqlServerType NVARCHAR(128) NULL,
    SimpleDescription NVARCHAR(1000) NULL, NullableNote NVARCHAR(40) NULL,
    KeyRole NVARCHAR(100) NULL, ReferenceTarget NVARCHAR(256) NULL,
    DataQualityNotes NVARCHAR(2000) NULL,
    CONSTRAINT FK_SourceColumnMapSnapshot_Run FOREIGN KEY (RunID) REFERENCES audit.ETLRun(RunID)
);
GO
/* Raw landing: source fields stay text and nullable; ETL lineage is metadata. */
IF OBJECT_ID(N'raw.olist_customers_dataset', N'U') IS NULL
CREATE TABLE raw.olist_customers_dataset (
    customer_id NVARCHAR(MAX) NULL, customer_unique_id NVARCHAR(MAX) NULL,
    customer_zip_code_prefix NVARCHAR(MAX) NULL, customer_city NVARCHAR(MAX) NULL,
    customer_state NVARCHAR(MAX) NULL,
    ETLRunID BIGINT NOT NULL, LoadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_raw_customers_LoadedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_raw_customers_Run FOREIGN KEY (ETLRunID) REFERENCES audit.ETLRun(RunID)
);
GO
IF OBJECT_ID(N'raw.olist_geolocation_dataset', N'U') IS NULL
CREATE TABLE raw.olist_geolocation_dataset (
    geolocation_zip_code_prefix NVARCHAR(MAX) NULL, geolocation_lat NVARCHAR(MAX) NULL,
    geolocation_lng NVARCHAR(MAX) NULL, geolocation_city NVARCHAR(MAX) NULL,
    geolocation_state NVARCHAR(MAX) NULL,
    ETLRunID BIGINT NOT NULL, LoadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_raw_geolocation_LoadedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_raw_geolocation_Run FOREIGN KEY (ETLRunID) REFERENCES audit.ETLRun(RunID)
);
GO
IF OBJECT_ID(N'raw.olist_order_items_dataset', N'U') IS NULL
CREATE TABLE raw.olist_order_items_dataset (
    order_id NVARCHAR(MAX) NULL, order_item_id NVARCHAR(MAX) NULL, product_id NVARCHAR(MAX) NULL,
    seller_id NVARCHAR(MAX) NULL, shipping_limit_date NVARCHAR(MAX) NULL,
    price NVARCHAR(MAX) NULL, freight_value NVARCHAR(MAX) NULL,
    ETLRunID BIGINT NOT NULL, LoadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_raw_order_items_LoadedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_raw_order_items_Run FOREIGN KEY (ETLRunID) REFERENCES audit.ETLRun(RunID)
);
GO
IF OBJECT_ID(N'raw.olist_order_payments_dataset', N'U') IS NULL
CREATE TABLE raw.olist_order_payments_dataset (
    order_id NVARCHAR(MAX) NULL, payment_sequential NVARCHAR(MAX) NULL,
    payment_type NVARCHAR(MAX) NULL, payment_installments NVARCHAR(MAX) NULL,
    payment_value NVARCHAR(MAX) NULL,
    ETLRunID BIGINT NOT NULL, LoadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_raw_order_payments_LoadedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_raw_order_payments_Run FOREIGN KEY (ETLRunID) REFERENCES audit.ETLRun(RunID)
);
GO
IF OBJECT_ID(N'raw.olist_order_reviews_dataset', N'U') IS NULL
CREATE TABLE raw.olist_order_reviews_dataset (
    review_id NVARCHAR(MAX) NULL, order_id NVARCHAR(MAX) NULL, review_score NVARCHAR(MAX) NULL,
    review_comment_title NVARCHAR(MAX) NULL, review_comment_message NVARCHAR(MAX) NULL,
    review_creation_date NVARCHAR(MAX) NULL, review_answer_timestamp NVARCHAR(MAX) NULL,
    ETLRunID BIGINT NOT NULL, LoadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_raw_order_reviews_LoadedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_raw_order_reviews_Run FOREIGN KEY (ETLRunID) REFERENCES audit.ETLRun(RunID)
);
GO
IF OBJECT_ID(N'raw.olist_orders_dataset', N'U') IS NULL
CREATE TABLE raw.olist_orders_dataset (
    order_id NVARCHAR(MAX) NULL, customer_id NVARCHAR(MAX) NULL, order_status NVARCHAR(MAX) NULL,
    order_purchase_timestamp NVARCHAR(MAX) NULL, order_approved_at NVARCHAR(MAX) NULL,
    order_delivered_carrier_date NVARCHAR(MAX) NULL, order_delivered_customer_date NVARCHAR(MAX) NULL,
    order_estimated_delivery_date NVARCHAR(MAX) NULL,
    ETLRunID BIGINT NOT NULL, LoadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_raw_orders_LoadedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_raw_orders_Run FOREIGN KEY (ETLRunID) REFERENCES audit.ETLRun(RunID)
);
GO
IF OBJECT_ID(N'raw.olist_products_dataset', N'U') IS NULL
CREATE TABLE raw.olist_products_dataset (
    product_id NVARCHAR(MAX) NULL, product_category_name NVARCHAR(MAX) NULL,
    product_name_lenght NVARCHAR(MAX) NULL, product_description_lenght NVARCHAR(MAX) NULL,
    product_photos_qty NVARCHAR(MAX) NULL, product_weight_g NVARCHAR(MAX) NULL,
    product_length_cm NVARCHAR(MAX) NULL, product_height_cm NVARCHAR(MAX) NULL,
    product_width_cm NVARCHAR(MAX) NULL,
    ETLRunID BIGINT NOT NULL, LoadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_raw_products_LoadedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_raw_products_Run FOREIGN KEY (ETLRunID) REFERENCES audit.ETLRun(RunID)
);
GO
IF OBJECT_ID(N'raw.olist_sellers_dataset', N'U') IS NULL
CREATE TABLE raw.olist_sellers_dataset (
    seller_id NVARCHAR(MAX) NULL, seller_zip_code_prefix NVARCHAR(MAX) NULL,
    seller_city NVARCHAR(MAX) NULL, seller_state NVARCHAR(MAX) NULL,
    ETLRunID BIGINT NOT NULL, LoadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_raw_sellers_LoadedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_raw_sellers_Run FOREIGN KEY (ETLRunID) REFERENCES audit.ETLRun(RunID)
);
GO
IF OBJECT_ID(N'raw.product_category_name_translation', N'U') IS NULL
CREATE TABLE raw.product_category_name_translation (
    product_category_name NVARCHAR(MAX) NULL, product_category_name_english NVARCHAR(MAX) NULL,
    ETLRunID BIGINT NOT NULL, LoadedAt DATETIME2(0) NOT NULL CONSTRAINT DF_raw_category_translation_LoadedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT FK_raw_category_translation_Run FOREIGN KEY (ETLRunID) REFERENCES audit.ETLRun(RunID)
);
GO

/* Typed relational layer. Load dimensions/parents before dependent rows. */
IF OBJECT_ID(N'core.Customer', N'U') IS NULL
CREATE TABLE core.Customer (
    customer_id CHAR(32) NOT NULL CONSTRAINT PK_Customer PRIMARY KEY,
    customer_unique_id CHAR(32) NOT NULL, customer_zip_code_prefix CHAR(5) NOT NULL,
    customer_city NVARCHAR(100) NOT NULL, customer_state CHAR(2) NOT NULL
);
GO
IF OBJECT_ID(N'core.Seller', N'U') IS NULL
CREATE TABLE core.Seller (
    seller_id CHAR(32) NOT NULL CONSTRAINT PK_Seller PRIMARY KEY,
    seller_zip_code_prefix CHAR(5) NOT NULL, seller_city NVARCHAR(100) NOT NULL,
    seller_state CHAR(2) NOT NULL
);
GO
IF OBJECT_ID(N'core.ProductCategory', N'U') IS NULL
CREATE TABLE core.ProductCategory (
    product_category_name NVARCHAR(100) NOT NULL CONSTRAINT PK_ProductCategory PRIMARY KEY,
    product_category_name_english NVARCHAR(100) NULL
);
GO
IF OBJECT_ID(N'core.Product', N'U') IS NULL
CREATE TABLE core.Product (
    product_id CHAR(32) NOT NULL CONSTRAINT PK_Product PRIMARY KEY,
    product_category_name NVARCHAR(100) NULL,
    product_name_lenght INT NULL, product_description_lenght INT NULL,
    product_photos_qty INT NULL, product_weight_g DECIMAL(10,2) NULL,
    product_length_cm DECIMAL(10,2) NULL, product_height_cm DECIMAL(10,2) NULL,
    product_width_cm DECIMAL(10,2) NULL,
    CONSTRAINT FK_Product_ProductCategory FOREIGN KEY (product_category_name)
        REFERENCES core.ProductCategory(product_category_name)
);
GO
IF OBJECT_ID(N'core.OrderHeader', N'U') IS NULL
CREATE TABLE core.OrderHeader (
    order_id CHAR(32) NOT NULL CONSTRAINT PK_OrderHeader PRIMARY KEY,
    customer_id CHAR(32) NOT NULL, order_status NVARCHAR(20) NOT NULL,
    order_purchase_timestamp DATETIME2(0) NOT NULL, order_approved_at DATETIME2(0) NULL,
    order_delivered_carrier_date DATETIME2(0) NULL,
    order_delivered_customer_date DATETIME2(0) NULL,
    order_estimated_delivery_date DATETIME2(0) NULL,
    CONSTRAINT FK_OrderHeader_Customer FOREIGN KEY (customer_id) REFERENCES core.Customer(customer_id)
);
GO
IF OBJECT_ID(N'core.OrderItem', N'U') IS NULL
CREATE TABLE core.OrderItem (
    order_id CHAR(32) NOT NULL, order_item_id INT NOT NULL, product_id CHAR(32) NOT NULL,
    seller_id CHAR(32) NOT NULL, shipping_limit_date DATETIME2(0) NOT NULL,
    price DECIMAL(12,2) NOT NULL, freight_value DECIMAL(12,2) NOT NULL,
    CONSTRAINT PK_OrderItem PRIMARY KEY (order_id, order_item_id),
    CONSTRAINT FK_OrderItem_Order FOREIGN KEY (order_id) REFERENCES core.OrderHeader(order_id),
    CONSTRAINT FK_OrderItem_Product FOREIGN KEY (product_id) REFERENCES core.Product(product_id),
    CONSTRAINT FK_OrderItem_Seller FOREIGN KEY (seller_id) REFERENCES core.Seller(seller_id)
);
GO
IF OBJECT_ID(N'core.OrderPayment', N'U') IS NULL
CREATE TABLE core.OrderPayment (
    order_id CHAR(32) NOT NULL, payment_sequential INT NOT NULL,
    payment_type NVARCHAR(20) NOT NULL, payment_installments INT NOT NULL,
    payment_value DECIMAL(12,2) NOT NULL,
    CONSTRAINT PK_OrderPayment PRIMARY KEY (order_id, payment_sequential),
    CONSTRAINT FK_OrderPayment_Order FOREIGN KEY (order_id) REFERENCES core.OrderHeader(order_id)
);
GO
IF OBJECT_ID(N'core.OrderReview', N'U') IS NULL
CREATE TABLE core.OrderReview (
    review_id CHAR(32) NOT NULL, order_id CHAR(32) NOT NULL, review_score TINYINT NOT NULL,
    review_comment_title NVARCHAR(255) NULL, review_comment_message NVARCHAR(1000) NULL,
    review_creation_date DATETIME2(0) NOT NULL, review_answer_timestamp DATETIME2(0) NULL,
    CONSTRAINT PK_OrderReview PRIMARY KEY (review_id, order_id),
    CONSTRAINT FK_OrderReview_Order FOREIGN KEY (order_id) REFERENCES core.OrderHeader(order_id)
);
GO

/*
  Star schema. Natural business keys are retained for traceability; surrogate
  keys support dimensional joins. Key 0 is reserved for unknown/missing dimension
  members. The facts keep independent source grains; never join child facts.
*/
IF OBJECT_ID(N'mart.DimDate', N'U') IS NULL
CREATE TABLE mart.DimDate (
    DateKey INT NOT NULL CONSTRAINT PK_DimDate PRIMARY KEY,
    FullDate DATE NULL, CalendarYear SMALLINT NULL, CalendarQuarter TINYINT NULL,
    CalendarMonth TINYINT NULL, MonthName NVARCHAR(12) NULL,
    DayOfMonth TINYINT NULL, DayOfWeekNumber TINYINT NULL,
    DayName NVARCHAR(12) NULL, IsWeekend BIT NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'mart.DimDate') AND name=N'UX_DimDate_FullDate')
    CREATE UNIQUE INDEX UX_DimDate_FullDate ON mart.DimDate(FullDate) WHERE FullDate IS NOT NULL;
GO
IF OBJECT_ID(N'mart.DimCustomer', N'U') IS NULL
CREATE TABLE mart.DimCustomer (
    CustomerKey INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimCustomer PRIMARY KEY,
    customer_id CHAR(32) NULL, customer_unique_id CHAR(32) NULL,
    customer_zip_code_prefix CHAR(5) NULL, customer_city NVARCHAR(100) NULL,
    customer_state CHAR(2) NULL,
    CONSTRAINT UQ_DimCustomer_customer_id UNIQUE(customer_id)
);
GO
IF OBJECT_ID(N'mart.DimSeller', N'U') IS NULL
CREATE TABLE mart.DimSeller (
    SellerKey INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimSeller PRIMARY KEY,
    seller_id CHAR(32) NULL, seller_zip_code_prefix CHAR(5) NULL,
    seller_city NVARCHAR(100) NULL, seller_state CHAR(2) NULL,
    CONSTRAINT UQ_DimSeller_seller_id UNIQUE(seller_id)
);
GO
IF OBJECT_ID(N'mart.DimProductCategory', N'U') IS NULL
CREATE TABLE mart.DimProductCategory (
    CategoryKey INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimProductCategory PRIMARY KEY,
    product_category_name NVARCHAR(100) NULL,
    product_category_name_english NVARCHAR(100) NULL
);
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id=OBJECT_ID(N'mart.DimProductCategory') AND name=N'UX_DimProductCategory_SourceName')
    CREATE UNIQUE INDEX UX_DimProductCategory_SourceName ON mart.DimProductCategory(product_category_name) WHERE product_category_name IS NOT NULL;
GO
IF OBJECT_ID(N'mart.DimProduct', N'U') IS NULL
CREATE TABLE mart.DimProduct (
    ProductKey INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimProduct PRIMARY KEY,
    product_id CHAR(32) NULL, CategoryKey INT NOT NULL,
    product_name_lenght INT NULL, product_description_lenght INT NULL,
    product_photos_qty INT NULL, product_weight_g DECIMAL(10,2) NULL,
    product_length_cm DECIMAL(10,2) NULL, product_height_cm DECIMAL(10,2) NULL,
    product_width_cm DECIMAL(10,2) NULL,
    CONSTRAINT UQ_DimProduct_product_id UNIQUE(product_id),
    CONSTRAINT FK_DimProduct_Category FOREIGN KEY (CategoryKey) REFERENCES mart.DimProductCategory(CategoryKey)
);
GO
IF OBJECT_ID(N'mart.DimOrderStatus', N'U') IS NULL
CREATE TABLE mart.DimOrderStatus (
    OrderStatusKey INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimOrderStatus PRIMARY KEY,
    order_status NVARCHAR(20) NULL CONSTRAINT UQ_DimOrderStatus_name UNIQUE
);
GO
IF OBJECT_ID(N'mart.DimPaymentType', N'U') IS NULL
CREATE TABLE mart.DimPaymentType (
    PaymentTypeKey INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DimPaymentType PRIMARY KEY,
    payment_type NVARCHAR(20) NULL CONSTRAINT UQ_DimPaymentType_name UNIQUE
);
GO
IF OBJECT_ID(N'mart.FactOrderItem', N'U') IS NULL
CREATE TABLE mart.FactOrderItem (
    order_id CHAR(32) NOT NULL, order_item_id INT NOT NULL,
    PurchaseDateKey INT NOT NULL, CustomerKey INT NOT NULL, ProductKey INT NOT NULL,
    SellerKey INT NOT NULL, OrderStatusKey INT NOT NULL,
    ItemPrice DECIMAL(12,2) NOT NULL, FreightValue DECIMAL(12,2) NOT NULL,
    ItemLineCount TINYINT NOT NULL CONSTRAINT DF_FactOrderItem_LineCount DEFAULT (1),
    CONSTRAINT PK_FactOrderItem PRIMARY KEY(order_id, order_item_id),
    CONSTRAINT FK_FactOrderItem_Date FOREIGN KEY(PurchaseDateKey) REFERENCES mart.DimDate(DateKey),
    CONSTRAINT FK_FactOrderItem_Customer FOREIGN KEY(CustomerKey) REFERENCES mart.DimCustomer(CustomerKey),
    CONSTRAINT FK_FactOrderItem_Product FOREIGN KEY(ProductKey) REFERENCES mart.DimProduct(ProductKey),
    CONSTRAINT FK_FactOrderItem_Seller FOREIGN KEY(SellerKey) REFERENCES mart.DimSeller(SellerKey),
    CONSTRAINT FK_FactOrderItem_Status FOREIGN KEY(OrderStatusKey) REFERENCES mart.DimOrderStatus(OrderStatusKey)
);
GO
IF OBJECT_ID(N'mart.FactPayment', N'U') IS NULL
CREATE TABLE mart.FactPayment (
    order_id CHAR(32) NOT NULL, payment_sequential INT NOT NULL,
    PurchaseDateKey INT NOT NULL, CustomerKey INT NOT NULL,
    OrderStatusKey INT NOT NULL, PaymentTypeKey INT NOT NULL,
    PaymentInstallments INT NOT NULL, PaymentValue DECIMAL(12,2) NOT NULL,
    PaymentRowCount TINYINT NOT NULL CONSTRAINT DF_FactPayment_RowCount DEFAULT (1),
    CONSTRAINT PK_FactPayment PRIMARY KEY(order_id, payment_sequential),
    CONSTRAINT FK_FactPayment_Date FOREIGN KEY(PurchaseDateKey) REFERENCES mart.DimDate(DateKey),
    CONSTRAINT FK_FactPayment_Customer FOREIGN KEY(CustomerKey) REFERENCES mart.DimCustomer(CustomerKey),
    CONSTRAINT FK_FactPayment_Status FOREIGN KEY(OrderStatusKey) REFERENCES mart.DimOrderStatus(OrderStatusKey),
    CONSTRAINT FK_FactPayment_Type FOREIGN KEY(PaymentTypeKey) REFERENCES mart.DimPaymentType(PaymentTypeKey)
);
GO
IF OBJECT_ID(N'mart.FactReview', N'U') IS NULL
CREATE TABLE mart.FactReview (
    review_id CHAR(32) NOT NULL, order_id CHAR(32) NOT NULL,
    ReviewDateKey INT NOT NULL, CustomerKey INT NOT NULL,
    ReviewScore TINYINT NOT NULL, ReviewRowCount TINYINT NOT NULL CONSTRAINT DF_FactReview_RowCount DEFAULT (1),
    CONSTRAINT PK_FactReview PRIMARY KEY(review_id, order_id),
    CONSTRAINT FK_FactReview_Date FOREIGN KEY(ReviewDateKey) REFERENCES mart.DimDate(DateKey),
    CONSTRAINT FK_FactReview_Customer FOREIGN KEY(CustomerKey) REFERENCES mart.DimCustomer(CustomerKey)
);
GO
IF OBJECT_ID(N'mart.FactOrderDelivery', N'U') IS NULL
CREATE TABLE mart.FactOrderDelivery (
    order_id CHAR(32) NOT NULL CONSTRAINT PK_FactOrderDelivery PRIMARY KEY,
    CustomerKey INT NOT NULL, OrderStatusKey INT NOT NULL,
    PurchaseDateKey INT NOT NULL, EstimatedDeliveryDateKey INT NULL, ActualDeliveryDateKey INT NULL,
    DeliveryDays INT NULL, DaysLate INT NULL,
    OrderCount TINYINT NOT NULL CONSTRAINT DF_FactOrderDelivery_OrderCount DEFAULT (1),
    CONSTRAINT FK_FactOrderDelivery_Customer FOREIGN KEY(CustomerKey) REFERENCES mart.DimCustomer(CustomerKey),
    CONSTRAINT FK_FactOrderDelivery_Status FOREIGN KEY(OrderStatusKey) REFERENCES mart.DimOrderStatus(OrderStatusKey),
    CONSTRAINT FK_FactOrderDelivery_PurchaseDate FOREIGN KEY(PurchaseDateKey) REFERENCES mart.DimDate(DateKey),
    CONSTRAINT FK_FactOrderDelivery_EstimatedDate FOREIGN KEY(EstimatedDeliveryDateKey) REFERENCES mart.DimDate(DateKey),
    CONSTRAINT FK_FactOrderDelivery_ActualDate FOREIGN KEY(ActualDeliveryDateKey) REFERENCES mart.DimDate(DateKey)
);
GO

/* Seed only stable unknown members. Date rows and other dimensions are ETL data. */
IF OBJECT_ID(N'mart.DimDate', N'U') IS NOT NULL AND NOT EXISTS (SELECT 1 FROM mart.DimDate WHERE DateKey=0)
    INSERT mart.DimDate(DateKey, FullDate) VALUES (0, NULL);
GO
IF NOT EXISTS (SELECT 1 FROM mart.DimProductCategory WHERE CategoryKey=0)
BEGIN
    SET IDENTITY_INSERT mart.DimProductCategory ON;
    INSERT mart.DimProductCategory(CategoryKey, product_category_name, product_category_name_english) VALUES (0, NULL, NULL);
    SET IDENTITY_INSERT mart.DimProductCategory OFF;
END;
GO

/* Reserve surrogate key 0 for unknown members used by required fact FKs. */
IF NOT EXISTS (SELECT 1 FROM mart.DimCustomer WHERE CustomerKey=0)
BEGIN
    SET IDENTITY_INSERT mart.DimCustomer ON;
    INSERT mart.DimCustomer(CustomerKey, customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state)
        VALUES (0, NULL, NULL, NULL, NULL, NULL);
    SET IDENTITY_INSERT mart.DimCustomer OFF;
END;
GO
IF NOT EXISTS (SELECT 1 FROM mart.DimSeller WHERE SellerKey=0)
BEGIN
    SET IDENTITY_INSERT mart.DimSeller ON;
    INSERT mart.DimSeller(SellerKey, seller_id, seller_zip_code_prefix, seller_city, seller_state)
        VALUES (0, NULL, NULL, NULL, NULL);
    SET IDENTITY_INSERT mart.DimSeller OFF;
END;
GO
IF NOT EXISTS (SELECT 1 FROM mart.DimProduct WHERE ProductKey=0)
BEGIN
    SET IDENTITY_INSERT mart.DimProduct ON;
    INSERT mart.DimProduct(ProductKey, product_id, CategoryKey) VALUES (0, NULL, 0);
    SET IDENTITY_INSERT mart.DimProduct OFF;
END;
GO
IF NOT EXISTS (SELECT 1 FROM mart.DimOrderStatus WHERE OrderStatusKey=0)
BEGIN
    SET IDENTITY_INSERT mart.DimOrderStatus ON;
    INSERT mart.DimOrderStatus(OrderStatusKey, order_status) VALUES (0, NULL);
    SET IDENTITY_INSERT mart.DimOrderStatus OFF;
END;
GO
IF NOT EXISTS (SELECT 1 FROM mart.DimPaymentType WHERE PaymentTypeKey=0)
BEGIN
    SET IDENTITY_INSERT mart.DimPaymentType ON;
    INSERT mart.DimPaymentType(PaymentTypeKey, payment_type) VALUES (0, NULL);
    SET IDENTITY_INSERT mart.DimPaymentType OFF;
END;
GO

