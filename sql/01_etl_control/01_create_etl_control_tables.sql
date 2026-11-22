-- 1. Script memastikan context eksekusi aktif di database 'NusantaraRetailDW'.
USE NusantaraRetailDW;
GO

-- 2. Membuat tabel audit `etl.pipeline_run` jika belum ada dengan struktur:
IF OBJECT_ID('etl.pipeline_run', 'U') IS NULL
BEGIN CREATE TABLE etl.pipeline_run (
    run_id BIGINT IDENTITY(1,1) NOT NULL,
    batch_id VARCHAR(50) NOT NULL,
    layer_name VARCHAR(20) NOT NULL, -- ('BRONZE', 'SILVER', 'GOLD')
    pipeline_step VARCHAR(100) NOT NULL, -- (contoh: 'load_bronze_pos_transactions')
    start_time DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
    end_time DATETIME2(3) NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'RUNNING', -- ('RUNNING', 'SUCCESS', 'FAILED')
    rows_read INT NULL DEFAULT 0,
    rows_written INT NULL DEFAULT 0,
    rows_quarantined INT NULL DEFAULT NULL,
    error_message NVARCHAR(MAX) NULL

    CONSTRAINT pk_runid PRIMARY KEY (run_id)
);
END

IF OBJECT_ID('etl.dq_rules_catalog','U') IS NULL 
BEGIN CREATE TABLE etl.dq_rules_catalog (
    rule_id VARCHAR(20), -- (contoh: 'DQ-001')
    entity_name VARCHAR(50) NOT NULL, -- (contoh: 'pos_transactions', 'pos_items', 'crm_customers')
    column_name VARCHAR(50) NOT NULL,
    rule_type VARCHAR(30) NOT NULL, -- ('NOT_NULL', 'RANGE', 'REGEX_LENGTH', 'VALID_DATE')
    validation_logic NVARCHAR(255) NOT NULL,
    severity VARCHAR(20) NOT NULL, -- ('CRITICAL', 'WARNING')
    is_active BIT NOT NULL DEFAULT 1

    CONSTRAINT pk_ruleid PRIMARY KEY (rule_id)
);
END

-- 4. Seeding 5 aturan Data Quality awal (Defensif via WHERE NOT EXISTS)
INSERT INTO etl.dq_rules_catalog (
    rule_id,
    entity_name,
    column_name,
    rule_type,
    validation_logic,
    severity,
    is_active
)
SELECT
    src.rule_id,
    src.entity_name,
    src.column_name,
    src.rule_type,
    src.validation_logic,
    src.severity,
    src.is_active
FROM (
    VALUES
    (
        'DQ-001', 
        'pos_transactions', 
        'transaction_id', 
        'NOT_NULL', 
        'transaction_id IS NOT NULL', 
        'CRITICAL', 
        1
    ),
    (
        'DQ-002', 
        'pos_items', 
        'quantity', 
        'RANGE', 
        'quantity > 0 AND quantity <= 1000', 
        'CRITICAL', 
        1
    ),
    (
        'DQ-003', 
        'pos_items', 
        'unit_price', 
        'RANGE', 
        'unit_price > 0', 
        'CRITICAL', 
        1
    ),
    (
        'DQ-004', 
        'crm_customers', 
        'nik', 
        'REGEX_LENGTH', 
        'LEN(TRIM(nik)) = 16 AND nik NOT LIKE ''%[^0-9]%''', 
        'CRITICAL', 
        1
    ),
    (
        'DQ-005', 
        'crm_customers', 
        'birth_date', 
        'VALID_DATE', 
        'birth_date <= CAST(SYSDATETIME() AS DATE) AND birth_date >= ''1920-01-01''', 
        'WARNING', 
        1
    )
) src(rule_id, entity_name, column_name, rule_type, validation_logic, severity, is_active)
WHERE NOT EXISTS (
    SELECT 1
    FROM etl.dq_rules_catalog tgt
    WHERE tgt.rule_id = src.rule_id
);
GO

-- 5. Verifikasi isi tabel control plane
SELECT  * 
FROM etl.dq_rules_catalog;
SELECT TOP 5 *
FROM etl.pipeline_run;
GO