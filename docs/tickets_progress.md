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
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/01_etl_control/01_create_etl_control_tables.sql
COMPLETED AT: 2026-11-23 05:07:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Untuk membedakan pipeline kita dari proyek tutorial biasa, seluruh proses batch ETL
   wajib memiliki sistem audit logging (mencatat runtime, row count, status, error message)
   serta katalog aturan validasi data (Data Quality Rules Catalog).

2. TARGET ARTIFACT:
   sql/01_etl_control/01_create_etl_control_tables.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Script memastikan context eksekusi aktif di database 'NusantaraRetailDW'.
   [x] 2. Membuat tabel audit `etl.pipeline_run` jika belum ada.
   [x] 3. Membuat tabel katalog aturan `etl.dq_rules_catalog` jika belum ada.
   [x] 4. Melakukan seeding 5 aturan data quality standar secara defensif via WHERE NOT EXISTS.
   [x] 5. Menyertakan query SELECT verifikasi data dan tabel di akhir script.

========================================================================================
TICKET: [DE-103] Building Centralized Audit Logging Stored Procedure
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/01_etl_control/02_sp_log_pipeline_run.sql
COMPLETED AT: 2026-11-23 18:50:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Agar setiap Stored Procedure di layer Bronze, Silver, dan Gold tidak perlu menulis query
   INSERT/UPDATE manual ke tabel audit, kita membuat satu Stored Procedure terpusat
   bernama `etl.sp_log_pipeline_run`.
   Procedure ini akan dipanggil di awal proses untuk mencatat status 'RUNNING' (dan mengembalikan
   run_id baru), lalu dipanggil kembali di akhir proses untuk memperbarui status ('SUCCESS' / 'FAILED'),
   durasi waktu selesai (end_time), metrik jumlah baris, serta pesan error jika ada.

2. TARGET ARTIFACT:
   sql/01_etl_control/02_sp_log_pipeline_run.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Script memastikan context eksekusi aktif di database 'NusantaraRetailDW'.
   [x] 2. Menggunakan sintaks modern `CREATE OR ALTER PROCEDURE etl.sp_log_pipeline_run`.
   [x] 3. Mendefinisikan parameter fleksibel (@action, @batch_id, @layer_name, @pipeline_step,
          @run_id OUTPUT, @status, @rows_read, @rows_written, @rows_quarantined, @error_message).
   [x] 4. Logika ketika @action = 'START' (INSERT data dan ambil SCOPE_IDENTITY() ke @run_id).
   [x] 5. Logika ketika @action = 'END' (UPDATE status, end_time, row counts berdasarkan run_id).
   [x] 6. Blok testing terverifikasi sukses (mencatat siklus RUNNING hingga SUCCESS).

========================================================================================
TICKET: [DE-201] Designing Bronze Staging Layer DDL
STATUS: [IN PROGRESS]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/02_bronze/01_create_bronze_tables.sql
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Bronze Layer adalah gerbang pendaratan data mentah pertama kali dari sistem sumber
   (POS toko dan CRM keanggotaan).
   Prinsip utama Bronze Layer di industri:
   - "Ingest as-is": struktur kolom meniru persis file CSV sumber tanpa transformasi bisnis.
   - "Fault-tolerant": seluruh kolom data mentah menggunakan tipe teks fleksibel (NVARCHAR)
     agar proses bulk loading tidak pernah gagal/crash akibat salah tipe data di file CSV.
   - "Auditability": setiap tabel Bronze ditambahkan 3 kolom metadata:
     * _ingested_at (DATETIME2) -> Waktu data di-load ke SQL Server
     * _source_file (NVARCHAR(100)) -> Nama file CSV asal
     * _batch_id (VARCHAR(50)) -> ID batch eksekusi

2. TARGET ARTIFACT:
   Buat file baru di path:
   nusantara-retail-data-pipeline/sql/02_bronze/01_create_bronze_tables.sql

3. ACCEPTANCE CRITERIA:
   [ ] 1. Script memastikan context eksekusi aktif di database 'NusantaraRetailDW'.
   [ ] 2. Membuat 7 tabel staging di skema `bronze` secara defensif (DROP IF EXISTS atau IF OBJECT_ID IS NULL):
          A. POS System Tables:
             - `bronze.pos_stores`: store_id, store_name, store_format, city, province, region, opened_date
             - `bronze.pos_transactions`: transaction_id, store_id, customer_id, transaction_date, payment_method
             - `bronze.pos_transaction_items`: item_id, transaction_id, product_sku, quantity, unit_price, discount_pct
          B. CRM System Tables:
             - `bronze.crm_products`: product_sku, product_name, category_name, subcategory_name, unit_cost, unit_price
             - `bronze.crm_loyalty_tiers`: tier_id, tier_name, min_annual_spend_idr, point_multiplier
             - `bronze.crm_customers`: customer_id, nik, full_name, gender, birth_date, phone_number, email, registration_date
             - `bronze.crm_customer_addresses`: address_id, customer_id, address_street, city, province, postal_code, effective_date
   [ ] 3. Seluruh kolom data di atas menggunakan tipe `NVARCHAR(255)` atau `NVARCHAR(100)` (kecuali teks panjang seperti alamat: `NVARCHAR(500)`).
   [ ] 4. Setiap tabel WAJIB memiliki 3 kolom audit metadata di akhir tabel:
          - `_ingested_at DATETIME2(3) NOT NULL DEFAULT SYSDATETIME()`
          - `_source_file NVARCHAR(100) NULL`
          - `_batch_id VARCHAR(50) NULL`
   [ ] 5. Di akhir script, sertakan query SELECT dari `sys.tables` untuk memverifikasi
          bahwa ketujuh tabel di skema `bronze` telah berhasil terdaftar.
========================================================================================
