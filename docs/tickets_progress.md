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
STATUS: [COMPLETED]
PRIORITY: Blocker / Critical
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/03_silver/03_sp_transform_silver_transactions_and_customers.sql
COMPLETED AT: 2026-11-25 14:25:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Ini adalah inti dari Data Quality & Governance di Silver Layer.
   Memproses 3 entitas yang memiliki anomali sengaja diinjeksi dengan pola Dual-Stream Processing:
   - Valid records -> skema `silver`
   - Invalid records -> skema `silver_quarantine` lengkap dengan `reject_reason` dan `error_code`

2. TARGET ARTIFACT:
   sql/03_silver/03_sp_transform_silver_transactions_and_customers.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di 'NusantaraRetailDW'.
   [x] 2. Membuat Stored Procedure `silver.sp_transform_silver_transactions_and_customers`.
   [x] 3. Pemrosesan Pelanggan (1.500 baris): 1.417 clean masuk Silver, 83 cacat masuk Karantina (18 tanggal lahir, 65 NIK).
   [x] 4. Pemrosesan Transaksi (8.160 baris): 160 duplikat disaring via ROW_NUMBER(), 92 tanggal rusak masuk Karantina, 7.908 bersih masuk Silver.
   [x] 5. Pemrosesan Item Transaksi (19.473 baris): 18.842 bersih masuk Silver, 631 cacat masuk Karantina (304 orphan SKU, 243 qty <= 0, 84 price <= 0).
   [x] 6. Pelaporan rows_written dan rows_quarantined ke `etl.sp_log_pipeline_run` terverifikasi SUCCESS.

========================================================================================
TICKET: [DE-401] Designing Gold Layer Kimball Star Schema DDL & Indexing
STATUS: [IN PROGRESS]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/04_gold/01_create_gold_tables.sql
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Kita memasuki Sprint 4: Gold Layer (Business Mart / Analytical Layer).
   Di layer ini, data bersih dari Silver disusun ulang ke dalam pemodelan dimensional
   Ralph Kimball (Star Schema) yang terdiri dari 4 tabel Dimensi dan 1 tabel Fakta:
   - `gold.dim_date`     : Kalender analitik lengkap beserta penanda akhir pekan & hari libur nasional.
   - `gold.dim_store`    : Master gerai beserta pengelompokan region.
   - `gold.dim_product`  : Katalog produk beserta hitungan persentase margin laba.
   - `gold.dim_customer` : Dimensi pelanggan dengan pola SCD Type 2 (Surrogate Key + valid_from/valid_to/is_current)
                           serta mendukung Unknown Member (-1) untuk pembeli non-member.
   - `gold.fact_pos_sales` : Tabel fakta penjualan pada granularity baris item struk kasir,
                             dilengkapi Foreign Keys dan Non-Clustered Indexes untuk performa query analitik.

2. TARGET ARTIFACT:
   Buat file baru di path:
   nusantara-retail-data-pipeline/sql/04_gold/01_create_gold_tables.sql

3. ACCEPTANCE CRITERIA:
   [ ] 1. Context aktif di database 'NusantaraRetailDW'.
   [ ] 2. Membuat 4 tabel Dimensi di skema `gold` secara defensif (IF OBJECT_ID IS NULL):
          A. `gold.dim_date`:
             - date_key (INT PK, format YYYYMMDD), full_date (DATE NOT NULL), year (INT),
               quarter (TINYINT), month (TINYINT), month_name (VARCHAR(20)), day_of_month (TINYINT),
               day_of_week (TINYINT), day_name (VARCHAR(20)), is_weekend (BIT), is_holiday (BIT DEFAULT 0)
          B. `gold.dim_store`:
             - store_sk (INT IDENTITY(1,1) PK), store_id (VARCHAR(20) NOT NULL),
               store_name (NVARCHAR(100)), store_format (VARCHAR(20)), city (NVARCHAR(50)),
               province (NVARCHAR(50)), region_group (VARCHAR(30)), opened_date (DATE)
          C. `gold.dim_product`:
             - product_sk (INT IDENTITY(1,1) PK), product_sku (VARCHAR(30) NOT NULL),
               product_name (NVARCHAR(100)), category_name (NVARCHAR(50)), subcategory_name (NVARCHAR(50)),
               unit_cost (DECIMAL(18,2)), unit_price (DECIMAL(18,2)), margin_pct (DECIMAL(5,2)),
               is_active (BIT DEFAULT 1)
          D. `gold.dim_customer` (SCD Type 2):
             - customer_sk (INT IDENTITY(1,1) PK), customer_id (VARCHAR(30) NOT NULL),
               nik (CHAR(16)), full_name (NVARCHAR(100)), gender (CHAR(1)), birth_date (DATE NULL),
               phone_number (VARCHAR(20)), email (NVARCHAR(100)), city (NVARCHAR(50)),
               province (NVARCHAR(50)), loyalty_tier (VARCHAR(30) DEFAULT 'Bronze Member'),
               valid_from (DATE NOT NULL), valid_to (DATE NOT NULL), is_current (BIT DEFAULT 1)
   [ ] 3. Membuat 1 tabel Fakta `gold.fact_pos_sales`:
          - sales_item_sk (BIGINT IDENTITY(1,1) PK)
          - Foreign Keys: date_key (FK dim_date), customer_sk (FK dim_customer),
            product_sk (FK dim_product), store_sk (FK dim_store)
          - Degenerate Dimensions: transaction_id (VARCHAR(50)), payment_method (NVARCHAR(50))
          - Business Measures: quantity (INT), unit_price (DECIMAL(18,2)),
            discount_amount (DECIMAL(18,2)), gross_sales_amount (DECIMAL(18,2)),
            net_sales_amount (DECIMAL(18,2)), cogs_amount (DECIMAL(18,2)), gross_profit (DECIMAL(18,2))
   [ ] 4. Membuat Non-Clustered Indexes pada kolom Foreign Key di `gold.fact_pos_sales`
          (`IX_fact_pos_sales_date_key`, `IX_fact_pos_sales_customer_sk`, `IX_fact_pos_sales_product_sk`, `IX_fact_pos_sales_store_sk`)
          dan pada kolom business key + `is_current` di `gold.dim_customer` (`IX_dim_customer_lookup`).
   [ ] 5. Di akhir script, query `sys.tables` dan `sys.indexes` untuk memverifikasi kelima tabel
          Gold beserta index-nya sudah terbentuk dengan benar.
========================================================================================
