# Nusantara Retail Data Pipeline & Warehouse
> **Enterprise Medallion Data Warehouse (Bronze, Silver, Gold Star Schema) with Automated Audit Logging, Data Quality Quarantine, and SCD Type 2 Lifecycle Tracking.**

![SQL Server](https://img.shields.io/badge/Database-SQL_Server-CC292B?logo=microsoftsqlserver&logoColor=white)
![T-SQL](https://img.shields.io/badge/Language-T--SQL-blue)
![Python](https://img.shields.io/badge/Orchestrator-Python_3.11-3776AB?logo=python&logoColor=white)
![Architecture](https://img.shields.io/badge/Design-Extended_Medallion-success)
![Data Model](https://img.shields.io/badge/Model-Kimball_Star_Schema-orange)
![License](https://img.shields.io/badge/License-MIT-green)

---

## 1. Project Overview

**Nusantara Retail Data Pipeline** is an end-to-end Data Engineering project simulating a national Fast-Moving Consumer Goods (FMCG) and modern trade retail network in Indonesia (**PT Nusantara Retail Sentosa**).

The enterprise operates **20 retail stores** (Hypermarket, Supermarket, and Express formats) across Jabodetabek, West Java, Central Java, East Java, and Outer Islands. The engineering mission is to consolidate disparate operational store sales (Point of Sales / POS) and central membership records (CRM), resolve complex real-world data quality anomalies, and build an analytics-ready **Kimball Star Schema Data Warehouse**.

### Why This Project Stands Out
1. **Metadata-Driven ETL & Control Plane (`etl` schema):** Centralized execution logging in `etl.pipeline_run` tracking start/end runtime, rows read, rows written, rows quarantined, and error messages inside `TRY...CATCH` blocks.
2. **Data Quality Framework & Quarantine Engine (`silver_quarantine` schema):** Malformed records (e.g., negative quantities, invalid 16-digit Indonesian NIK, unparseable dates, orphan SKUs) are routed into quarantine tables with standardized error codes and rejection reasons instead of silent drops.
3. **Slowly Changing Dimensions (SCD Type 2):** Customer inter-provincial relocations are tracked in `gold.dim_customer` using surrogate keys, `valid_from`, `valid_to`, and `is_current` flags, computed via `LEAD()` window functions.
4. **Referential Integrity & Unknown Member Handling:** Non-member walk-in transactions and quarantined customer sales safely resolve to an explicit `Unknown Member (-1)` record, preserving 100% of store revenue in `fact_pos_sales`.
5. **Automated Python CLI & Reconciliation Testing:** Modular `pyodbc` orchestrator executes all 19 Stored Procedure steps under a unified `batch_id`, followed by a `pytest` suite validating 100% Bronze-to-Silver-to-Gold row accounting.

---

## 2. End-to-End Architecture

### 2.1 Extended Medallion Pipeline Flow

```mermaid
flowchart TD
    subgraph S["1. Disparate Source Systems (Batch CSV)"]
        POS["POS In-Store Cashier Systems (Stores, Transactions, Line Items)"]
        CRM["Central CRM and Loyalty App (Customers, Addresses, Products, Tiers)"]
    end

    subgraph B["2. Bronze Layer (Raw Staging)"]
        BRZ["Schema: bronze - Updatable Views and RFC-4180 CSV BULK INSERT with audit columns"]
    end

    subgraph SQ["3. Silver Layer and Data Quality Quarantine"]
        direction TB
        DQ{"Data Quality Gate"}
        SILVER["Schema: silver - Deduplication via ROW_NUMBER, type casting, phone normalization"]
        QUARANTINE["Schema: silver_quarantine - Rejected rows with reject_reason and error_code"]
    end

    subgraph G["4. Gold Layer (Kimball Star Schema)"]
        F_SALES["fact_pos_sales (Grain: 1 row per transaction item)"]
        D_CUST["dim_customer (SCD Type 2 + Unknown -1)"]
        D_PRD["dim_product"]
        D_STR["dim_store"]
        D_DATE["dim_date (Recursive CTE)"]
    end

    subgraph A["5. Serving Layer (Analytics and BI)"]
        VIEWS["Analytical Views: MoM Revenue Growth (LAG), Pareto 80/20, Regional Rank, Holiday Lift"]
    end

    subgraph CP["Control Plane and Audit Logging"]
        ETL["Schema: etl - etl.pipeline_run and etl.dq_rules_catalog"]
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

### 2.2 Gold Layer Kimball Star Schema (ERD)

```mermaid
erDiagram
    dim_date ||--o{ fact_pos_sales : "date_key"
    dim_store ||--o{ fact_pos_sales : "store_sk"
    dim_product ||--o{ fact_pos_sales : "product_sk"
    dim_customer ||--o{ fact_pos_sales : "customer_sk"

    dim_date {
        int date_key PK
        date full_date
        int year
        tinyint quarter
        tinyint month
        bit is_weekend
        bit is_holiday
    }

    dim_store {
        int store_sk PK
        varchar store_id
        nvarchar store_name
        varchar store_format
        nvarchar province
        varchar region_group
    }

    dim_product {
        int product_sk PK
        varchar product_sku
        nvarchar product_name
        nvarchar category_name
        decimal unit_cost
        decimal unit_price
        decimal margin_pct
    }

    dim_customer {
        int customer_sk PK
        varchar customer_id
        char nik
        nvarchar full_name
        nvarchar city
        nvarchar province
        date valid_from
        date valid_to
        bit is_current
    }

    fact_pos_sales {
        bigint sales_item_sk PK
        int date_key FK
        int customer_sk FK
        int product_sk FK
        int store_sk FK
        varchar transaction_id
        int quantity
        decimal net_sales_amount
        decimal cogs_amount
        decimal gross_profit
    }
```

---

## 3. Injected Real-World Anomalies Catalog

The synthetic dataset injects measurable data corruption patterns to validate pipeline resilience:

| Anomaly ID | Description | Target Entity | Pipeline Resolution Strategy |
|---|---|---|---|
| **ANO-01** | Duplicate Cashier Syncs (160 rows) | `pos_transactions` | Deduplicated in Silver via `ROW_NUMBER() OVER (PARTITION BY transaction_id ORDER BY _ingested_at DESC) = 1`. |
| **ANO-02** | Inconsistent & Corrupt Dates (92 rows) | `pos_transactions`, `crm_customers` | Multi-pass parsing with `TRY_CONVERT(..., 120/103)` and fallback routing to `ERR_INVALID_DATE_FORMAT` / `ERR_BIRTH_DATE_INVALID`. |
| **ANO-03** | Malformed NIK & Phone Formats (65 NIK errors) | `crm_customers` | Cleaned hyphens/spaces and normalized phones to `+62...`; non-16-digit or non-numeric NIKs routed to quarantine (`ERR_NIK_INVALID`). |
| **ANO-04** | Non-Positive Quantities & Prices (327 rows) | `pos_transaction_items` | Flagged and routed to `silver_quarantine.pos_transaction_items` with codes `ERR_QTY_NON_POSITIVE` and `ERR_PRICE_ZERO_OR_NEGATIVE`. |
| **ANO-05** | Orphan Product SKUs (304 rows) | `pos_transaction_items` | Referential check against `silver.crm_products` routes unmapped SKUs (`SKU-GHOST-999`) to quarantine (`ERR_ORPHAN_SKU`). |
| **ANO-06** | Customer Relocation Over Time (198 moves) | `crm_customer_addresses` | Captured via **SCD Type 2** (`valid_from`, `valid_to`, `is_current = 0/1`) and matched via point-in-time range joins. |

---

## 4. Repository Structure

```text
nusantara-retail-data-pipeline/
├── README.md                          <-- Project showcase, Mermaid diagrams, and benchmark metrics
├── LICENSE                            <-- MIT Open Source License
├── .gitignore
│
├── docs/
│   ├── architecture_spec.md           <-- Master engineering architecture specification
│   └── tickets_progress.md            <-- Jira-style engineering sprint and ticket log
│
├── 01_datasets/                       <-- Seed batch CSV files
│   ├── source_pos/                    <-- pos_stores.csv, pos_transactions.csv, pos_transaction_items.csv
│   └── source_crm/                    <-- crm_customers.csv, crm_customer_addresses.csv, crm_products.csv, crm_loyalty_tiers.csv
│
├── data_generator/
│   └── generate_retail_data.py        <-- Python synthetic generator (id_ID locale, Faker, Pandas)
│
├── sql/
│   ├── 00_init/                       <-- Database creation and schema provisioning
│   ├── 01_etl_control/                <-- Control plane: etl.pipeline_run, audit stored procedures
│   ├── 02_bronze/                     <-- Staging tables and batch bulk load procedures
│   ├── 03_silver/                     <-- Conformed tables, quarantine tables and cleansing procedures
│   ├── 04_gold/                       <-- Kimball Star Schema (SCD2 dimensions, fact tables and indexing)
│   └── 05_analytics/                  <-- Executive KPI views and advanced analytical queries
│
├── pipeline/                          <-- Python CLI automation runner
│   ├── __init__.py
│   ├── config.py                      <-- SQL Server ODBC connection helper
│   └── runner.py                      <-- CLI entry point (python -m pipeline.runner)
│
├── tests/
│   └── test_reconciliation.py         <-- Pytest data quality and reconciliation suite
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
* **Microsoft SQL Server** with **ODBC Driver 18 for SQL Server**
* **SQL Server Management Studio (SSMS)** or `sqlcmd`

### Step 1: Clone Repository & Install Python Dependencies
```bash
git clone https://github.com/DimasBaskara666/nusantara-retail-data-pipeline.git
cd nusantara-retail-data-pipeline
pip install -r requirements.txt
```

### Step 2: Provision Database Objects (First-Time Setup)
Execute the SQL scripts inside `sql/` in sequential order (`00_init` -> `01_etl_control` -> `02_bronze` -> `03_silver` -> `04_gold` -> `05_analytics`) via SSMS or `sqlcmd`.

### Step 3: Run End-to-End Pipeline via Python CLI & Validate
```bash
# Execute full Bronze -> Silver -> Gold pipeline with centralized audit summary
python -m pipeline.runner --layer all

# Run automated data quality and reconciliation tests
pytest -v
```

---

## 7. Author & Contact
* **Lead Engineer:** Dimas Bratakusumah, S.Kom (Informatics, Institut Teknologi Nasional Bandung)
* **Specialization:** Data Engineering, Database Systems, T-SQL, Python
* **Links:** [GitHub](https://github.com/DimasBaskara666) | [LinkedIn](https://www.linkedin.com/in/dimas-bratakusumah-1b480936a/) | [Portfolio](https://dimasbratakusumah.vercel.app/)
