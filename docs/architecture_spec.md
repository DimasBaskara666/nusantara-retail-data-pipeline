# Master Technical Specification: Nusantara Retail Data Pipeline & Warehouse
## End-to-End Enterprise Medallion Data Warehouse Architecture

* **Project Name:** Nusantara Retail Data Pipeline (`nusantara-retail-data-pipeline`)
* **Domain:** Indonesian Fast-Moving Consumer Goods (FMCG) & Modern Trade Retail
* **Target Audience:** Technical Recruiters, Data Engineering Leads, and Solution Architects
* **Author:** Dimas Bratakusumah, S.Kom
* **Last Updated:** November 2026

---

## 1. Business Context & Problem Statement

### 1.1 Company Background
**PT Nusantara Retail Sentosa** adalah perusahaan ritel modern fiktif berskala nasional di Indonesia yang mengoperasikan lebih dari 150 gerai (format Hypermarket, Supermarket, dan Express/Minimarket) yang tersebar di pulau Jawa, Sumatera, Kalimantan, dan Sulawesi.

### 1.2 Business Pain Points
1. **Disconnected Source Systems:** Perusahaan mengoperasikan dua sistem terpisah yang tidak saling terintegrasi:
   * **Point of Sales (POS):** Sistem kasir toko offline yang mencatat puluhan ribu transaksi harian secara desentralisasi.
   * **Customer Relationship Management (CRM):** Sistem sentral keanggotaan (loyalty membership) berbasis aplikasi seluler.
2. **Severe Data Quality Issues:** Sinkronisasi batch dari gerai sering kali menghasilkan data kotor:
   * Data transaksi kembar akibat *network timeout* dan sinkronisasi ulang (*retry* kasir).
   * Format tanggal tidak seragam (`YYYY-MM-DD` bercampur dengan `DD/MM/YYYY` dan teks kosong).
   * Data anomali: kuantitas minus (*negative quantity*), harga nol, dan NIK/nomor telepon tidak valid.
   * *Orphan items*: transaksi penjualan yang merujuk pada kode SKU produk yang belum terdaftar di sistem master.
3. **No Historical Customer Tracking:** Ketika pelanggan loyal berpindah domisili (misal dari Bandung ke Surabaya), tim pemasaran (*marketing*) kehilangan konteks historis belanja regional karena sistem lawas langsung menimpa data lama (*in-place overwrite*).
4. **Lack of Single Source of Truth:** Manajemen eksekutif tidak memiliki data warehouse terpadu untuk menganalisis pertumbuhan penjualan bulanan (*MoM growth*), analisis keranjang belanja (*market basket analysis*), dan dampak hari libur nasional terhadap lonjakan omset per wilayah.

---

## 2. High-Level Architecture (Extended Medallion Design)

Proyek ini mengadopsi arsitektur **Medallion Extended** yang memadukan pola *Lakehouse/Warehouse Modern* dengan *Ralph Kimball Dimensional Modeling*:

```text
+---------------------------------------------------------------------------------------+
|                                1. SOURCE SYSTEMS (CSV BATCH)                          |
|  - POS Kasir: pos_transactions.csv, pos_transaction_items.csv, pos_stores.csv         |
|  - CRM Member: crm_customers.csv, crm_customer_addresses.csv, crm_loyalty_tiers.csv  |
+-------------------------------------------+-------------------------------------------+
                                            |
                                            | (Python Ingestion / T-SQL BULK INSERT)
                                            v
+---------------------------------------------------------------------------------------+
|                                2. BRONZE LAYER (RAW STAGING)                          |
|  - Schema: bronze                                                                     |
|  - Tipe Data: All NVARCHAR/VARCHAR (mencegah load failure)                            |
|  - Audit Kolom: _ingested_at, _source_file, _batch_id                                 |
+-------------------------------------------+-------------------------------------------+
                                            |
                                            | (T-SQL SP: Data Quality Gate & Cleansing)
                                            +---------------------+
                                            |                     |
                                            v (Valid Data)        v (Failed Validation)
+-----------------------------------------------+   +-----------------------------------+
|          3. SILVER LAYER (CONFORMED)          |   |  3.1 SILVER QUARANTINE (REJECTED) |
|  - Schema: silver                             |   |  - Schema: silver_quarantine      |
|  - Deduplikasi via ROW_NUMBER()               |   |  - Menyimpan record cacat         |
|  - Standardisasi NIK (16 digit), HP (+62)     |   |  - Kolom tambahan:                |
|  - Parsing tanggal & type casting             |   |    reject_reason, error_code,     |
|  - Imputasi nilai NULL                        |   |    quarantined_at, batch_id       |
+-----------------------------------------------+   +-----------------------------------+
                        |
                        | (T-SQL SP: Dimensional Modeling & SCD Type 2 MERGE)
                        v
+---------------------------------------------------------------------------------------+
|                           4. GOLD LAYER (KIMBALL STAR SCHEMA)                         |
|  - Schema: gold                                                                       |
|  - Dimensions: dim_customer (SCD Type 2), dim_product, dim_store, dim_date            |
|  - Fact: fact_pos_sales (Granularity: 1 baris per item transaksi belanja)             |
|  - Optimization: Clustered Columnstore / Clustered B-Tree & Non-Clustered Indexes     |
+-------------------------------------------+-------------------------------------------+
                                            |
                                            | (Serving Layer: Views & Analytics)
                                            v
+---------------------------------------------------------------------------------------+
|                             5. ANALYTICS & EXECUTIVE REPORTING                        |
|  - Views: v_executive_sales_summary, v_customer_retention, v_regional_performance     |
|  - Advanced SQL: Window Functions (LAG, LEAD, NTILE, Moving Averages)                 |
+---------------------------------------------------------------------------------------+

=========================================================================================
 CONTROL PLANE (Metadata & Orchestration):
 Schema: etl | Tables: etl.pipeline_run, etl.dq_rules_catalog, etl.pipeline_config
 CLI Orchestrator: python -m pipeline run --date YYYY-MM-DD
=========================================================================================
```

