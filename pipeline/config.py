"""
Configuration and database connection helper for Nusantara Retail Data Pipeline.
"""

import os
import pyodbc

# Default local SQL Server configuration (can be overridden via environment variables)
DB_SERVER = os.getenv("DWH_SERVER", r"localhost\SQLEXPRESS")
DB_NAME = os.getenv("DWH_DATABASE", "NusantaraRetailDW")
DB_DRIVER = os.getenv("DWH_DRIVER", "ODBC Driver 18 for SQL Server")


def get_connection() -> pyodbc.Connection:
    """Create and return an autocommit connection to NusantaraRetailDW."""
    conn_str = (
        f"DRIVER={{{DB_DRIVER}}};"
        f"SERVER={DB_SERVER};"
        f"DATABASE={DB_NAME};"
        "Trusted_Connection=yes;"
        "TrustServerCertificate=yes;"
    )
    # autocommit=True ensures Stored Procedures with internal TRY/CATCH & TRUNCATE run cleanly
    return pyodbc.connect(conn_str, autocommit=True)
