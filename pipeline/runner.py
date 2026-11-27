"""
Simple CLI Orchestrator for Nusantara Retail Data Pipeline.

Usage:
    python -m pipeline.runner --layer all
    python -m pipeline.runner --layer bronze
    python -m pipeline.runner --layer silver
    python -m pipeline.runner --layer gold
"""

import argparse
import logging
from datetime import datetime
from pipeline.config import get_connection

# Configure clean console logging
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%Y-%m-%d %H:%M:%S",
)
logger = logging.getLogger("NusantaraPipeline")


def run_step(cursor, step_name: str, sql_command: str, batch_id: str) -> None:
    """Execute a single SQL Server Stored Procedure step with the shared batch_id."""
    logger.info(f"Starting: {step_name} (batch_id={batch_id})")
    cursor.execute(sql_command, (batch_id,))
    logger.info(f"Finished: {step_name}")


def print_audit_summary(cursor, batch_id: str) -> None:
    """Query etl.pipeline_run and display execution summary for the current batch."""
    query = """
        SELECT
            layer_name,
            pipeline_step,
            status,
            rows_read,
            rows_written,
            rows_quarantined
        FROM etl.pipeline_run
        WHERE batch_id = ?
        ORDER BY run_id ASC;
    """
    rows = cursor.execute(query, (batch_id,)).fetchall()

    print("\n" + "=" * 88)
    print(f"  PIPELINE EXECUTION AUDIT SUMMARY | BATCH: {batch_id}")
    print("=" * 88)
    print(f"{'LAYER':<10} {'STEP':<42} {'STATUS':<10} {'READ':>8} {'WRITTEN':>8} {'QUAR':>6}")
    print("-" * 88)
    for row in rows:
        q_count = row.rows_quarantined if row.rows_quarantined is not None else 0
        print(
            f"{row.layer_name:<10} {row.pipeline_step:<42} {row.status:<10} "
            f"{row.rows_read:>8,d} {row.rows_written:>8,d} {q_count:>6,d}"
        )
    print("=" * 88 + "\n")


def run_pipeline(layer: str) -> None:
    """Orchestrate Bronze, Silver, and Gold ETL Stored Procedures."""
    batch_id = f"BATCH-{datetime.now().strftime('%Y%m%d-%H%M%S')}"
    logger.info(f"Initializing pipeline run | Layer: {layer.upper()} | Batch ID: {batch_id}")

    with get_connection() as conn:
        cursor = conn.cursor()

        if layer in ("all", "bronze"):
            run_step(
                cursor,
                "Bronze Bulk Ingestion",
                "EXEC bronze.sp_load_bronze_batch @batch_id = ?;",
                batch_id,
            )

        if layer in ("all", "silver"):
            run_step(
                cursor,
                "Silver Master Data Transform",
                "EXEC silver.sp_transform_silver_master @batch_id = ?;",
                batch_id,
            )
            run_step(
                cursor,
                "Silver Customers & POS Transform + Quarantine",
                "EXEC silver.sp_transform_silver_transactions_and_customers @batch_id = ?;",
                batch_id,
            )

        if layer in ("all", "gold"):
            run_step(
                cursor,
                "Gold Dimensions Load (SCD Type 2 + Recursive Date)",
                "EXEC gold.sp_load_gold_dimensions @batch_id = ?;",
                batch_id,
            )
            run_step(
                cursor,
                "Gold Fact POS Sales Load",
                "EXEC gold.sp_load_gold_fact_sales @batch_id = ?;",
                batch_id,
            )

        print_audit_summary(cursor, batch_id)


def main() -> None:
    parser = argparse.ArgumentParser(description="Nusantara Retail Data Pipeline CLI")
    parser.add_argument(
        "--layer",
        choices=["all", "bronze", "silver", "gold"],
        default="all",
        help="Target Medallion layer to execute (default: all)",
    )
    args = parser.parse_args()
    run_pipeline(args.layer)


if __name__ == "__main__":
    main()