---

## 3. Data Contract & Source System Specifications

Data bersumber dari 6 file CSV yang disimulasikan oleh Python Data Generator (`id_ID` Faker) dengan parameter bisnis Indonesia:

### 3.1 Point of Sales (POS) System (Operational Store Data)
1. **`pos_transactions.csv`**:
   * `transaction_id`: Nomor struk belanja kasir (Format: `TRX-YYYYMMDD-STOREID-XXXXX`).
   * `store_id`: Kode toko (misal: `STR-JKT-001`, `STR-BDG-002`).
   * `customer_id`: Nomor kartu member (opsional / bisa NULL untuk pembeli non-member).
   * `transaction_date`: Tanggal dan jam transaksi (format kotor campuran).
   * `payment_method`: Tunai, QRIS, Kartu Debit, Kartu Kredit.
   * `total_raw_amount`: Total belanja sebelum diskon kasir.
2. **`pos_transaction_items.csv`**:
   * `item_id`: Surrogate ID baris struk kasir.
   * `transaction_id`: Foreign key ke `pos_transactions`.
   * `product_sku`: Kode barang FMCG (misal: `SKU-FMCG-0123`).
   * `quantity`: Jumlah barang yang dibeli (bisa anomali `<= 0`).
   * `unit_price`: Harga jual per unit saat transaksi.
   * `discount_pct`: Persentase promo diskon kasir (`0.00` s.d. `50.00`).
3. **`pos_stores.csv`**:
   * `store_id`: Kode unik toko.
   * `store_name`: Nama gerai (misal: `Nusantara Mart Dago Bandung`).
   * `store_format`: Hypermarket, Supermarket, Express.
   * `city`: Kota lokasi gerai.
   * `province`: Provinsi lokasi gerai.
   * `region`: Regional bisnis (Jawa Barat, Jabodetabek, Jawa Timur, Luar Jawa).
   * `opened_date`: Tanggal peresmian toko.

### 3.2 CRM & Membership System (Customer Master Data)
1. **`crm_customers.csv`**:
   * `customer_id`: Kode unik member (Format: `CUST-ID-XXXXX`).
   * `nik`: Nomor Induk Kependudukan 16 digit (bisa kotor / kurang digit).
   * `full_name`: Nama lengkap member.
   * `gender`: Laki-laki (`L`) / Perempuan (`P`).
   * `birth_date`: Tanggal lahir (bisa anomali di masa depan atau usia > 120 tahun).
   * `phone_number`: Nomor telepon seluler Indonesia (format campuran `08...`, `+628...`, `628...`).
   * `email`: Alamat surel member.
   * `registration_date`: Tanggal pertama kali mendaftar program loyalitas.
2. **`crm_customer_addresses.csv`**:
   * `address_id`: Kode unik riwayat alamat.
   * `customer_id`: Foreign key ke `crm_customers`.
   * `address_street`: Alamat jalan dan nomor rumah.
   * `city`: Kota tempat tinggal saat ini.
   * `province`: Provinsi domisili.
   * `postal_code`: Kode pos 5 digit.
   * `effective_date`: Tanggal mulai berlaku domisili tersebut (kunci untuk SCD Type 2).
