--1. Script memastikan context eksekusi aktif di database
USE NusantaraRetailDW;
GO

--2. Membuat 7 tabel staging di skema  bronze  secara defensif (DROP IF EXISTS atau IF OBJECT_ID IS NULL):

--A. POS System Tables
IF OBJECT_ID('bronze.pos_stores', 'U') IS NULL
BEGIN
	CREATE TABLE bronze.pos_stores (
		store_id		NVARCHAR(100),
		store_name		NVARCHAR(100),
		store_format	NVARCHAR(100),
		city			NVARCHAR(100),
		province		NVARCHAR(100),
		region			NVARCHAR(100),
		opened_date		NVARCHAR(100),
		
		-- Auditability
		_ingested_at	DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		_source_file	NVARCHAR(100) NULL,
		_batch_id		VARCHAR(50) NULL
	);
END

IF OBJECT_ID('bronze.pos_transactions', 'U') IS NULL
BEGIN
	CREATE TABLE bronze.pos_transactions (
		transaction_id	NVARCHAR(100),
		store_id		NVARCHAR(100),
		customer_id		NVARCHAR(100),
		transaction_date NVARCHAR(100),
		payment_method	NVARCHAR(100),

		-- Auditability
		_ingested_at	DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		_source_file	NVARCHAR(100) NULL,
		_batch_id		VARCHAR(50) NULL
	);
END

IF OBJECT_ID('bronze.pos_transaction_items', 'U') IS NULL
BEGIN
	CREATE TABLE bronze.pos_transaction_items (
		item_id			NVARCHAR(100),
		transaction_id	NVARCHAR(100),
		product_sku		NVARCHAR(100),
		quantity		NVARCHAR(100),
		unit_price		NVARCHAR(100),
		discount_pct	NVARCHAR(100),
		
		-- Auditability
		_ingested_at	DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		_source_file	NVARCHAR(100) NULL,
		_batch_id		VARCHAR(50) NULL
	);
END

-- B. CRM System Tables
IF OBJECT_ID('bronze.crm_products', 'U') IS NULL
BEGIN
	CREATE TABLE bronze.crm_products (
		product_sku			NVARCHAR(100),
		product_name		NVARCHAR(100),
		category_name		NVARCHAR(100),
		subcategory_name	NVARCHAR(100),
		unit_cost			NVARCHAR(100),
		unit_price			NVARCHAR(100),

		-- Auditability
		_ingested_at	DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		_source_file	NVARCHAR(100) NULL,
		_batch_id		VARCHAR(50) NULL
	);
END

IF OBJECT_ID('bronze.crm_loyalty_tiers', 'U') IS NULL
BEGIN
	CREATE TABLE bronze.crm_loyalty_tiers (
		tier_id					NVARCHAR(100),
		tier_name				NVARCHAR(100),
		min_annual_spend_idr	NVARCHAR(100),
		point_multiplier		NVARCHAR(100),

		-- Auditability
		_ingested_at	DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		_source_file	NVARCHAR(100) NULL,
		_batch_id		VARCHAR(50) NULL
	);
END

IF OBJECT_ID('bronze.crm_customers', 'U') IS NULL
BEGIN
	CREATE TABLE bronze.crm_customers (
		customer_id			NVARCHAR(100),
		nik					NVARCHAR(100),
		full_name			NVARCHAR(100),
		gender				NVARCHAR(100),
		birth_date			NVARCHAR(100),
		phone_number		NVARCHAR(100),
		email				NVARCHAR(100),
		registration_date	NVARCHAR(100),

		-- Auditability
		_ingested_at	DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		_source_file	NVARCHAR(100) NULL,
		_batch_id		VARCHAR(50) NULL
	);
END

IF OBJECT_ID('bronze.crm_customer_addresses', 'U') IS NULL
BEGIN
	CREATE TABLE bronze.crm_customer_addresses (
		address_id		NVARCHAR(100),
		customer_id		NVARCHAR(100),
		address_street	NVARCHAR(500),
		city			NVARCHAR(100),
		province		NVARCHAR(100),
		postal_code		NVARCHAR(100),
		effective_date	NVARCHAR(100),

		-- Auditability
		_ingested_at	DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
		_source_file	NVARCHAR(100) NULL,
		_batch_id		VARCHAR(50) NULL
	);
END

-- Verification Tables
SELECT
	SCHEMA_NAME(schema_id) schema_name,
	name table_name,
	create_date
FROM sys.tables
WHERE SCHEMA_NAME(schema_id) = 'bronze'
ORDER BY table_name;
GO