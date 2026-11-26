USE NusantaraRetailDW;
GO

IF OBJECT_ID('gold.dim_date', 'U') IS NULL
BEGIN
	CREATE TABLE gold.dim_date (
		date_key INT,
		full_date DATE NOT NULL,
		year INT,
		quarter TINYINT,
		month TINYINT,
		month_name VARCHAR(20),
		day_of_month TINYINT,
		day_of_week TINYINT,
		day_name VARCHAR(20),
		is_weekend BIT,
		is_holiday BIT DEFAULT 0,

		CONSTRAINT pk_datekey PRIMARY KEY (date_key)
	)
END;
GO

IF OBJECT_ID('gold.dim_store', 'U') IS NULL
BEGIN
	CREATE TABLE gold.dim_store (
		store_sk INT IDENTITY(1,1),
		store_id VARCHAR(20) NOT NULL,
		store_name NVARCHAR(100),
		store_format VARCHAR(20),
		city NVARCHAR(50),
		province NVARCHAR(50),
		region_group VARCHAR(30),
		opened_date DATE,

		CONSTRAINT pk_storesk PRIMARY KEY (store_sk)
	)
END;
GO

IF OBJECT_ID('gold.dim_product', 'U') IS NULL
BEGIN
	CREATE TABLE gold.dim_product (
		product_sk INT IDENTITY(1,1),
		product_sku VARCHAR(30) NOT NULL,
		product_name NVARCHAR(100),
		category_name NVARCHAR(50),
		subcategory_name NVARCHAR(50),
		unit_cost DECIMAL(18,2),
		unit_price DECIMAL(18,2),
		margin_pct DECIMAL(5,2),
		is_active BIT DEFAULT 1,

		CONSTRAINT pk_productsk PRIMARY KEY (product_sk)
	)
END;
GO

IF OBJECT_ID('gold.dim_customer', 'U') IS NULL
BEGIN
	CREATE TABLE gold.dim_customer (
		customer_sk INT IDENTITY(1,1),
		customer_id VARCHAR(30) NOT NULL,
		nik CHAR(16),
		full_name NVARCHAR(100),
		gender CHAR(1),
		birth_date DATE NULL,
		phone_number VARCHAR(20),
		email NVARCHAR(100),
		city NVARCHAR(50),
		province NVARCHAR(50),
		loyalty_tier VARCHAR(30) DEFAULT 'Bronze Member',
		valid_from DATE NOT NULL,
		valid_to DATE NOT NULL,
		is_current BIT DEFAULT 1,
		
		CONSTRAINT pk_customersk PRIMARY KEY (customer_sk)
	)
END;
GO

IF OBJECT_ID('gold.fact_pos_sales', 'U') IS NULL
BEGIN
	CREATE TABLE gold.fact_pos_sales (
		sales_item_sk BIGINT IDENTITY(1,1),
		date_key	INT NOT NULL,
		customer_sk INT NOT NULL,
		product_sk	INT NOT NULL,
		store_sk	INT NOT NULL,

		CONSTRAINT fk_fact_date FOREIGN KEY (date_key)
			REFERENCES gold.dim_date(date_key),
		
		CONSTRAINT fk_fact_customer FOREIGN KEY (customer_sk)
			REFERENCES gold.dim_customer(customer_sk),

		CONSTRAINT fk_fact_product FOREIGN KEY (product_sk)
			REFERENCES gold.dim_product(product_sk),

		CONSTRAINT fk_fact_store FOREIGN KEY (store_sk)
			REFERENCES gold.dim_store(store_sk),

		--Degenerate Dimensions
		transaction_id VARCHAR(50),
		payment_method NVARCHAR(50),

		--Business Dimensions
		quantity INT,
		unit_price DECIMAL(18,2),
		discount_amount DECIMAL(18,2),
		gross_sales_amount DECIMAL(18,2),
		net_sales_amount DECIMAL(18,2),
		cogs_amount DECIMAL(18,2),
		gross_profit DECIMAL(18,2),

		CONSTRAINT pk_sales_item PRIMARY KEY (sales_item_sk)
	)
END;
GO

--4. non-clustered indexes pada table fakta (foregin key lookups)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fact_pos_sales_date_key')
CREATE NONCLUSTERED INDEX IX_fact_pos_sales_date_key
	ON gold.fact_pos_sales (date_key);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fact_pos_sales_customer_sk')
CREATE NONCLUSTERED INDEX IX_fact_pos_sales_customer_sk
	ON gold.fact_pos_sales (customer_sk);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fact_pos_sales_product_sk')
CREATE NONCLUSTERED INDEX IX_fact_pos_sales_product_sk
    ON gold.fact_pos_sales (product_sk);
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_fact_pos_sales_store_sk')
CREATE NONCLUSTERED INDEX IX_fact_pos_sales_store_sk
	ON gold.fact_pos_sales (store_sk);
GO

--index ccomposite untuk pencarian cepat SCD type 2 di dimensi ccustomer
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_dim_customer_lookup')
CREATE NONCLUSTERED INDEX IX_dim_customer_lookup
	ON gold.dim_customer (customer_id, is_current);
GO

--verification
SELECT
	SCHEMA_NAME(schema_id) schema_name,
	name table_name,
	create_date
FROM sys.tables
WHERE SCHEMA_NAME(schema_id) = 'gold'
ORDER BY table_name;

--verification index
SELECT
	OBJECT_SCHEMA_NAME(i.object_id) schema_name,
	OBJECT_NAME(i.object_id) table_name,
	i.name index_name,
	i.type_desc
FROM sys.indexes i
WHERE OBJECT_SCHEMA_NAME(i.object_id) = 'gold'
	AND i.name IS NOT NULL
ORDER BY table_name, index_name;
GO