3. **`crm_loyalty_tiers.csv`**:
   * `tier_id`: ID level loyalitas (Bronze, Silver, Gold, Platinum).
   * `min_annual_spend`: Syarat minimal belanja tahunan (IDR).
   * `multiplier_points`: Rasio pengali perolehan poin per kelipatan Rp 10.000.

---

## 4. Injected Dirty Data Catalog (Simulasi Anomali Nyata)

Agar pipeline ini membuktikan kapabilitas *production-grade data cleaning*, Python generator sengaja menginjeksi 6 anomali terukur:

| ID | Kategori Anomali | Contoh Kasus Nyata | Logika Penanganan Pipeline |
|---|---|---|---|
| **ANO-01** | Transaksi Kembar (*Duplicate Sync*) | Kasir offline mencoba mengirim struk yang sama 2 kali saat koneksi internet pulih. | Deduplikasi di Silver menggunakan `ROW_NUMBER() OVER (PARTITION BY transaction_id ORDER BY ingested_at DESC) = 1`. |
| **ANO-02** | Format Tanggal Inkonsisten | Tanggal tercatat `2026-11-20`, `20/11/2026`, atau format teks salah. | Konversi bertingkat menggunakan fungsi `TRY_CONVERT(DATE, col, 120)` dan `TRY_CONVERT(DATE, col, 103)`. |
| **ANO-03** | Format NIK & HP Kotor | NIK hanya 14 digit, mengandung karakter spasi/tanda hubung, atau nomor HP tidak berpola Indonesia. | Standardisasi string: `REPLACE`, `TRIM`. Jika NIK tetap bukan 16 digit angka, buang ke `silver_quarantine`. |
| **ANO-04** | Nilai Kuantitas & Harga Minus | Kasir salah input atau data corrupt menghasilkan `quantity = -5` atau `unit_price = -10000`. | Ditolak oleh Data Quality Rule dan dialirkan ke `silver_quarantine_pos_items` dengan alasan `INVALID_NUMERIC_RANGE`. |
| **ANO-05** | Master Data Hilang (*Orphan SKU*) | Item transaksi kasir mencatat `SKU-GHOST-999` yang tidak ada di master produk. | Dialirkan ke `silver_quarantine` dengan alasan `UNRESOLVED_FOREIGN_KEY_PRODUCT`. |
| **ANO-06** | Mutasi Domisili Pelanggan (*Customer Relocation*) | Pelanggan pindah domisili dari Jakarta ke Bandung pada tanggal tertentu. | Dikelola di Gold menggunakan **SCD Type 2**: record lama ditandai `is_current = 0` dan `valid_to = effective_date`, record baru ditandai `is_current = 1`. |

---

## 5. Metadata & Data Quality Engine Design

### 5.1 Skema `etl.pipeline_run` (Execution Audit Log)
Setiap eksekusi batch wajib mencatat riwayat ke tabel audit:

```sql
CREATE TABLE etl.pipeline_run (
    run_id BIGINT IDENTITY(1,1) PRIMARY KEY,
    batch_id VARCHAR(50) NOT NULL,
    layer_name VARCHAR(20) NOT NULL,       -- 'BRONZE', 'SILVER', 'GOLD'
    pipeline_step VARCHAR(100) NOT NULL,   -- e.g., 'load_bronze_pos_transactions'
    start_time DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
    end_time DATETIME2(3) NULL,
    status VARCHAR(20) NOT NULL,           -- 'RUNNING', 'SUCCESS', 'FAILED'
    rows_read INT NULL DEFAULT 0,
    rows_written INT NULL DEFAULT 0,
    rows_quarantined INT NULL DEFAULT 0,
    error_message NVARCHAR(MAX) NULL
);
```

### 5.2 Skema `etl.dq_rules_catalog` (Data Quality Rules)
Aturan validasi didefinisikan secara deklaratif di tabel kontrol:

| rule_id | entity_name | column_name | rule_type | validation_logic | severity |
|---|---|---|---|---|---|
| DQ-001 | pos_transactions | transaction_id | NOT_NULL | `transaction_id IS NOT NULL` | CRITICAL (Quarantine) |
| DQ-002 | pos_items | quantity | RANGE | `quantity > 0 AND quantity <= 1000` | CRITICAL (Quarantine) |
| DQ-003 | pos_items | unit_price | RANGE | `unit_price > 0` | CRITICAL (Quarantine) |
| DQ-004 | crm_customers | nik | REGEX/LENGTH | `LEN(TRIM(nik)) = 16 AND nik NOT LIKE '%[^0-9]%'` | CRITICAL (Quarantine) |
| DQ-005 | crm_customers | birth_date | VALID_DATE | `birth_date <= CAST(SYSDATETIME() AS DATE) AND birth_date >= '1920-01-01'` | WARNING (Impute Default) |

