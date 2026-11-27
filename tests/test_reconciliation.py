"""
Automated Data Quality & Reconciliation Tests for NusantaraRetailDW.

Run via:
    pytest -v
"""

import pytest
from pipeline.config import get_connection


@pytest.fixture(scope="module")
def db_cursor():
    """Provide a shared database cursor for reconciliation tests."""
    with get_connection() as conn:
        yield conn.cursor()


def test_bronze_tables_populated(db_cursor):
    """Ensure all 7 Bronze staging tables contain raw ingested rows."""
    expected_tables = [
        "bronze.pos_stores",
        "bronze.pos_transactions",
        "bronze.pos_transaction_items",
        "bronze.crm_products",
        "bronze.crm_loyalty_tiers",
        "bronze.crm_customers",
        "bronze.crm_customer_addresses",
    ]
    for table in expected_tables:
        count = db_cursor.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        assert count > 0, f"Table {table} should not be empty"


def test_silver_customers_reconciliation(db_cursor):
    """Verify Bronze customers == Silver clean + Silver Quarantine (100% accounting)."""
    bronze_cnt = db_cursor.execute("SELECT COUNT(*) FROM bronze.crm_customers").fetchone()[0]
    silver_cnt = db_cursor.execute("SELECT COUNT(*) FROM silver.crm_customers").fetchone()[0]
    quar_cnt = db_cursor.execute("SELECT COUNT(*) FROM silver_quarantine.crm_customers").fetchone()[0]

    assert silver_cnt > 0
    assert quar_cnt > 0
    assert bronze_cnt == silver_cnt + quar_cnt


def test_silver_items_reconciliation(db_cursor):
    """Verify Bronze items == Silver clean + Silver Quarantine (100% accounting)."""
    bronze_cnt = db_cursor.execute("SELECT COUNT(*) FROM bronze.pos_transaction_items").fetchone()[0]
    silver_cnt = db_cursor.execute("SELECT COUNT(*) FROM silver.pos_transaction_items").fetchone()[0]
    quar_cnt = db_cursor.execute("SELECT COUNT(*) FROM silver_quarantine.pos_transaction_items").fetchone()[0]

    assert silver_cnt > 0
    assert quar_cnt > 0
    assert bronze_cnt == silver_cnt + quar_cnt


def test_gold_unknown_member_exists(db_cursor):
    """Verify Unknown Member (-1) exists in gold.dim_customer for walk-in sales."""
    row = db_cursor.execute(
        "SELECT customer_id, is_current FROM gold.dim_customer WHERE customer_sk = -1"
    ).fetchone()
    assert row is not None, "Unknown Member (-1) missing from gold.dim_customer"
    assert row.customer_id == "UNKNOWN"
    assert row.is_current == 1


def test_gold_scd2_historical_versions_exist(db_cursor):
    """Verify SCD Type 2 tracks both expired (is_current=0) and active (is_current=1) records."""
    expired_cnt = db_cursor.execute(
        "SELECT COUNT(*) FROM gold.dim_customer WHERE is_current = 0"
    ).fetchone()[0]
    active_cnt = db_cursor.execute(
        "SELECT COUNT(*) FROM gold.dim_customer WHERE is_current = 1"
    ).fetchone()[0]

    assert expired_cnt > 0, "Expected historical SCD2 records with is_current = 0"
    assert active_cnt > 0, "Expected active records with is_current = 1"


def test_gold_fact_sales_integrity(db_cursor):
    """Verify Gold fact_pos_sales has positive financials and all 4 analytics views work."""
    row = db_cursor.execute(
        """
        SELECT
            COUNT(*) AS total_rows,
            MIN(net_sales_amount) AS min_net_sales,
            SUM(net_sales_amount) AS total_net_revenue
        FROM gold.fact_pos_sales
        """
    ).fetchone()

    assert row.total_rows > 0
    assert row.min_net_sales > 0
    assert row.total_net_revenue > 0

    # Verify all 4 serving layer views return rows without error
    for view_name in [
        "gold.v_monthly_revenue_growth",
        "gold.v_pareto_product_analysis",
        "gold.v_regional_store_performance",
        "gold.v_holiday_vs_weekday_sales",
    ]:
        view_cnt = db_cursor.execute(f"SELECT COUNT(*) FROM {view_name}").fetchone()[0]
        assert view_cnt > 0, f"Analytical view {view_name} returned 0 rows"
