USE NusantaraRetailDW;
GO

CREATE OR ALTER PROCEDURE gold.sp_load_gold_fact_sales
	@batch_id VARCHAR(50) = NULL
AS
BEGIN
	IF @batch_id IS NULL
	BEGIN
		SET @batch_id = 'BATCH-' + FORMAT(SYSDATETIME(), 'yyyyMMdd-HHmmss');
	END

	DECLARE @step_run_id BIGINT;
	DECLARE @rows_loaded INT = 0;
	DECLARE @error_msg NVARCHAR(MAX);

	BEGIN TRY
		EXEC etl.sp_log_pipeline_run
			@action = 'START',
			@batch_id = @batch_id,
			@layer_name = 'GOLD',
			@pipeline_step = 'load_gold_fact_sales',
			@run_id = @step_run_id OUTPUT;

		TRUNCATE TABLE gold.fact_pos_sales;

		INSERT INTO gold.fact_pos_sales (
			date_key,
			customer_sk,
			product_sk,
			store_sk,
			transaction_id,
			payment_method,
			quantity,
			unit_price,
			discount_amount,
			gross_sales_amount,
			net_sales_amount,
			cogs_amount,
			gross_profit
		)
		SELECT
			d.date_key,
			COALESCE(c_hist.customer_sk, c_curr.customer_sk, -1) customer_sk,
			p.product_sk,
			s.store_sk,
			t.transaction_id,
			t.payment_method,
			i.quantity,
			i.unit_price,
				--discount amount
			CAST((i.quantity * i.unit_price) * (i.discount_pct / 100.0) AS DECIMAL(18,2)) discount_amount,
				--gross sales
			CAST(i.quantity * i.unit_price AS DECIMAL(18,2)) gross_sales_amount,
				--Net sales (gross - discount)
			CAST((i.quantity * i.unit_price) - ((i.quantity * i.unit_price) * (i.discount_pct / 100.00 )) AS DECIMAL(18,2)) net_sales_amount,
				--COGS (modal)
			CAST(i.quantity * p.unit_cost AS DECIMAL(18,2)) cogs_amount,
				--griss profit (net sales - cogs)
			CAST((i.quantity * i.unit_price) - ((i.quantity * i.unit_price) * (i.discount_pct / 100.00 )) - (i.quantity * p.unit_cost) AS DECIMAL(18,2)) gross_profit
		FROM silver.pos_transaction_items i
		INNER JOIN silver.pos_transactions t
		ON i.transaction_id =  t.transaction_id
		INNER JOIN gold.dim_date d
		ON CAST(t.transaction_date AS DATE) = d.full_date
		INNER JOIN gold.dim_store s
		ON t.store_id = s.store_id
		INNER JOIN gold.dim_product p
		ON i.product_sku = p.product_sku
		LEFT JOIN gold.dim_customer c_hist
		ON t.customer_id = c_hist.customer_id
			AND CAST(t.transaction_date AS DATE) BETWEEN c_hist.valid_from AND c_hist.valid_to
		LEFT JOIN gold.dim_customer c_curr
		ON t.customer_id = c_curr.customer_id
			AND c_curr.is_current = 1;
		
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
			@run_id = @step_run_id,
			@status = 'FAILED',
			@error_message= @error_msg;
	END CATCH;
END;
GO

EXEC gold.sp_load_gold_fact_sales;
GO

SELECT
	COUNT(*) total_fact_sales,
	SUM(gross_sales_amount) total_gross_revenue,
	SUM(net_sales_amount) total_net_revenue,
	SUM(gross_profit) total_gross_profit
FROM gold.fact_pos_sales;

SELECT
	CASE
		WHEN customer_sk = -1 THEN 'Non-Member / Quarantined (-1)' ELSE 'Registed Member'
	END customer_type,
	COUNT(*) total_items,
	SUM(net_sales_amount) total_net_sales
FROM gold.fact_pos_sales
GROUP BY CASE WHEN customer_sk = -1 THEN 'Non-Member / Quarantined (-1)' ELSE 'Registed Member' END;
GO