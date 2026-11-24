--1. Context aktif di 'NusantaraRetailDW'
USE NusantaraRetailDW;
GO

--2. Membuat Stored Procedure `CREATE OR ALTER PROCEDURE silver.sp_transform_silver_master`
CREATE OR ALTER PROCEDURE silver.sp_transform_silver_master
	@batch_id VARCHAR(50) = NULL
AS
BEGIN
	-- Generate batch_id jika tidak disediakan
	IF @batch_id IS NULL
	BEGIN
		SET @batch_id = 'BATCH-' + FORMAT(SYSDATETIME(), 'yyyyMMdd-HHmmss')
	END

	--3. Logika pembersihan dan pemuatan 4 tabel master (masing-masing dibungkus TRY...CATCH & audit logging)
	
	DECLARE @step_run_id BIGINT;
	DECLARE @rows_affected INT = 0;
	DECLARE @error_msg NVARCHAR(MAX);

	--A.  bronze.pos_stores  ->  silver.pos_stores
	BEGIN TRY
		--1. mulai log
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'SILVER',
			@pipeline_step = 'transform_silver_pos_store',
			@run_id = @step_run_id OUTPUT;

		--2. kosongin silver
		TRUNCATE TABLE silver.pos_stores;

		--3. transform & insert
		INSERT INTO silver.pos_stores (
			store_id,
			store_name,
			store_format,
			city,
			province,
			region,
			opened_date,
			_cleansed_at
		)
		SELECT
			TRIM(store_id),
			TRIM(store_name),
			TRIM(store_format),
			TRIM(city),
			TRIM(province),
			TRIM(region),
			CAST(REPLACE(opened_date, CHAR(13), '') AS DATE),
			SYSDATETIME()
		FROM bronze.pos_stores;

		SET @rows_affected = @@ROWCOUNT;
	
		--4. sukses log
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_read = @rows_affected,
			@rows_written = @rows_affected;
	END TRY
	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE();
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg;
	END CATCH;

	--B.  bronze.crm_products  ->  silver.crm_products
	BEGIN TRY
		--1. Mulai log
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'SILVER',
			@pipeline_step = 'transform_silver_crm_products',
			@run_id = @step_run_id OUTPUT;
		
		--2. kosongin silver
		TRUNCATE TABLE silver.crm_products;

		--3. transform & insert
		INSERT INTO silver.crm_products (
			product_sku			
			,product_name		
			,category_name		
			,subcategory_name	
			,unit_cost			
			,unit_price
			,_cleansed_at
		)
		SELECT
			TRIM(product_sku)			
			,TRIM(product_name)
			,TRIM(category_name)
			,TRIM(subcategory_name)
			,CAST(REPLACE(unit_cost, CHAR(13), '') AS DECIMAL(18,2))
			,CAST(REPLACE(unit_price, CHAR(13), '') AS DECIMAL(18,2))
			,SYSDATETIME()
		FROM bronze.crm_products;

		SET @rows_affected = @@ROWCOUNT;

		--4. sukses log
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_read = @rows_affected,
			@rows_written = @rows_affected;
	END TRY
	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE();
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg;
	END CATCH;

	--C.  bronze.crm_loyalty_tiers  ->  silver.crm_loyalty_tiers
	BEGIN TRY
		--1. mulai log
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'SILVER',
			@pipeline_step = 'transfrom_silver_crm_loyalty_tiers',
			@run_id = @step_run_id OUTPUT;

		--2. kosongin silver
		TRUNCATE TABLE silver.crm_loyalty_tiers;

		--3. transform & insert
		INSERT INTO silver.crm_loyalty_tiers (
			tier_id					
			,tier_name				
			,min_annual_spend_idr	
			,point_multiplier
			,_cleansed_at
		)
		SELECT
			TRIM(tier_id)
			,TRIM(tier_name)
			,CAST(REPLACE(min_annual_spend_idr, CHAR(13), '') AS DECIMAL(18,2))
			,CAST(REPLACE(point_multiplier, CHAR(13), '') AS DECIMAL(5,2))
			,SYSDATETIME()
		FROM bronze.crm_loyalty_tiers;

		SET @rows_affected = @@ROWCOUNT;

		--4. sukses log
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_read = @rows_affected,
			@rows_written = @rows_affected;
	END TRY
	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE();
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg; 
	END CATCH;

	--D.  bronze.crm_customer_addresses  ->  silver.crm_customer_addresses
	BEGIN TRY
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'SILVER',
			@pipeline_step = 'transform_silver_crm_customer_addresses',
			@run_id = @step_run_id OUTPUT;

		TRUNCATE TABLE silver.crm_customer_addresses;

		;WITH ranked_addresses AS (
			SELECT
				TRIM(address_id) address_id,
				TRIM(customer_id) customer_id,
				TRIM(address_street) address_street,
				TRIM(city) city,
				TRIM(province) province,
				TRIM(postal_code) postal_code,
				CAST(REPLACE(effective_date, CHAR(13), '') AS DATE) effective_date,
				ROW_NUMBER() OVER(PARTITION BY address_id ORDER BY _ingested_at DESC) row_num
			FROM bronze.crm_customer_addresses
		)
		INSERT INTO silver.crm_customer_addresses (
			address_id,
			customer_id,
			address_street,
			city,
			province,
			postal_code,
			effective_date,
			_cleansed_at
		)
		SELECT
			address_id,
			customer_id,
			address_street,
			city,
			province,
			postal_code,
			effective_date,
			SYSDATETIME()
		FROM ranked_addresses
		WHERE row_num = 1; --hanya ambil data ranking 1 (paling baru)

		SET @rows_affected = @@ROWCOUNT;

		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_read = @rows_affected,
			@rows_written = @rows_affected;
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

--4. Eksekusi procedure dan verifikasi row count di keempat tabel Silver master
EXEC silver.sp_transform_silver_master;
GO

-- Verification
SELECT 'silver.pos_stores' table_name, COUNT(*) total_rows FROM silver.pos_stores
UNION ALL
SELECT 'silver.crm_products', COUNT(*) FROM silver.crm_products
UNION ALL
SELECT 'silver.crm_loyalty_tiers', COUNT(*) FROM silver.crm_loyalty_tiers
UNION ALL
SELECT 'silver.crm_customer_addresses', COUNT(*) FROM silver.crm_customer_addresses;

SELECT TOP 4
    run_id,
    batch_id,
    layer_name,
    pipeline_step,
    status,
    rows_written,
    start_time,
    end_time
FROM etl.pipeline_run
ORDER BY run_id DESC;
GO