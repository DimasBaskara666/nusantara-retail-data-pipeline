-- 1. Context aktif di 'NusantaraRetailDW'
USE NusantaraRetailDW;
GO

-- 2. Membuat 7 Ingestion Views di skema 'bronze' (Updatable Views: hanya kolom bisnis)
CREATE OR ALTER VIEW bronze.v_pos_stores AS
SELECT
    store_id,
    store_name,
    store_format,
    city,
    province,
    region,
    opened_date		
FROM bronze.pos_stores;
GO

CREATE OR ALTER VIEW bronze.v_pos_transactions AS
SELECT
    transaction_id,
    store_id,
    customer_id,
    transaction_date,
    payment_method	
FROM bronze.pos_transactions;
GO

CREATE OR ALTER VIEW bronze.v_pos_transaction_items AS
SELECT
    item_id,
    transaction_id,
    product_sku,
    quantity,
    unit_price,
    discount_pct	
FROM bronze.pos_transaction_items;
GO

CREATE OR ALTER VIEW bronze.v_crm_products AS
SELECT
    product_sku,
    product_name,
    category_name,
    subcategory_name,
    unit_cost,
    unit_price			
FROM bronze.crm_products;
GO

CREATE OR ALTER VIEW bronze.v_crm_loyalty_tiers AS
SELECT
    tier_id,
    tier_name,
    min_annual_spend_idr,
    point_multiplier		
FROM bronze.crm_loyalty_tiers;
GO

CREATE OR ALTER VIEW bronze.v_crm_customers AS
SELECT
    customer_id,
    nik,
    full_name,
    gender,
    birth_date,
    phone_number,
    email,
    registration_date	
FROM bronze.crm_customers;
GO

CREATE OR ALTER VIEW bronze.v_crm_customer_addresses AS
SELECT
    address_id,
    customer_id,
    address_street,
    city,
    province,
    postal_code,
    effective_date	
FROM bronze.crm_customer_addresses;
GO

-- 3. Stored Procedure Bulk Ingestion Engine
CREATE OR ALTER PROCEDURE bronze.sp_load_bronze_batch
    @base_path NVARCHAR(500) = 'D:\MHKemnaker\company_research\nusantara-retail-data-pipeline\01_datasets',
    @batch_id  VARCHAR(50)  = NULL
