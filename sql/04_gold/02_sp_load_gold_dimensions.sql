USE NusantaraRetailDW;
GO

CREATE OR ALTER PROCEDURE gold.sp_load_gold_dimensions
	@batch_id  VARCHAR(50) = NULL
AS
BEGIN
	IF @batch_id IS NULL
	BEGIN
		SET @batch_id = 'BATCH-' + FORMAT(SYSDATETIME(), 'yyyyMMdd-HHmmss')
	END

	DECLARE @step_run_id BIGINT;
	DECLARE @rows_loaded INT = 0;
	DECLARE @error_msg NVARCHAR(MAX);

	--silver.pos_store -> gold.dim_date
	BEGIN TRY
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'GOLD',
			@pipeline_step = 'load_gold_dim_date',
			@run_id = @step_run_id OUTPUT;

		;WITH date_series AS (
			--anchor: tanggal mulai
			SELECT CAST('2025-01-01' AS DATE) dt
			UNION ALL
			SELECT DATEADD(DAY, 1, dt)
			FROM date_series
			WHERE dt < '2026-12-31'
		)
		INSERT INTO gold.dim_date(
			date_key, 
			full_date, 
			year, 
			quarter, 
			month, 
			month_name, 
			day_of_month, 
			day_of_week, 
			day_name, 
			is_weekend, 
			is_holiday 
		)
		SELECT
			CAST(FORMAT(dt, 'yyyyMMdd') AS INT) date_key,
			dt,
			YEAR(dt),
			DATEPART(QUARTER, dt),
			MONTH(dt),
			DATENAME(MONTH, dt),
			DAY(dt),
			DATEPART(WEEKDAY, dt),
			DATENAME(WEEKDAY, dt),
			CASE WHEN DATENAME(WEEKDAY, dt) IN ('Saturday','Sunday') THEN 1 ELSE 0 END,
			CASE WHEN FORMAT(dt, 'MM-dd') IN ('01-01', '05-01', '08-17', '12-25') THEN 1 ELSE 0 END
		FROM date_series ds
		WHERE NOT EXISTS (SELECT 1 FROM gold.dim_date d WHERE d.date_key = CAST(FORMAT(ds.dt, 'yyyyMMdd') AS INT))
		OPTION (MAXRECURSION 1000);

		SET @rows_loaded = @@ROWCOUNT;

		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
            @rows_read    = @rows_loaded,
            @rows_written = @rows_loaded;
	END TRY
	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE();
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg
	END CATCH;

	--silver.pos_stores -> gold.dim_store
	BEGIN TRY
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'GOLD',
			@pipeline_step = 'load_dim_store',
			@run_id = @step_run_id OUTPUT;

		INSERT INTO gold.dim_store (
			store_id,
			store_name,
			store_format,
			city,
			province,
			region_group,
			opened_date
		)
		SELECT
			store_id,
			store_name,
			store_format,
			city,
			province,
			region,
			opened_date
		FROM silver.pos_stores s
		WHERE NOT EXISTS (SELECT 1 FROM gold.dim_store g WHERE g.store_id = s.store_id);

		SET @rows_loaded = @@ROWCOUNT;

		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_read = @rows_loaded,
			@rows_written = @rows_loaded;
	END TRY
	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE()
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg;
	END CATCH;
	
	--silver.crm_products -> gold.dim_product
	BEGIN TRY
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'GOLD',
			@pipeline_step = 'load_dim_product',
			@run_id = @step_run_id OUTPUT;

		INSERT INTO gold.dim_product (
			product_sku,
			product_name,
			category_name,
			subcategory_name,
			unit_cost,
			unit_price,
			margin_pct
		)
		SELECT
			product_sku,
			product_name,
			category_name,
			subcategory_name,
			unit_cost,
			unit_price,
			CAST(((unit_price - unit_cost) / NULLIF(unit_price, 0)) * 100 AS DECIMAL(5,2))
		FROM silver.crm_products s
		WHERE NOT EXISTS (SELECT 1 FROM gold.dim_product g WHERE g.product_sku = s.product_sku);
		
		SET @rows_loaded = @@ROWCOUNT;

		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_read = @rows_loaded,
			@rows_written = @rows_loaded;
	END TRY
	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE()
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg;
	END CATCH;

	--gold.dim_customer  dengan Unknown Member (-1) dan SCD Type 2
	BEGIN TRY
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'GOLD',
			@pipeline_step = 'load_dim_customer',
			@run_id =@step_run_id OUTPUT;
		--Unknown Member (-1)
		IF NOT EXISTS (SELECT 1 FROM gold.dim_customer WHERE customer_sk = -1)
		BEGIN
			SET IDENTITY_INSERT gold.dim_customer ON;
			INSERT INTO gold.dim_customer (
				customer_sk, customer_id, full_name, valid_from, valid_to, is_current
			)
			VALUES (-1, 'UNKNOWN', 'Walk-In/Non-Member', '1900-01-01', '9999-12-31', 1);
			SET IDENTITY_INSERT gold.dim_customer OFF;
		END

		--SCD Type 2
		;WITH customer_history AS (
			SELECT
				c.customer_id,
				c.nik,
				c.full_name,
				c.gender,
				c.birth_date,
				c.phone_number,
				c.email,
				a.city,
				a.province,
				COALESCE(a.effective_date, c.registration_date) valid_from,
				LEAD(a.effective_date) OVER(PARTITION BY c.customer_id ORDER BY a.effective_date) next_effective_date
			FROM silver.crm_customers c
			LEFT JOIN silver.crm_customer_addresses a
			ON c.customer_id = a.customer_id
		)
		INSERT INTO gold.dim_customer (
			customer_id, 
			nik, 
			full_name, 
			gender, 
			birth_date, 
			phone_number, 
			email,
			city, 
			province, 
			valid_from, 
			valid_to, 
			is_current
		)
		SELECT
			customer_id, 
			nik, 
			full_name, 
			gender, 
			birth_date, 
			phone_number, 
			email,
			city, 
			province, 
			valid_from, 
			CASE
				WHEN next_effective_date IS NOT NULL THEN DATEADD(DAY, -1, next_effective_date)
				ELSE CAST('9999-12-31' AS DATE)
			END valid_to, 
			CASE
				WHEN next_effective_date IS NOT NULL THEN 0
				ELSE 1
			END is_current
		FROM customer_history ch
		WHERE NOT EXISTS (SELECT 1 FROM gold.dim_customer g WHERE ch.customer_id = g.customer_id AND ch.valid_from = g.valid_from);

		SET @rows_loaded = @@ROWCOUNT;

		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id = @step_run_id,
			@status = 'SUCCESS',
			@rows_read = @rows_loaded,
			@rows_written = @rows_loaded;
	END TRY
	BEGIN CATCH
		SET @error_msg = ERROR_MESSAGE();
		EXEC etl.sp_log_pipeline_run
			@action = 'END',
			@run_id	= @step_run_id,
			@status = 'FAILED',
			@error_message = @error_msg;
	END CATCH;
END;
GO

EXEC gold.sp_load_gold_dimensions;
GO

SELECT 'gold.dim_date' table_name, COUNT(*) total_rows FROM gold.dim_date
UNION ALL
SELECT 'gold.dim_store', COUNT(*) FROM gold.dim_store
UNION ALL
SELECT 'gold.dim_product', COUNT(*) FROM gold.dim_product
UNION ALL
SELECT 'gold.dim_customer', COUNT(*) FROM gold.dim_customer;

SELECT TOP 10 *
FROM gold.dim_customer
WHERE customer_id IN (
	SELECT customer_id FROM gold.dim_customer GROUP BY customer_id HAVING COUNT(*) > 1)
ORDER BY customer_id, valid_from;