# Nusantara Retail Data Pipeline & Warehouse
> **Enterprise Medallion Data Warehouse (Bronze, Silver, Gold Star Schema) with Automated Audit Logging, Data Quality Quarantine, and SCD Type 2 Lifecycle Tracking.**

![SQL Server](https://img.shields.io/badge/Database-SQL_Server_2022-CC292B?logo=microsoftsqlserver&logoColor=white)
![T-SQL](https://img.shields.io/badge/Language-T--SQL-blue)
![Python](https://img.shields.io/badge/Orchestrator-Python_3.11-3776AB?logo=python&logoColor=white)
![Architecture](https://img.shields.io/badge/Design-Extended_Medallion-success)
![Data Model](https://img.shields.io/badge/Model-Kimball_Star_Schema-orange)
![License](https://img.shields.io/badge/License-MIT-green)

---

## 1. Project Overview

**Nusantara Retail Data Pipeline** is an end-to-end, production-grade Data Engineering project simulating a national Fast-Moving Consumer Goods (FMCG) and modern trade retail enterprise in Indonesia (**PT Nusantara Retail Sentosa**). 

The enterprise operates over 150 retail stores (Hypermarket, Supermarket, and Express formats) nationwide. The data engineering mission is to consolidate disparate operational store sales (Point of Sales / POS) and central membership records (CRM), resolve complex real-world data quality anomalies, and build an analytics-ready **Kimball Star Schema Data Warehouse**.

### Why This Project Stands Out (Beyond Standard Tutorials)
Unlike typical tutorial clones that simply ingest clean data and drop errors, this pipeline incorporates senior data engineering design patterns:
1. **Metadata-Driven ETL & Control Plane (`etl` schema):** Centralized execution logging in `etl.pipeline_run` tracking start/end runtime, rows read, rows written, rows quarantined, and error stack traces inside robust `TRY...CATCH` blocks.
2. **Data Quality Framework & Quarantine Engine (`silver_quarantine` schema):** Malformed records (e.g., negative quantities, malformed Indonesian NIK, orphan SKUs) are diverted into quarantine tables with standard error codes and human-readable rejection reasons instead of silent drops.
3. **Slowly Changing Dimensions (SCD Type 2):** Historical customer relocation across Indonesian provinces is tracked in `dim_customer` using surrogate keys, `valid_from`, `valid_to`, and `is_current` flags.
4. **Referential Integrity & Unknown Member Handling:** Non-member walk-in transactions safely resolve to an explicit `Unknown Member (-1)` record, preserving 100% referential integrity without dropping anonymous sales.
5. **Indonesian FMCG Domain Context:** Tailored with authentic Indonesian FMCG products, store networks across Java and Outer Islands, 16-digit NIK validation, and local phone number normalization.

---

## 2. End-to-End Architecture

```mermaid
flowchart TD
    subgraph S["1. Disparate Source Systems (Batch CSV)"]
        POS["POS In-Store Cashier Systems<br/>(Stores, Transactions, Line Items)"]
        CRM["Central CRM & Loyalty App<br/>(Customers, Addresses, Products, Tiers)"]
    end

    subgraph B["2. Bronze Layer (Raw Staging)"]
        BRZ["Schema: bronze<br/>- All columns stored as NVARCHAR<br/>- Audit columns: _ingested_at, _source_file, _batch_id"]
    end

    subgraph SQ["3. Silver Layer & Data Quality Quarantine"]
        direction TB
        DQ{"Data Quality Gate<br/>(Validation Rules)"}
        SILVER["Schema: silver (Conformed Data)<br/>- Deduplication via ROW_NUMBER()<br/>- Date parsing & type casting<br/>- Text cleaning & phone normalization"]
        QUARANTINE["Schema: silver_quarantine<br/>- Stores rejected invalid rows<br/>- Rejection reason, error code, timestamp"]
    end

    subgraph G["4. Gold Layer (Kimball Star Schema)"]
        F_SALES["fact_pos_sales<br/>(Grain: 1 row per transaction item)"]
        D_CUST["dim_customer (SCD Type 2)"]
        D_PRD["dim_product"]
        D_STR["dim_store"]
        D_DATE["dim_date"]
    end

    subgraph A["5. Serving Layer (Analytics & BI)"]
        VIEWS["Analytical Views & KPIs<br/>- Month-over-Month Revenue Growth (LAG)<br/>- 80/20 Pareto Product Contribution<br/>- Regional Sales Migration Patterns"]
    end

    subgraph CP["Control Plane & Audit Logging"]
        ETL["Schema: etl<br/>- etl.pipeline_run<br/>- etl.dq_rules_catalog"]
    end

    POS --> BRZ
    CRM --> BRZ
    BRZ --> DQ
    DQ -- "Pass Validation" --> SILVER
    DQ -- "Fail Validation" --> QUARANTINE
    SILVER --> G
    D_CUST --- F_SALES
    D_PRD --- F_SALES
    D_STR --- F_SALES
    D_DATE --- F_SALES
    G --> VIEWS
    CP -.-> B
    CP -.-> SQ
    CP -.-> G
```

---

## 3. Injected Real-World Anomalies Catalog

The synthetic dataset specifically injects real-world data corruption patterns to validate pipeline resilience:

| Anomaly ID | Description | Injected Frequency | Pipeline Resolution Strategy |
|---|---|---|---|
| **ANO-01** | Duplicate Cashier Syncs | ~2% of transactions | Deduplicated in Silver via `ROW_NUMBER() OVER (PARTITION BY transaction_id ORDER BY _ingested_at DESC) = 1`. |
| **ANO-02** | Inconsistent Date Formats | ~5% mixed `DD/MM/YYYY`, timestamps, invalid strings | Multi-pass parsing with `TRY_CONVERT(DATETIME2, ...)` and fallback quarantine routing. |
| **ANO-03** | Malformed Indonesian Identifiers | ~7% invalid NIK (not 16 digits) & dirty phone numbers | String cleaning (`REPLACE`, `TRIM`). If length != 16 or non-numeric, routed to `silver_quarantine`. |
| **ANO-04** | Negative/Zero Quantities & Prices | ~1.5% cashier entry errors (`qty <= 0`, `price <= 0`) | Flagged by Data Quality Engine and moved to `silver_quarantine_pos_items` with code `ERR_NUMERIC_RANGE`. |
| **ANO-05** | Orphan Product SKUs | ~1.5% unmapped items (`SKU-GHOST-999`) | Referential integrity check routes orphan items to quarantine with code `ERR_ORPHAN_SKU`. |
| **ANO-06** | Customer Relocation Over Time | 15% of members relocated across provinces | Captured via **SCD Type 2** (`valid_from`, `valid_to`, `is_current = 0/1`). |

---

## 4. Repository Structure

```text
nusantara-retail-data-pipeline/
├── README.md                          <-- You are here
├── LICENSE                            <-- MIT Open Source License
├── .gitignore
│
├── docs/
│   ├── architecture_spec.md           <-- Master engineering architecture specification
│   └── tickets_progress.md            <-- Jira-style engineering sprint & ticket log
│
├── 01_datasets/                       <-- Seed batch CSV files
│   ├── source_pos/                    <-- pos_stores.csv, pos_transactions.csv, pos_transaction_items.csv
│   └── source_crm/                    <-- crm_customers.csv, crm_customer_addresses.csv, crm_products.csv, crm_loyalty_tiers.csv
│
├── data_generator/
│   └── generate_retail_data.py        <-- Python synthetic generator (id_ID locale, Faker, Pandas)
│
├── sql/
│   ├── 00_init/                       <-- Database creation & schema provisioning
│   ├── 01_etl_control/                <-- Control plane: etl.pipeline_run, audit stored procedures
│   ├── 02_bronze/                     <-- Staging tables & batch bulk load procedures
│   ├── 03_silver/                     <-- Conformed tables, quarantine tables & cleansing procedures
│   ├── 04_gold/                       <-- Kimball Star Schema (SCD2 dimensions, fact tables & indexing)
│   └── 05_analytics/                  <-- Executive KPI views & advanced analytical queries
│
├── pipeline/                          <-- Python CLI automation runner
│   ├── __init__.py
│   ├── config.py                      <-- SQL Server ODBC connection helper
│   └── runner.py                      <-- CLI entry point (python -m pipeline.runner)
│
├── tests/
│   └── test_reconciliation.py         <-- Pytest data quality & reconciliation suite
│
├── pytest.ini
└── requirements.txt
```

---

## 5. Verified Pipeline Results & Business Metrics

End-to-end execution across all 19 pipeline steps completes in **~4 seconds** with 100% row-count accounting:

| Metric / Layer | Verified Result |
|---|---|
| **Bronze Ingestion** | **30,905** raw records loaded across 7 staging tables (`FORMAT = 'CSV'`, RFC-4180 compliant) |
| **Silver Cleansing & Deduplication** | **160** duplicate cashier syncs eliminated via `ROW_NUMBER()` |
| **Data Quality Quarantine** | **806** defective records routed to `silver_quarantine` (83 invalid customers, 92 unparseable dates, 631 item/SKU violations) |
| **Gold Dimensions** | **730** calendar dates (Recursive CTE), **20** stores, **35** products, **1,616** customer SCD Type 2 rows (incl. Unknown Member `-1`) |
| **Gold Fact Sales (`fact_pos_sales`)** | **18,618** validated sales items (`7,165` non-member `-1` + `11,453` registered members) |
| **Total Financial Volume** | **Rp 827,004,930** Net Revenue / **Rp 162,447,080** Gross Profit (~19.6% margin) |
| **Reconciliation Suite (`pytest -v`)** | **6 / 6 tests passed** in 0.93s |

---

## 6. Quick Start & Setup

### Prerequisites
* **Python 3.10+**
* **Microsoft SQL Server 2019 / 2022 / 2025** with **ODBC Driver 18 for SQL Server**
* **SQL Server Management Studio (SSMS)** or `sqlcmd`

### Step 1: Clone Repository & Install Python Dependencies
```bash
git clone https://github.com/<your-username>/nusantara-retail-data-pipeline.git
cd nusantara-retail-data-pipeline
pip install -r requirements.txt
```

### Step 2: Provision Database Objects (First-Time Setup)
Execute the SQL scripts inside `sql/` in sequential order (`00_init` -> `01_etl_control` -> `02_bronze` -> `03_silver` -> `04_gold` -> `05_analytics`) via SSMS or `sqlcmd`.

### Step 3: Run End-to-End Pipeline via Python CLI & Validate
```bash
# Execute full Bronze -> Silver -> Gold pipeline with centralized audit summary
python -m pipeline.runner --layer all

# Run automated data quality & reconciliation tests
pytest -v
```

---

## 7. Author & Acknowledgements
* **Lead Engineer:** Dimas Bratakusumah, S.Kom (Informatics, Institut Teknologi Nasional Bandung)
* **Specialization:** Data Engineering, Database Systems, T-SQL, Python
* **Contact:** [LinkedIn](https://www.linkedin.com/in/dimas-bratakusumah/) | [GitHub](https://github.com/DimasBaskara666)
