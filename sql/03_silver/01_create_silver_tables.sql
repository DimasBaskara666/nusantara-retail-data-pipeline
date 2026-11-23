--1. Script memastikan context eksekusi aktif di database 'NusantaraRetailDW'.
USE NusantaraRetailDW;
GO

--2. Membuat 7 tabel conformed di skema 'silver' secara defensif (IF OBJECT_ID IS NULL)

IF OBJECT_ID('silver.pos_stores', 'U') IS NULL
BEGIN
	CREATE TABLE silver.pos_stores (
		store_id	VARCHAR(20),
		store_name  NVARCHAR(100),
		store_format VARCHAR(20),
		city NVARCHAR(50),
		province NVARCHAR(50),
		region VARCHAR(30),
		opened_date DATE NOT NULL,
		_cleansed_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),

		CONSTRAINT pk_storeid PRIMARY KEY (store_id)
	);
END
GO

IF OBJECT_ID('silver.crm_products', 'U') IS NULL
BEGIN
	CREATE TABLE silver.crm_products (
		product_sku VARCHAR(30),
		product_name NVARCHAR(100),
		category_name NVARCHAR(50),
		subcategory_name NVARCHAR(50),
		unit_cost DECIMAL(18,2) NOT NULL,
		unit_price DECIMAL(18,2) NOT NULL,
		_cleansed_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),

		CONSTRAINT pk_productsku PRIMARY KEY (product_sku)
	);
END
GO

IF OBJECT_ID('silver.crm_loyalty_tiers', 'U') IS NULL
BEGIN
	CREATE TABLE silver.crm_loyalty_tiers (
		tier_id VARCHAR(20),
		tier_name NVARCHAR(50),
		min_annual_spend_idr DECIMAL(18,2) NOT NULL,
		point_multiplier DECIMAL(5,2) NOT NULL,
		_cleansed_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),

		CONSTRAINT pk_tierid PRIMARY KEY (tier_id)
	);
END
GO

IF OBJECT_ID('silver.crm_customers', 'U') IS NULL
BEGIN
	CREATE TABLE silver.crm_customers (
		customer_id VARCHAR(30),
		nik CHAR(16) NOT NULL,
		full_name NVARCHAR(100),
		gender CHAR(1) NOT NULL,
		birth_date DATE NOT NULL,
		phone_number VARCHAR(20),
		email NVARCHAR(100),
		registration_date DATE NOT NULL,
		_cleansed_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),

		CONSTRAINT pk_customerid PRIMARY KEY (customer_id)
	);
END
GO

IF OBJECT_ID('silver.crm_customer_addresses', 'U') IS NULL
BEGIN
	CREATE TABLE silver.crm_customer_addresses (
		address_id VARCHAR(30),
		customer_id VARCHAR(30) NOT NULL,
		address_street NVARCHAR(500),
		city NVARCHAR(50),
		province NVARCHAR(50),
		postal_code VARCHAR(10),
		effective_date DATE NOT NULL,
		_cleansed_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),

		CONSTRAINT pk_addressid PRIMARY KEY (address_id)
	);
END
GO

IF OBJECT_ID('silver.pos_transactions', 'U') IS NULL
BEGIN
	CREATE TABLE silver.pos_transactions (
		transaction_id VARCHAR(50),
		store_id VARCHAR(20) NOT NULL,
		customer_id VARCHAR(30) NULL,
		transaction_date DATETIME2(0) NOT NULL,
		payment_method NVARCHAR(50),
		_cleansed_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),

		CONSTRAINT pk_transactionid PRIMARY KEY (transaction_id)
	);
END
GO

IF OBJECT_ID('silver.pos_transaction_items', 'U') IS NULL
BEGIN
	CREATE TABLE silver.pos_transaction_items (
		item_id BIGINT,
		transaction_id VARCHAR(50) NOT NULL,
		product_sku VARCHAR(30) NOT NULL,
		quantity INT NOT NULL,
		unit_price DECIMAL(18,2) NOT NULL,
		discount_pct DECIMAL(5,2) NOT NULL,
		_cleansed_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),

		CONSTRAINT pk_itemid PRIMARY KEY (item_id)
	);
END
GO

--3. Membuat 3 tabel karantina di skema 'silver_quarantine'

IF OBJECT_ID('silver_quarantine.crm_customers','U') IS NULL
BEGIN
	CREATE TABLE silver_quarantine.crm_customers (
		-- Auditability
		quarantine_id BIGINT IDENTITY(1,1) PRIMARY KEY,
		reject_reason NVARCHAR(255) NOT NULL,
		error_code VARCHAR(30) NOT NULL,
		quarantined_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		batch_id VARCHAR(50) NULL,

		--Junk
		customer_id NVARCHAR(100),
		nik NVARCHAR(100),
		full_name NVARCHAR(100),
		gender NVARCHAR(100),
		birth_date NVARCHAR(100),
		phone_number NVARCHAR(100),
		email NVARCHAR(100),
		registration_date NVARCHAR(100)
	);
END
GO

IF OBJECT_ID('silver_quarantine.pos_transactions','U') IS NULL
BEGIN
	CREATE TABLE silver_quarantine.pos_transactions (
		-- Auditability
		quarantine_id BIGINT IDENTITY(1,1) PRIMARY KEY,
		reject_reason NVARCHAR(255) NOT NULL,
		error_code VARCHAR(30) NOT NULL,
		quarantined_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		batch_id VARCHAR(50) NULL,

		--Junk
		transaction_id NVARCHAR(100),
		store_id NVARCHAR(100),
		customer_id NVARCHAR(100),
		transaction_date NVARCHAR(100),
		payment_method NVARCHAR(100)
	);
END
GO

IF OBJECT_ID('silver_quarantine.pos_transaction_items','U') IS NULL
BEGIN
	CREATE TABLE silver_quarantine.pos_transaction_items (
		-- Auditability
		quarantine_id BIGINT IDENTITY(1,1) PRIMARY KEY,
		reject_reason NVARCHAR(255) NOT NULL,
		error_code VARCHAR(30) NOT NULL,
		quarantined_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		batch_id VARCHAR(50) NULL,

		--Junk
		item_id NVARCHAR(100),
		transaction_id NVARCHAR(100),
		product_sku NVARCHAR(100),
		quantity NVARCHAR(100),
		unit_price NVARCHAR(100),
		discount_pct NVARCHAR(100)
	);
END
GO

--4. Di akhir script, query SELECT dari sys.tables untuk memastikan 7 tabel silver dan 3 tabel silver_quarantine telah terdaftar.
SELECT
	SCHEMA_NAME(schema_id) schema_name,
	name table_name,
	create_date
FROM sys.tables
WHERE SCHEMA_NAME(schema_id) IN ('silver','silver_quarantine')
ORDER BY schema_name;
GO