AS
BEGIN
    SET NOCOUNT ON;

    -- Generate batch_id jika tidak disediakan
    IF @batch_id IS NULL
    BEGIN
        SET @batch_id = 'BATCH-' + FORMAT(SYSDATETIME(), 'yyyyMMdd_HHmmss');
    END

    DECLARE @run_id BIGINT;
    DECLARE @sql NVARCHAR(MAX);
    DECLARE @file_path NVARCHAR(500);
    DECLARE @rows_loaded INT;
    DECLARE @error_msg NVARCHAR(MAX);

    ----------------------------------------------------------------------------------------
    -- 1. Ingestion: pos_stores
    ----------------------------------------------------------------------------------------
    BEGIN TRY
        EXEC etl.sp_log_pipeline_run
            @action        = 'START',
            @batch_id      = @batch_id,
            @layer_name    = 'BRONZE',
            @pipeline_step = 'load_bronze_pos_stores',
            @run_id        = @run_id OUTPUT;

        TRUNCATE TABLE bronze.pos_stores;

        SET @file_path = @base_path + '\source_pos\pos_stores.csv';
        SET @sql = N'
            BULK INSERT bronze.v_pos_stores
            FROM ''' + @file_path + N'''
            WITH (
                FORMAT          = ''CSV'',
                FIRSTROW        = 2,
                ROWTERMINATOR   = ''0x0a'',
                TABLOCK
            );';
        EXEC sp_executesql @sql;
        SET @rows_loaded = @@ROWCOUNT;

        UPDATE bronze.pos_stores
        SET 
            _source_file = 'pos_stores.csv',
            _batch_id    = @batch_id
        WHERE _batch_id IS NULL;

        EXEC etl.sp_log_pipeline_run
            @action       = 'END',
            @run_id       = @run_id,
            @status       = 'SUCCESS',
            @rows_read    = @rows_loaded,
            @rows_written = @rows_loaded;
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        EXEC etl.sp_log_pipeline_run
            @action        = 'END',
            @run_id        = @run_id,
            @status        = 'FAILED',
            @error_message = @error_msg;
    END CATCH;

    ----------------------------------------------------------------------------------------
    -- 2. Ingestion: pos_transactions
    ----------------------------------------------------------------------------------------
    BEGIN TRY
        EXEC etl.sp_log_pipeline_run
            @action        = 'START',
            @batch_id      = @batch_id,
            @layer_name    = 'BRONZE',
            @pipeline_step = 'load_bronze_pos_transactions',
            @run_id        = @run_id OUTPUT;

        TRUNCATE TABLE bronze.pos_transactions;

        SET @file_path = @base_path + '\source_pos\pos_transactions.csv';
        SET @sql = N'
            BULK INSERT bronze.v_pos_transactions
            FROM ''' + @file_path + N'''
            WITH (
                FORMAT          = ''CSV'',
                FIRSTROW        = 2,
                ROWTERMINATOR   = ''0x0a'',
                TABLOCK
            );';
        EXEC sp_executesql @sql;
        SET @rows_loaded = @@ROWCOUNT;

        UPDATE bronze.pos_transactions
        SET 
            _source_file = 'pos_transactions.csv',
            _batch_id    = @batch_id
        WHERE _batch_id IS NULL;

        EXEC etl.sp_log_pipeline_run
            @action       = 'END',
            @run_id       = @run_id,
            @status       = 'SUCCESS',
            @rows_read    = @rows_loaded,
            @rows_written = @rows_loaded;
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        EXEC etl.sp_log_pipeline_run
            @action        = 'END',
            @run_id        = @run_id,
            @status        = 'FAILED',
            @error_message = @error_msg;
    END CATCH;

    ----------------------------------------------------------------------------------------
    -- 3. Ingestion: pos_transaction_items
    ----------------------------------------------------------------------------------------
    BEGIN TRY
        EXEC etl.sp_log_pipeline_run
            @action        = 'START',
            @batch_id      = @batch_id,
            @layer_name    = 'BRONZE',
            @pipeline_step = 'load_bronze_pos_transaction_items',
            @run_id        = @run_id OUTPUT;

        TRUNCATE TABLE bronze.pos_transaction_items;

        SET @file_path = @base_path + '\source_pos\pos_transaction_items.csv';
        SET @sql = N'
            BULK INSERT bronze.v_pos_transaction_items
            FROM ''' + @file_path + N'''
            WITH (
                FORMAT          = ''CSV'',
                FIRSTROW        = 2,
                ROWTERMINATOR   = ''0x0a'',
                TABLOCK
            );';
        EXEC sp_executesql @sql;
        SET @rows_loaded = @@ROWCOUNT;

        UPDATE bronze.pos_transaction_items
        SET 
            _source_file = 'pos_transaction_items.csv',
            _batch_id    = @batch_id
        WHERE _batch_id IS NULL;

        EXEC etl.sp_log_pipeline_run
            @action       = 'END',
            @run_id       = @run_id,
            @status       = 'SUCCESS',
            @rows_read    = @rows_loaded,
            @rows_written = @rows_loaded;
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        EXEC etl.sp_log_pipeline_run
            @action        = 'END',
            @run_id        = @run_id,
            @status        = 'FAILED',
            @error_message = @error_msg;
    END CATCH;

    ----------------------------------------------------------------------------------------
    -- 4. Ingestion: crm_products
    ----------------------------------------------------------------------------------------
    BEGIN TRY
        EXEC etl.sp_log_pipeline_run
            @action        = 'START',
            @batch_id      = @batch_id,
            @layer_name    = 'BRONZE',
            @pipeline_step = 'load_bronze_crm_products',
            @run_id        = @run_id OUTPUT;

        TRUNCATE TABLE bronze.crm_products;

        SET @file_path = @base_path + '\source_crm\crm_products.csv';
        SET @sql = N'
            BULK INSERT bronze.v_crm_products
            FROM ''' + @file_path + N'''
            WITH (
                FORMAT          = ''CSV'',
                FIRSTROW        = 2,
                ROWTERMINATOR   = ''0x0a'',
                TABLOCK
            );';
        EXEC sp_executesql @sql;
        SET @rows_loaded = @@ROWCOUNT;

        UPDATE bronze.crm_products
        SET 
            _source_file = 'crm_products.csv',
            _batch_id    = @batch_id
        WHERE _batch_id IS NULL;

        EXEC etl.sp_log_pipeline_run
            @action       = 'END',
            @run_id       = @run_id,
            @status       = 'SUCCESS',
            @rows_read    = @rows_loaded,
            @rows_written = @rows_loaded;
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        EXEC etl.sp_log_pipeline_run
            @action        = 'END',
            @run_id        = @run_id,
            @status        = 'FAILED',
            @error_message = @error_msg;
    END CATCH;

    ----------------------------------------------------------------------------------------
    -- 5. Ingestion: crm_loyalty_tiers
    ----------------------------------------------------------------------------------------
    BEGIN TRY
        EXEC etl.sp_log_pipeline_run
            @action        = 'START',
            @batch_id      = @batch_id,
            @layer_name    = 'BRONZE',
            @pipeline_step = 'load_bronze_crm_loyalty_tiers',
            @run_id        = @run_id OUTPUT;

        TRUNCATE TABLE bronze.crm_loyalty_tiers;

        SET @file_path = @base_path + '\source_crm\crm_loyalty_tiers.csv';
        SET @sql = N'
            BULK INSERT bronze.v_crm_loyalty_tiers
            FROM ''' + @file_path + N'''
            WITH (
                FORMAT          = ''CSV'',
                FIRSTROW        = 2,
                ROWTERMINATOR   = ''0x0a'',
                TABLOCK
            );';
        EXEC sp_executesql @sql;
        SET @rows_loaded = @@ROWCOUNT;

        UPDATE bronze.crm_loyalty_tiers
        SET 
            _source_file = 'crm_loyalty_tiers.csv',
            _batch_id    = @batch_id
        WHERE _batch_id IS NULL;

        EXEC etl.sp_log_pipeline_run
            @action       = 'END',
            @run_id       = @run_id,
            @status       = 'SUCCESS',
            @rows_read    = @rows_loaded,
            @rows_written = @rows_loaded;
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        EXEC etl.sp_log_pipeline_run
            @action        = 'END',
            @run_id        = @run_id,
            @status        = 'FAILED',
            @error_message = @error_msg;
    END CATCH;

    ----------------------------------------------------------------------------------------
    -- 6. Ingestion: crm_customers
    ----------------------------------------------------------------------------------------
    BEGIN TRY
        EXEC etl.sp_log_pipeline_run
            @action        = 'START',
            @batch_id      = @batch_id,
            @layer_name    = 'BRONZE',
            @pipeline_step = 'load_bronze_crm_customers',
            @run_id        = @run_id OUTPUT;

        TRUNCATE TABLE bronze.crm_customers;

        SET @file_path = @base_path + '\source_crm\crm_customers.csv';
        SET @sql = N'
            BULK INSERT bronze.v_crm_customers
            FROM ''' + @file_path + N'''
            WITH (
                FORMAT          = ''CSV'',
                FIRSTROW        = 2,
                ROWTERMINATOR   = ''0x0a'',
                TABLOCK
            );';
        EXEC sp_executesql @sql;
        SET @rows_loaded = @@ROWCOUNT;

        UPDATE bronze.crm_customers
        SET 
            _source_file = 'crm_customers.csv',
            _batch_id    = @batch_id
        WHERE _batch_id IS NULL;

        EXEC etl.sp_log_pipeline_run
            @action       = 'END',
            @run_id       = @run_id,
            @status       = 'SUCCESS',
            @rows_read    = @rows_loaded,
            @rows_written = @rows_loaded;
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        EXEC etl.sp_log_pipeline_run
            @action        = 'END',
            @run_id        = @run_id,
            @status        = 'FAILED',
            @error_message = @error_msg;
    END CATCH;

    ----------------------------------------------------------------------------------------
    -- 7. Ingestion: crm_customer_addresses
    ----------------------------------------------------------------------------------------
    BEGIN TRY
        EXEC etl.sp_log_pipeline_run
            @action        = 'START',
            @batch_id      = @batch_id,
            @layer_name    = 'BRONZE',
            @pipeline_step = 'load_bronze_crm_customer_addresses',
            @run_id        = @run_id OUTPUT;

        TRUNCATE TABLE bronze.crm_customer_addresses;

        SET @file_path = @base_path + '\source_crm\crm_customer_addresses.csv';
        SET @sql = N'
            BULK INSERT bronze.v_crm_customer_addresses
            FROM ''' + @file_path + N'''
            WITH (
                FORMAT          = ''CSV'',
                FIRSTROW        = 2,
                ROWTERMINATOR   = ''0x0a'',
                TABLOCK
            );';
        EXEC sp_executesql @sql;
        SET @rows_loaded = @@ROWCOUNT;

        UPDATE bronze.crm_customer_addresses
        SET 
            _source_file = 'crm_customer_addresses.csv',
            _batch_id    = @batch_id
        WHERE _batch_id IS NULL;

        EXEC etl.sp_log_pipeline_run
            @action       = 'END',
            @run_id       = @run_id,
            @status       = 'SUCCESS',
            @rows_read    = @rows_loaded,
            @rows_written = @rows_loaded;
    END TRY
    BEGIN CATCH
        SET @error_msg = ERROR_MESSAGE();
        EXEC etl.sp_log_pipeline_run
            @action        = 'END',
            @run_id        = @run_id,
            @status        = 'FAILED',
            @error_message = @error_msg;
    END CATCH;

END;
GO

/*
========================================================================================
5. BLOK TESTING & 6. VERIFIKASI ROW COUNT
========================================================================================
*/
-- Eksekusi Procedure Ingestion
EXEC bronze.sp_load_bronze_batch;
GO

-- Verifikasi Row Count 7 Tabel Bronze
SELECT 'bronze.pos_stores' AS table_name, COUNT(*) AS total_rows FROM bronze.pos_stores
UNION ALL
SELECT 'bronze.pos_transactions', COUNT(*) FROM bronze.pos_transactions
UNION ALL
SELECT 'bronze.pos_transaction_items', COUNT(*) FROM bronze.pos_transaction_items
UNION ALL
SELECT 'bronze.crm_products', COUNT(*) FROM bronze.crm_products
UNION ALL
SELECT 'bronze.crm_loyalty_tiers', COUNT(*) FROM bronze.crm_loyalty_tiers
UNION ALL
SELECT 'bronze.crm_customers', COUNT(*) FROM bronze.crm_customers
UNION ALL
SELECT 'bronze.crm_customer_addresses', COUNT(*) FROM bronze.crm_customer_addresses;

-- Verifikasi Log Status Pipeline
SELECT TOP 7 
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
