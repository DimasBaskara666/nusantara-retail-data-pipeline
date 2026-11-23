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
   [x] 4. Membuat 5 skema: 'etl', 'bronze', 'silver', 'silver_quarantine', 'gold'.
   [x] 5. Script bersifat idempotent.
   [x] 6. Query verifikasi sys.schemas menampilkan 5 skema.

========================================================================================
TICKET: [DE-102] Provisioning Control Plane Tables (Audit Log & DQ Rules Catalog)
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/01_etl_control/01_create_etl_control_tables.sql
COMPLETED AT: 2026-11-23 05:07:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Untuk membedakan pipeline kita dari proyek tutorial biasa, seluruh proses batch ETL
   wajib memiliki sistem audit logging serta katalog aturan validasi data.

2. TARGET ARTIFACT:
   sql/01_etl_control/01_create_etl_control_tables.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Script memastikan context eksekusi aktif di database 'NusantaraRetailDW'.
   [x] 2. Membuat tabel audit `etl.pipeline_run`.
   [x] 3. Membuat tabel katalog aturan `etl.dq_rules_catalog`.
   [x] 4. Seeding 5 aturan data quality standar via WHERE NOT EXISTS.
   [x] 5. Query verifikasi tabel dan katalog.

========================================================================================
TICKET: [DE-103] Building Centralized Audit Logging Stored Procedure
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/01_etl_control/02_sp_log_pipeline_run.sql
COMPLETED AT: 2026-11-23 18:50:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Membangun Stored Procedure terpusat `etl.sp_log_pipeline_run` untuk mencatat awal (START)
   dan akhir (END) eksekusi setiap step ETL ke dalam tabel audit.

2. TARGET ARTIFACT:
   sql/01_etl_control/02_sp_log_pipeline_run.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di 'NusantaraRetailDW'.
   [x] 2. Menggunakan `CREATE OR ALTER PROCEDURE etl.sp_log_pipeline_run`.
   [x] 3. Parameter fleksibel (@action, @batch_id, @layer_name, @pipeline_step, @run_id OUTPUT, etc.).
   [x] 4. Logika @action = 'START' (INSERT & tangkap SCOPE_IDENTITY() ke @run_id).
   [x] 5. Logika @action = 'END' (UPDATE status, end_time, rows metrics berdasarkan @run_id).
   [x] 6. Blok testing terverifikasi sukses.

========================================================================================
TICKET: [DE-201] Designing Bronze Staging Layer DDL
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/02_bronze/01_create_bronze_tables.sql
COMPLETED AT: 2026-11-23 20:35:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Membuat 7 tabel penampung data mentah di skema `bronze` dengan tipe data fleksibel
   (NVARCHAR) dan 3 kolom audit metadata (_ingested_at, _source_file, _batch_id).

2. TARGET ARTIFACT:
   sql/02_bronze/01_create_bronze_tables.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di 'NusantaraRetailDW'.
   [x] 2. Membuat 7 tabel staging: pos_stores, pos_transactions, pos_transaction_items,
          crm_products, crm_loyalty_tiers, crm_customers, crm_customer_addresses.
   [x] 3. Tipe kolom NVARCHAR fleksibel untuk toleransi format data mentah.
   [x] 4. Setiap tabel memiliki kolom _ingested_at, _source_file, _batch_id.
   [x] 5. Query verifikasi sys.tables menampilkan 7 tabel di skema bronze.

========================================================================================
TICKET: [DE-202] Building Automated Bronze Bulk Ingestion Stored Procedure
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/02_bronze/02_sp_load_bronze_batch.sql
COMPLETED AT: 2026-11-23 23:45:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Di level enterprise, proses bulk loading 7 file CSV ke tabel Bronze tidak dijalankan
   manual satu per satu, melainkan diotomasi oleh sebuah Stored Procedure terpadu.
   
   Tantangan Teknis:
   File CSV sumber hanya berisi kolom bisnis (tanpa kolom audit `_ingested_at`, `_source_file`, `_batch_id`).
   Jika langsung di-BULK INSERT ke tabel Bronze, SQL Server akan error karena jumlah kolom
   di file CSV tidak sama dengan jumlah kolom di tabel.
   
   Solusi Data Engineering (Materi #9 - Updatable Views):
   Kita membuat 7 Ingestion Views di skema `bronze` yang hanya memilih kolom-kolom bisnis.
   BULK INSERT diarahkan ke View tersebut, sehingga kolom audit terisi otomatis (default constraint),
   lalu kita update `_source_file` dan `_batch_id`.
   Setiap tabel yang di-load wajib dicatat siklus START dan END-nya menggunakan `etl.sp_log_pipeline_run`!

2. TARGET ARTIFACT:
   sql/02_bronze/02_sp_load_bronze_batch.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di 'NusantaraRetailDW'.
   [x] 2. Membuat 7 Ingestion Views (CREATE OR ALTER VIEW) di skema `bronze`.
   [x] 3. Membuat Stored Procedure `CREATE OR ALTER PROCEDURE bronze.sp_load_bronze_batch`.
   [x] 4. TRUNCATE dan BULK INSERT 7 file CSV dibungkus TRY...CATCH dan audit logging.
   [x] 5. Eksekusi procedure dan verifikasi row count:
          - pos_stores: 20 baris
          - pos_transactions: 8.160 baris
          - pos_transaction_items: 19.473 baris
          - crm_products: 35 baris
          - crm_loyalty_tiers: 4 baris
          - crm_customers: 1.500 baris
          - crm_customer_addresses: 1.713 baris
   [x] 6. Verifikasi 7 riwayat SUCCESS di `etl.pipeline_run`.
========================================================================================
