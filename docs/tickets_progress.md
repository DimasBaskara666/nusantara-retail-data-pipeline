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

========================================================================================
TICKET: [DE-301] Designing Silver Conformed & Quarantine Tables DDL
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/03_silver/01_create_silver_tables.sql
COMPLETED AT: 2026-11-24 02:31:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Silver Layer adalah lapisan data conformed (bersih, bertipe data tepat, dan terdeduplikasi).
   Di arsitektur kita, data yang lolos validasi akan disimpan di skema `silver`.
   Data yang cacat/gagal aturan kualitas data TIDAK DIBUANG, melainkan dialirkan ke skema
   `silver_quarantine` lengkap dengan metadata alasan penolakan dan kode error.

2. TARGET ARTIFACT:
   sql/03_silver/01_create_silver_tables.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di 'NusantaraRetailDW'.
   [x] 2. Membuat 7 tabel conformed di skema `silver` secara defensif dengan Primary Keys.
   [x] 3. Membuat 3 tabel karantina di skema `silver_quarantine` lengkap dengan 5 kolom audit error.
   [x] 4. Query verifikasi sys.tables menampilkan 7 tabel silver dan 3 tabel silver_quarantine.

========================================================================================
TICKET: [DE-302] Transforming Silver Master Data (Stores, Products, Tiers, Addresses)
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/03_silver/02_sp_transform_silver_master.sql
COMPLETED AT: 2026-11-24 18:00:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Sebelum memproses transaksi dan data pelanggan yang memiliki anomali rumit,
   kita membangun Stored Procedure untuk membersihkan dan menstandarisasi 4 tabel master data:
   - Gerai Toko (`pos_stores`)
   - Katalog Produk (`crm_products`)
   - Level Loyalitas (`crm_loyalty_tiers`)
   - Riwayat Alamat Pelanggan (`crm_customer_addresses`)

2. TARGET ARTIFACT:
   sql/03_silver/02_sp_transform_silver_master.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di 'NusantaraRetailDW'.
   [x] 2. Membuat Stored Procedure `silver.sp_transform_silver_master`.
   [x] 3. Logika pembersihan 4 tabel master dibungkus TRY...CATCH & audit logging.
   [x] 4. Eksekusi procedure dan verifikasi row count:
          - silver.pos_stores: 20
          - silver.crm_products: 35
          - silver.crm_loyalty_tiers: 4
          - silver.crm_customer_addresses: 1.713 (terdeduplikasi via CTE)
   [x] 5. Verifikasi 4 log SUCCESS tercatat di `etl.pipeline_run`.

========================================================================================
TICKET: [DE-303] Transforming & Quarantining Dirty Data (Customers, Transactions, Items)
STATUS: [IN PROGRESS]
PRIORITY: Blocker / Critical
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/03_silver/03_sp_transform_silver_transactions_and_customers.sql
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Ini adalah inti dari Data Quality & Governance di Silver Layer.
   Kita memproses 3 entitas yang memiliki anomali sengaja diinjeksi:
   - Pelanggan (`crm_customers`): NIK cacat, nomor HP kotor, tanggal lahir masa depan.
   - Transaksi Kasir (`pos_transactions`): 160 transaksi kembar, format tanggal rusak.
   - Baris Transaksi (`pos_transaction_items`): kuantitas minus/nol, harga nol, dan orphan SKU.
   
   Prinsip Dual-Stream Processing:
   - Baris yang VALID dimasukkan ke tabel `silver.<tabel>`.
   - Baris yang CACAT diarahkan ke tabel `silver_quarantine.<tabel>` lengkap dengan
     `reject_reason` dan `error_code`.
   - Metrics rows_written dan rows_quarantined wajib dilaporkan ke `etl.sp_log_pipeline_run`.

2. TARGET ARTIFACT:
   Buat file baru di path:
   nusantara-retail-data-pipeline/sql/03_silver/03_sp_transform_silver_transactions_and_customers.sql

3. ACCEPTANCE CRITERIA:
   [ ] 1. Context aktif di 'NusantaraRetailDW'.
   [ ] 2. Membuat Stored Procedure `CREATE OR ALTER PROCEDURE silver.sp_transform_silver_transactions_and_customers`:
          - Parameter `@batch_id VARCHAR(50) = NULL`
   [ ] 3. Logika Pemrosesan Pelanggan (`crm_customers`):
          A. Karantina (silver_quarantine.crm_customers):
             - NIK yang panjangnya != 16 atau mengandung karakter selain angka -> 'ERR_NIK_INVALID'
             - birth_date yang tidak bisa di-parse atau di masa depan (> CURRENT_DATE) -> 'ERR_BIRTH_DATE_INVALID'
          B. Clean (silver.crm_customers):
             - NIK valid 16 digit, gender 'L'/'P', birth_date valid, registration_date valid.
             - Normalisasi nomor HP (format standar '+62...').
   [ ] 4. Logika Pemrosesan Transaksi (`pos_transactions`):
          A. Karantina (silver_quarantine.pos_transactions):
             - transaction_date yang tidak bisa di-parse (e.g. 'INVALID_DATE_SYNC') -> 'ERR_INVALID_DATE_FORMAT'
          B. Clean (silver.pos_transactions):
             - Tanggal berhasil di-parse ke DATETIME2(0).
             - Deduplikasi via CTE: ROW_NUMBER() OVER (PARTITION BY transaction_id ORDER BY _ingested_at DESC) = 1.
   [ ] 5. Logika Pemrosesan Item Transaksi (`pos_transaction_items`):
          A. Karantina (silver_quarantine.pos_transaction_items):
             - quantity <= 0 -> 'ERR_QTY_NON_POSITIVE'
             - unit_price <= 0 -> 'ERR_PRICE_ZERO_OR_NEGATIVE'
             - product_sku tidak terdaftar di `silver.crm_products` -> 'ERR_ORPHAN_SKU'
          B. Clean (silver.pos_transaction_items):
             - quantity > 0, unit_price > 0, product_sku terdaftar di master produk.
   [ ] 6. Di setiap proses, laporkan jumlah rows_written dan rows_quarantined ke `etl.sp_log_pipeline_run`.
   [ ] 7. Eksekusi procedure dan verifikasi bahwa data terdistribusi dengan benar antara
          tabel clean (Silver) dan tabel karantina (Silver Quarantine).
========================================================================================
