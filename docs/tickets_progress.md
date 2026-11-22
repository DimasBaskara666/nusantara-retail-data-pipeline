========================================================================================
TICKET: [DE-101] Provisioning NusantaraRetailDW Database & Isolated Schemas
STATUS: [COMPLETED]
PRIORITY: Blocker / High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/00_init/01_create_database_and_schemas.sql
COMPLETED AT: 2026-11-23 02:50:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Untuk menampung seluruh arsitektur Medallion dan sistem kontrol audit Nusantara Retail,
   kita memerlukan satu database analitik terdedikasi di SQL Server yang membagi akses
   serta tata kelola data ke dalam 5 skema independen.

2. TARGET ARTIFACT:
   sql/00_init/01_create_database_and_schemas.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Script memastikan context eksekusi awal ada di database 'master'.
   [x] 2. Melakukan pengecekan defensif: jika database 'NusantaraRetailDW' belum ada,
          buat database tersebut (CREATE DATABASE NusantaraRetailDW).
   [x] 3. Mengalihkan context eksekusi aktif ke database 'NusantaraRetailDW' (USE ...).
   [x] 4. Membuat 5 skema berikut jika belum ada:
          - 'etl'               -> Control Plane & Pipeline Metadata
          - 'bronze'            -> Raw Staging Area
          - 'silver'            -> Cleansed & Conformed Layer
          - 'silver_quarantine' -> Rejected / Dead-letter Records
          - 'gold'              -> Kimball Star Schema (Dims & Facts)
   [x] 5. Script bersifat idempotent (dapat dijalankan berulang kali tanpa melempar error).
   [x] 6. Di baris akhir script, tuliskan query SELECT untuk memverifikasi bahwa kelima
          skema tersebut benar-benar sudah terdaftar di sys.schemas.

========================================================================================
TICKET: [DE-102] Provisioning Control Plane Tables (Audit Log & DQ Rules Catalog)
STATUS: [IN PROGRESS]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/01_etl_control/01_create_etl_control_tables.sql
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Untuk membedakan pipeline kita dari proyek tutorial biasa, seluruh proses batch ETL
   wajib memiliki sistem audit logging (mencatat runtime, row count, status, error message)
   serta katalog aturan validasi data (Data Quality Rules Catalog).

2. TARGET ARTIFACT:
   Buat file baru di path:
   nusantara-retail-data-pipeline/sql/01_etl_control/01_create_etl_control_tables.sql

3. ACCEPTANCE CRITERIA:
   [ ] 1. Script memastikan context eksekusi aktif di database 'NusantaraRetailDW'.
   [ ] 2. Membuat tabel audit `etl.pipeline_run` jika belum ada dengan struktur:
          - run_id           : BIGINT IDENTITY(1,1) PRIMARY KEY
          - batch_id         : VARCHAR(50) NOT NULL
          - layer_name       : VARCHAR(20) NOT NULL ('BRONZE', 'SILVER', 'GOLD')
          - pipeline_step    : VARCHAR(100) NOT NULL (e.g. 'load_bronze_pos_transactions')
          - start_time       : DATETIME2(3) NOT NULL DEFAULT SYSDATETIME()
          - end_time         : DATETIME2(3) NULL
          - status           : VARCHAR(20) NOT NULL DEFAULT 'RUNNING' ('RUNNING', 'SUCCESS', 'FAILED')
          - rows_read        : INT NULL DEFAULT 0
          - rows_written     : INT NULL DEFAULT 0
          - rows_quarantined : INT NULL DEFAULT 0
          - error_message    : NVARCHAR(MAX) NULL
   [ ] 3. Membuat tabel katalog aturan `etl.dq_rules_catalog` jika belum ada dengan struktur:
          - rule_id          : VARCHAR(20) PRIMARY KEY (e.g. 'DQ-001')
          - entity_name      : VARCHAR(50) NOT NULL (e.g. 'pos_transactions', 'pos_items', 'crm_customers')
          - column_name      : VARCHAR(50) NOT NULL
          - rule_type        : VARCHAR(30) NOT NULL ('NOT_NULL', 'RANGE', 'REGEX_LENGTH', 'VALID_DATE')
          - validation_logic : NVARCHAR(255) NOT NULL
          - severity         : VARCHAR(20) NOT NULL ('CRITICAL', 'WARNING')
          - is_active        : BIT NOT NULL DEFAULT 1
   [ ] 4. Melakukan seeding 5 aturan data quality standar mengacu pada spesifikasi arsitektur:
          - DQ-001: pos_transactions | transaction_id | NOT_NULL | transaction_id IS NOT NULL | CRITICAL
          - DQ-002: pos_items | quantity | RANGE | quantity > 0 AND quantity <= 1000 | CRITICAL
          - DQ-003: pos_items | unit_price | RANGE | unit_price > 0 | CRITICAL
          - DQ-004: crm_customers | nik | REGEX_LENGTH | LEN(TRIM(nik)) = 16 AND nik NOT LIKE '%[^0-9]%' | CRITICAL
          - DQ-005: crm_customers | birth_date | VALID_DATE | birth_date <= CAST(SYSDATETIME() AS DATE) AND birth_date >= '1920-01-01' | WARNING
          (Gunakan pendekatan defensif agar seeding tidak menduplikasi data saat script di-run ulang).
   [ ] 5. Di akhir script, sertakan query SELECT untuk memverifikasi tabel `etl.pipeline_run`
          dan isi data katalog `etl.dq_rules_catalog`.
========================================================================================