### 5.3 Skema `silver_quarantine` (Dead-Letter / Quarantine Tables)
Tabel karantina memiliki struktur yang sama dengan tabel Silver, ditambah kolom metadata penolakan:

* `quarantine_id`: Primary Key (`BIGINT IDENTITY(1,1)`).
* `reject_reason`: Deskripsi alasan penolakan (misal: `Invalid NIK format: Length must be exactly 16 digits`).
* `error_code`: Kode error terstandarisasi (`ERR_NIK_LEN`, `ERR_QTY_NEGATIVE`, `ERR_ORPHAN_SKU`).
* `quarantined_at`: Waktu data ditolak (`DATETIME2`).
* `batch_id`: ID batch pemrosesan untuk pelacakan lineage.

---

## 6. Kimball Star Schema Specification (Gold Layer)

Layer Gold dimodelkan khusus untuk performa tinggi dan kemudahan query SQL analitik bagi tim bisnis:

```text
               +-----------------------+
               |       dim_date        |
               +-----------------------+
               | PK  date_key (INT)    |
               |     full_date (DATE)  |
               |     year, quarter     |
               |     month_name, day   |
               |     is_weekend (BIT)  |
               |     is_holiday (BIT)  |
               +-----------+-----------+
                           |
                           | 1
                           |
                           | *
+--------------------+     +---------------------------+     +-----------------------+
|    dim_customer    |     |      fact_pos_sales       |     |      dim_product      |
+--------------------+     +---------------------------+     +-----------------------+
| PK  customer_sk    |1   *| PK  sales_item_sk (BIGINT)|*   1| PK  product_sk (INT)  |
|     customer_id    +-----+     date_key (FK)         +-----+     product_sku       |
|     full_name      |     |     customer_sk (FK)      |     |     product_name      |
|     nik, phone     |     |     product_sk (FK)       |     |     category_name     |
|     city, province |     |     store_sk (FK)         |     |     subcategory_name  |
|     loyalty_tier   |     |     transaction_id        |     |     unit_cost         |
|     valid_from     |     |     quantity              |     |     unit_price        |
|     valid_to       |     |     unit_price            |     |     margin_pct        |
|     is_current     |     |     discount_amount       |     |     is_active (BIT)   |
+--------------------+     |     gross_sales_amount    |     +-----------------------+
                           |     net_sales_amount      |
                           |     cogs_amount           |
                           |     gross_profit          |
                           +-------------+-------------+
                                         | *
                                         |
                                         | 1
                           +-------------+-------------+
                           |         dim_store         |
                           +---------------------------+
                           | PK  store_sk (INT)        |
                           |     store_id              |
                           |     store_name            |
                           |     store_format          |
                           |     city, province        |
                           |     region_group          |
                           +---------------------------+
```

### 6.1 Detil SCD Type 2 pada `dim_customer`
Untuk setiap pelanggan:
* `customer_sk`: Surrogate Key integer unik.
* `customer_id`: Business Key asli dari sistem CRM.
* Record default untuk pembeli anonim / non-member dibuat secara eksplisit dengan **Surrogate Key `-1`** (`Unknown Member`), sehingga relasi Foreign Key di `fact_pos_sales` tetap terjaga utuh (*referential integrity* 100%).
* Jika pelanggan berpindah kota/provinsi, proses ETL menutup record lama (`UPDATE valid_to = CURRENT_DATE, is_current = 0`) dan menyisipkan record baru (`INSERT valid_from = CURRENT_DATE, valid_to = '9999-12-31', is_current = 1`).

### 6.2 Granularity & Metric pada `fact_pos_sales`
* **Grain:** Tepat 1 baris per item barang yang dibeli pada struk kasir (*Line-item grain*).
* **Ukuran Bisnis (Measures):**
  * `quantity`: Jumlah unit barang.
  * `gross_sales_amount`: `quantity * unit_price`.
  * `discount_amount`: `(quantity * unit_price) * (discount_pct / 100.0)`.
  * `net_sales_amount`: `gross_sales_amount - discount_amount`.
  * `cogs_amount` (Cost of Goods Sold): `quantity * dim_product.unit_cost`.
  * `gross_profit`: `net_sales_amount - cogs_amount`.

