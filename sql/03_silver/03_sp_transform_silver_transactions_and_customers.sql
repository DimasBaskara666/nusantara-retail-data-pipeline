--1. Context aktif di 'NusantaraRetailDW
USE NusantaraRetailDW;
GO

--2. Membuat Stored Procedure `CREATE OR ALTER PROCEDURE silver.sp_transform_silver_transactions_and_customers`
CREATE OR ALTER PROCEDURE silver.sp_transform_silver_transactions_and_customers
	@batch_id VARCHAR(50) = NULL
AS
BEGIN
	IF @batch_id IS NULL
	BEGIN
		SET @batch_id = 'BATCH-' + FORMAT(SYSDATETIME(), 'yyyyMMdd-HHmmss')
	END

	DECLARE @step_run_id BIGINT;
	DECLARE @rows_written INT = 0;
	DECLARE @rows_quarantined INT = 0;
	DECLARE @error_msg NVARCHAR(MAX);

	BEGIN TRY
		--3. Logika Pemrosesan Pelanggan ( crm_customers )
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'SILVER',
			@pipeline_step = 'transform_crm_customers',
			@run_id = @step_run_id OUTPUT;
		
		TRUNCATE TABLE silver_quarantine.crm_customers;
		TRUNCATE TABLE silver.crm_customers;

		-- 1. temp table validated_customers pengganti CTE
		DROP TABLE IF EXISTS #validated_customers;

		SELECT
			TRIM(customer_id) customer_id,
			REPLACE(REPLACE(TRIM(nik), '-', ''), ' ','') clean_nik,
			TRIM(full_name) full_name,
			TRIM(gender) gender,
			COALESCE(TRY_CONVERT(DATE, birth_date, 120),TRY_CONVERT(DATE, birth_date, 103)) parsed_birth_date,
			CASE 
				WHEN TRIM(phone_number) LIKE '08%' THEN '+62' + SUBSTRING(TRIM(phone_number), 2, 20)
				WHEN TRIM(phone_number) LIKE '628%' THEN '+' + TRIM(phone_number)
				ELSE TRIM(phone_number)
			END clean_phone,
			TRIM(email) email,
			COALESCE(TRY_CONVERT(DATE, REPLACE(registration_date, CHAR(13),''), 103), TRY_CONVERT(DATE, REPLACE(registration_date, CHAR(13),''), 120)) parsed_reg_date,
			ROW_NUMBER() OVER(PARTITION BY TRIM(customer_id) ORDER BY _ingested_at DESC) row_num,


			-- (RAW) quarantine
			nik raw_nik,
			birth_date raw_birth_date,
			phone_number raw_phone_number

		INTO #validated_customers
		FROM bronze.crm_customers
 		
		--A. Karantina (silver_quarantine.crm_customers)
		INSERT INTO silver_quarantine.crm_customers (
			reject_reason,
			error_code,
			quarantined_at,
			batch_id,
			customer_id,
			nik,
			full_name,
			gender,
			birth_date,
			phone_number,
			email,
			registration_date
		)
		SELECT
			CASE
				WHEN LEN(clean_nik) != 16 OR clean_nik LIKE '%[^0-9]%' THEN 'Invalid NIK format: Length mush be 16 numeric digits'
				WHEN parsed_birth_date IS NULL OR parsed_birth_date > CAST(SYSDATETIME() AS DATE) THEN 'Invalid birth date: Date is future or unparseble'
			END,
			CASE
				WHEN LEN(clean_nik) != 16 OR clean_nik LIKE '%[^0-9]%' THEN 'ERR_NIK_INVALID'
				ELSE 'ERR_BIRTH_DATE_INVALID'
			END,
			SYSDATETIME(),
			@batch_id,
			customer_id,
			raw_nik,
			full_name,
			gender,
			raw_birth_date,
			raw_phone_number,
			email,
			parsed_reg_date
		FROM #validated_customers
		WHERE row_num = 1 AND (
			(LEN(clean_nik) != 16 
			OR clean_nik LIKE '%[^0-9]%') 
			OR (parsed_birth_date IS NULL 
			OR parsed_birth_date > CAST(SYSDATETIME() AS DATE)));

		SET @rows_quarantined = @@ROWCOUNT;

		----B. Clean (silver.pos_transactions)
		INSERT INTO silver.crm_customers (
			customer_id,
			nik,
			full_name,
			gender,
			birth_date,
			phone_number,
			email,
			registration_date
		)
		SELECT
			customer_id,
			clean_nik,
			full_name,
			gender,
			parsed_birth_date,
			clean_phone,
			email,
			parsed_reg_date
		FROM #validated_customers
		WHERE
			row_num = 1
			AND LEN(clean_nik) = 16
			AND gender IN ('P','L')
			AND clean_nik NOT LIKE '%[^0-9]%'
			AND parsed_birth_date <= CAST(SYSDATETIME() AS DATE);
		
		SET @rows_written = @@ROWCOUNT;

		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_quarantined = @rows_quarantined,
			@rows_written = @rows_written;

		DROP TABLE IF EXISTS #validated_customers;
	END TRY

	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE();
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg;
	END CATCH;

	--4. Logika Pemrosesan Transaksi ( pos_transactions )
	BEGIN TRY
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'SILVER',
			@pipeline_step = 'transform_pos_transactions',
			@run_id = @step_run_id OUTPUT;

		TRUNCATE TABLE silver_quarantine.pos_transactions;
		TRUNCATE TABLE silver.pos_transactions;

		DROP TABLE IF EXISTS #stg_pos_transactions;

		SELECT
			TRIM(transaction_id) transaction_id,
			TRIM(store_id) store_id,
			NULLIF(TRIM(customer_id), '') customer_id,
			COALESCE(TRY_CONVERT(DATETIME2(0), transaction_date, 120),TRY_CONVERT(DATETIME2(0), transaction_date, 103)) parsed_trx_date,
			TRIM(REPLACE(payment_method, CHAR(13), '')) payment_method,
			ROW_NUMBER() OVER(PARTITION BY TRIM(transaction_id) ORDER BY _ingested_at DESC) row_num,

			-- RAW quarantine
			transaction_date raw_trx_date
		INTO #stg_pos_transactions
		FROM bronze.pos_transactions
		
		--A. Karantina (silver_quarantine.pos_transactions):
		INSERT INTO silver_quarantine.pos_transactions (
			reject_reason,
			error_code,
			quarantined_at,
			batch_id,
			transaction_id,
			store_id,
			customer_id,
			transaction_date,
			payment_method
		)
		SELECT
			CASE
				WHEN parsed_trx_date IS NULL THEN 'Invalid transaction date format: Unable to parse to DATETIME2'
			END,
			CASE
				WHEN parsed_trx_date IS NULL THEN 'ERR_INVALID_DATE_FORMAT'
			END,
			SYSDATETIME(),
			@batch_id,
			transaction_id,
			store_id,
			customer_id,
			raw_trx_date,
			payment_method
		FROM #stg_pos_transactions
		WHERE row_num = 1 AND parsed_trx_date IS NULL;

		SET @rows_quarantined = @@ROWCOUNT;

		--B. Clean (silver.pos_transactions)
		INSERT INTO silver.pos_transactions (
			transaction_id,
			store_id,
			customer_id,
			transaction_date,
			payment_method,
			_cleansed_at
		)
		SELECT
			transaction_id,
			store_id,
			customer_id,
			parsed_trx_date,
			payment_method,
			SYSDATETIME()
		FROM #stg_pos_transactions
		WHERE row_num = 1 AND parsed_trx_date IS NOT NULL;
		
		SET @rows_written = @@ROWCOUNT;

		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_quarantined = @rows_quarantined,
			@rows_written = @rows_written;
		
		DROP TABLE IF EXISTS #stg_pos_transactions;
	END TRY
	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE();
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg;
	END CATCH;

	--5. Logika Pemrosesan Item Transaksi ( pos_transaction_items )
	BEGIN TRY
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'SILVER',
			@pipeline_step = 'transform_pos_transaction_items',
			@run_id = @step_run_id OUTPUT;

		TRUNCATE TABLE silver_quarantine.pos_transaction_items;
		TRUNCATE TABLE silver.pos_transaction_items;

		DROP TABLE IF EXISTS #stg_pos_transaction_items;

		SELECT
			TRIM(item_id) item_id,
		    TRIM(transaction_id) transaction_id,
		    TRIM(product_sku) product_sku,
		    TRY_CAST(quantity AS INT) quantity,
		    TRY_CAST(unit_price AS DECIMAL(18,2)) unit_price,
		    TRY_CAST(REPLACE(discount_pct, CHAR(13), '') AS DECIMAL(5,2)) discount_pct,
		    ROW_NUMBER() OVER(PARTITION BY TRIM(item_id) ORDER BY _ingested_at DESC) row_num
		INTO #stg_pos_transaction_items
		FROM bronze.pos_transaction_items;

		--A. Karantina (silver_quarantine.pos_transaction_items)
		INSERT INTO silver_quarantine.pos_transaction_items (
			reject_reason,
			error_code,
			quarantined_at,
			batch_id,
			item_id,
			transaction_id,
			product_sku,
			quantity,
			unit_price,
			discount_pct
		)
		SELECT
			CASE
				WHEN quantity <= 0 THEN 'Quantity must be > 0'
				WHEN unit_price <= 0 THEN 'Unit price must be > 0'
				WHEN product_sku NOT IN (SELECT product_sku FROM silver.crm_products) THEN 'Orphan SKU not in master'
				ELSE 'Invalid item data'
			END,
			CASE
				WHEN quantity <= 0 THEN 'ERR_QTY_NON_POSITIVE'
				WHEN unit_price <= 0 THEN 'ERR_PRICE_ZERO_OR_NEGATIVE'
				ELSE 'ERR_ORPHAN_SKU'
			END,
			SYSDATETIME(),
			@batch_id,
			item_id,
			transaction_id,
			product_sku,
			quantity,
			unit_price,
			discount_pct
		FROM #stg_pos_transaction_items
		WHERE row_num = 1 AND (
			quantity <= 0
			OR quantity IS NULL
			OR unit_price <= 0 
			OR unit_price IS NULL
			OR product_sku NOT IN (SELECT product_sku FROM silver.crm_products));
		
		SET @rows_quarantined = @@ROWCOUNT;

		--B. Clean (silver.pos_transaction_items)
		INSERT INTO silver.pos_transaction_items (
			item_id,
			transaction_id,
			product_sku,
			quantity,
			unit_price,
			discount_pct,
			_cleansed_at
		)
		SELECT
			item_id,
			transaction_id,
			product_sku,
			quantity,
			unit_price,
			discount_pct,
			SYSDATETIME()
		FROM #stg_pos_transaction_items
		WHERE
			row_num = 1
			AND quantity > 0
			AND unit_price > 0
			AND product_sku IN (SELECT product_sku FROM silver.crm_products);

		SET @rows_written = @@ROWCOUNT;

		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_quarantined = @rows_quarantined,
			@rows_written = @rows_written;

		DROP TABLE IF EXISTS #stg_pos_transaction_items;
	END TRY
	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE();
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg;
	END CATCH;
END;
GO

EXEC silver.sp_transform_silver_transactions_and_customers;
GO

--Verification
SELECT 'silver_quarantine.crm_customers' table_name, COUNT(*) total_rows FROM silver_quarantine.crm_customers
UNION ALL
SELECT 'silver_quarantine.pos_transactions', COUNT(*) FROM silver_quarantine.pos_transactions
UNION ALL
SELECT 'silver_quarantine.pos_transaction_items', COUNT(*) FROM silver_quarantine.pos_transaction_items
UNION ALL
SELECT 'silver.crm_customers', COUNT(*) FROM silver.crm_customers
UNION ALL
SELECT 'silver.pos_transactions', COUNT(*) FROM silver.pos_transactions
UNION ALL
SELECT 'silver.pos_transaction_items', COUNT(*) FROM silver.pos_transaction_items;

SELECT TOP 3
	run_id,
    batch_id,
    layer_name,
    pipeline_step,
    status,
    rows_written,
	rows_quarantined,
	error_message,
    start_time,
    end_time
FROM etl.pipeline_run
ORDER BY run_id DESC;
GO