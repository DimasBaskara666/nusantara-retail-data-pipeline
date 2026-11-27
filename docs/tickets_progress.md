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
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/04_gold/01_create_gold_tables.sql
COMPLETED AT: 2026-11-25 22:45:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Kita memasuki Sprint 4: Gold Layer (Business Mart / Analytical Layer).
   Menyusun ulang data bersih Silver ke dalam pemodelan dimensional Ralph Kimball
   (Star Schema) yang terdiri dari 4 tabel Dimensi dan 1 tabel Fakta dilengkapi Indexing.

2. TARGET ARTIFACT:
   sql/04_gold/01_create_gold_tables.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di database 'NusantaraRetailDW'.
   [x] 2. Membuat 4 tabel Dimensi di skema `gold` (dim_date, dim_store, dim_product, dim_customer SCD2).
   [x] 3. Membuat 1 tabel Fakta `gold.fact_pos_sales` dengan 4 Foreign Keys & 7 measures.
   [x] 4. Membuat 5 Non-Clustered Indexes untuk performa JOIN dan SCD2 lookup.
   [x] 5. Verifikasi `sys.tables` (5 tabel) dan `sys.indexes` (5 Clustered PK + 5 Non-Clustered).

========================================================================================
TICKET: [DE-402] Loading Gold Dimensions (Date Calendar, Store, Product & SCD Type 2 Customer)
STATUS: [COMPLETED]
PRIORITY: Blocker / Critical
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/04_gold/02_sp_load_gold_dimensions.sql
COMPLETED AT: 2026-11-26 22:05:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Setelah struktur Star Schema Gold terbentuk, kita membangun Stored Procedure untuk
   mengisi 4 tabel Dimensi (gold.dim_date, gold.dim_store, gold.dim_product, gold.dim_customer)
   menggunakan Recursive CTE dan logika SCD Type 2.

2. TARGET ARTIFACT:
   sql/04_gold/02_sp_load_gold_dimensions.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di 'NusantaraRetailDW'.
   [x] 2. Membuat Stored Procedure `gold.sp_load_gold_dimensions` dengan audit logging.
   [x] 3. `gold.dim_date`: 730 baris kalender 2025-2026 via Recursive CTE + 8 hari libur tetap.
   [x] 4. `gold.dim_store`: 20 gerai termuat secara idempotent.
   [x] 5. `gold.dim_product`: 35 produk beserta kalkulasi margin_pct termuat secara idempotent.
   [x] 6. `gold.dim_customer`: Unknown Member (-1) dan 1.615 baris histori SCD Type 2 via LEAD()
          (total 1.616 baris, melacak perpindahan kota dengan valid_from, valid_to, is_current).
   [x] 7. Eksekusi sukses dan verifikasi histori SCD Type 2 tervalidasi.

========================================================================================
TICKET: [DE-403] Loading Gold Fact Table (Point-in-Time SCD2 Lookup & Financial Measures)
STATUS: [COMPLETED]
PRIORITY: Blocker / Critical
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/04_gold/03_sp_load_gold_fact_sales.sql
COMPLETED AT: 2026-11-26 23:20:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Mengisi tabel fakta `gold.fact_pos_sales` dengan menghubungkan transaksi item bersih di Silver
   ke keempat Surrogate Key Dimensi di Gold (termasuk Unknown Member -1 dan SCD2 point-in-time),
   serta menghitung seluruh metrik finansial (Gross Sales, Discount, Net Sales, COGS, Gross Profit).

2. TARGET ARTIFACT:
   sql/04_gold/03_sp_load_gold_fact_sales.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di 'NusantaraRetailDW'.
   [x] 2. Membuat Stored Procedure `gold.sp_load_gold_fact_sales` dengan audit logging.
   [x] 3. Pemuatan idempotent via TRUNCATE + INSERT.
   [x] 4. Join ke dim_date, dim_store, dim_product, dan two-tier SCD2 lookup ke dim_customer
          (point-in-time -> current -> fallback -1).
   [x] 5. Kalkulasi 7 Business Measures dengan presisi DECIMAL(18,2).
   [x] 6. Eksekusi sukses: 18.618 baris (7.165 Unknown -1 + 11.453 Registered Member),
          Net Revenue Rp 827.004.930,00, Gross Profit Rp 162.447.080,00.

========================================================================================
TICKET: [DE-501] Building Executive Analytical Views & BI Reporting Layer
STATUS: [COMPLETED]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET SCRIPT: sql/05_analytics/01_create_analytical_views.sql
COMPLETED AT: 2026-11-27 17:25:00
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Menyajikan 4 Analytical Views siap pakai di skema `gold` untuk dashboard eksekutif
   menggunakan Window Functions (LAG, SUM() OVER, RANK, dan Window Frame).

2. TARGET ARTIFACT:
   sql/05_analytics/01_create_analytical_views.sql

3. ACCEPTANCE CRITERIA:
   [x] 1. Context aktif di 'NusantaraRetailDW'.
   [x] 2. Membuat 4 Views di skema `gold`:
          - gold.v_monthly_revenue_growth (LAG MoM growth)
          - gold.v_pareto_product_analysis (Cumulative % + Pareto Top 80% Core vs Bottom 20% Tail)
          - gold.v_regional_store_performance (RANK per region_group + profit margin %)
          - gold.v_holiday_vs_weekday_sales (Average daily revenue per day_type)
   [x] 3. Verifikasi seluruh View menghasilkan insight bisnis aktual PT Nusantara Retail Sentosa.

========================================================================================
TICKET: [DE-601] Python CLI Orchestrator, Reconciliation Tests & Final GitHub Showcase
STATUS: [IN PROGRESS]
PRIORITY: High
ASSIGNED TO: Dimas Bratakusumah
TARGET ARTIFACTS: pipeline/, tests/, README.md
========================================================================================

1. BUSINESS & TECHNICAL CONTEXT:
   Seluruh pipeline SQL Server (Control Plane, Bronze, Silver, Quarantine, Gold, Analytics)
   telah selesai dan terverifikasi. Untuk melengkapi standar production-grade dan siap
   dipublikasikan ke GitHub sebagai amunisi portofolio MagangHub Batch 3B:
   - Dibutuhkan Python CLI Orchestrator (`python -m pipeline run`) untuk mengeksekusi
     seluruh stored procedure secara berurutan dengan logging terstruktur.
   - Dibutuhkan automated reconciliation tests (`tests/test_reconciliation.py`) untuk
     memverifikasi keseimbangan jumlah baris (Bronze = Silver + Quarantine) dan 0 orphan FKs di Gold.
   - Memperbarui `README.md` dengan metrik hasil eksekusi aktual dan ringkasan insight bisnis.

2. TARGET ARTIFACT:
   - pipeline/__init__.py, pipeline/config.py, pipeline/runner.py
   - tests/test_reconciliation.py
   - README.md (updated with real benchmark & output metrics)

3. ACCEPTANCE CRITERIA:
   [ ] 1. Python CLI Orchestrator dapat menjalankan pipeline layer-by-layer atau all-in-one.
   [ ] 2. Script test rekonsiliasi memvalidasi 100% integritas data Bronze -> Silver -> Gold.
   [ ] 3. README.md menampilkan metrik riil pipeline, panduan Quick Start, dan contoh hasil analitik.
   [ ] 4. Repository siap di-push ke GitHub dan ditautkan ke CV serta profil pelamaran MagangHub.
========================================================================================