---

## 7. Serving Layer: Analytical Views & Advanced SQL

Gold Layer dilengkapi dengan view analitik siap pakai untuk menjawab kebutuhan C-Level:

1. **`gold.v_monthly_revenue_growth`**:
   * Menghitung omset bulanan nasional, omset bulan sebelumnya via `LAG()`, selisih nominal, dan persentase pertumbuhan *Month-over-Month* (MoM).
2. **`gold.v_pareto_product_analysis`**:
   * Menggunakan Window Aggregate `SUM(...) OVER (...)` dan `CUME_DIST()` untuk mengklasifikasikan produk ke dalam kategori Pareto (20% produk penyumbang 80% laba kotor).
3. **`gold.v_customer_regional_migration`**:
   * Memanfaatkan dimensi SCD Type 2 untuk menganalisis pergerakan domisili pelanggan dan pergeseran transaksi belanja antar provinsi.
4. **`gold.v_holiday_sales_lift`**:
   * Mengukur persentase kenaikan (*sales lift*) omset pada hari libur nasional Indonesia dibanding hari kerja biasa (*weekdays*).

---

## 8. Standar Struktur Repository GitHub

Struktur repository lokal dan GitHub akan disusun rapi sesuai standar industri:

```text
nusantara-retail-data-pipeline/
├── README.md                          <-- Executive summary, badge CI, visual diagram, benchmark
├── LICENSE                            <-- MIT License
├── .gitignore                         <-- Mengabaikan file data besar dan temporary files
│
├── docs/
│   ├── architecture_spec.md           <-- Spesifikasi arsitektur lengkap (dokumen ini)
│   ├── data_dictionary.md             <-- Kamus kolom untuk Bronze, Silver, dan Gold
│   └── diagrams/
│       ├── medallion_pipeline.png     <-- Visual pipeline diagram
│       └── star_schema_erd.png        <-- Visual ERD Kimball model
│
├── data_generator/
│   ├── requirements.txt               <-- faker, pandas
│   └── generate_retail_data.py        <-- Script Python generator data Indonesia (FMCG + POS + CRM)
│
├── sql/
│   ├── 00_init/
│   │   └── create_database_schemas.sql
│   ├── 01_etl_control/
│   │   ├── create_etl_tables.sql
│   │   └── sp_log_pipeline_run.sql
│   ├── 02_bronze/
│   │   ├── ddl_bronze_tables.sql
│   │   └── sp_load_bronze_batch.sql
│   ├── 03_silver/
│   │   ├── ddl_silver_and_quarantine.sql
│   │   ├── sp_transform_silver_customers.sql
│   │   ├── sp_transform_silver_products.sql
│   │   └── sp_transform_silver_pos.sql
│   ├── 04_gold/
│   │   ├── ddl_gold_dimensions.sql
│   │   ├── ddl_gold_fact.sql
│   │   ├── sp_load_gold_dimensions_scd2.sql
│   │   └── sp_load_gold_fact_sales.sql
│   └── 05_analytics/
│       ├── create_analytical_views.sql
│       └── executive_kpi_queries.sql
│
├── pipeline/
│   ├── __init__.py
│   ├── config.py                      <-- Konfigurasi koneksi database & folder dataset
│   ├── runner.py                      <-- Python CLI Runner: python -m pipeline run
│   └── logger.py                      <-- Structured terminal & file logging
│
└── tests/
    ├── test_data_quality.py           <-- Assertions validasi data Silver & Gold
    └── test_reconciliation.py         <-- Pengecekan keseimbangan row count Bronze vs Gold
```

---

## 9. Checklist Persetujuan & Next Action Items

Spesifikasi di atas mengunci:
1. **Domain:** Ritel modern nasional Indonesia (Nusantara Retail).
2. **Data Contract:** 6 file CSV terdistribusi antara sistem POS toko dan CRM pelanggan.
3. **Kompleksitas Teknis:** 5 layer skema SQL Server (`etl`, `bronze`, `silver`, `silver_quarantine`, `gold`).
4. **Pembeda Utama:** Metadata Audit Logging, Data Quality Quarantine, SCD Type 2, dan Python CLI Runner.

Dengan spesifikasi yang sudah terkunci rapi ini, langkah teknis pertama kita adalah mengeksekusi **Sprint 1**:
* Membuat script Python generator `data_generator/generate_retail_data.py` untuk memproduksi 6 file CSV kotor tersebut ke folder lokal.
* Menginisialisasi git repository `nusantara-retail-data-pipeline`.
