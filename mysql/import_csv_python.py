"""
Optional Python fallback importer for MySQL.
Use this ONLY if `LOAD DATA LOCAL INFILE` in 02_import_csv_load_data.sql is blocked
by local MySQL permissions.

Prerequisites:
    pip install pymysql sqlalchemy pandas
    (Run 01_create_database_and_schema.sql in MySQL Workbench first!)

Usage:
    Set MYSQL_USER, MYSQL_PASSWORD (or edit defaults below), then run:
        python d:\\RFM\\mysql\\import_csv_python.py
"""
import os
from pathlib import Path
from urllib.parse import quote_plus
import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.types import String, Integer, DateTime, Numeric

CSV_PATH = Path(r"d:\RFM\cleaned_online_retail_II.csv")

MYSQL_HOST = os.getenv("MYSQL_HOST", "127.0.0.1")
MYSQL_PORT = os.getenv("MYSQL_PORT", "3306")
MYSQL_USER = os.getenv("MYSQL_USER", "root")
MYSQL_PASSWORD = os.getenv("MYSQL_PASSWORD", "")  # Set env var or prompt
MYSQL_DB = "ecommerce_analytics"

if not MYSQL_PASSWORD:
    import getpass
    MYSQL_PASSWORD = getpass.getpass(f"Enter MySQL password for {MYSQL_USER}@{MYSQL_HOST}: ")

url = f"mysql+pymysql://{quote_plus(MYSQL_USER)}:{quote_plus(MYSQL_PASSWORD)}@{MYSQL_HOST}:{MYSQL_PORT}/{MYSQL_DB}?charset=utf8mb4"
engine = create_engine(url, fast_executemany=False)

print(f"Reading {CSV_PATH} ...")
df = pd.read_csv(
    CSV_PATH,
    parse_dates=["invoice_date"],
    dtype={
        "invoice": str,
        "stock_code": str,
        "description": str,
        "quantity": "int64",
        "price": "float64",
        "customer_id": "int64",
        "country": str,
        "total_amount": "float64",
    },
)
print(f"Loaded {len(df):,} rows. Truncating staging_transactions ...")

with engine.begin() as conn:
    conn.execute(text("TRUNCATE TABLE staging_transactions;"))

print("Uploading to staging_transactions in chunks of 10,000 rows ...")
df.to_sql(
    name="staging_transactions",
    con=engine,
    if_exists="append",
    index=False,
    chunksize=10_000,
    method="multi",
    dtype={
        "invoice": String(20),
        "stock_code": String(20),
        "description": String(255),
        "quantity": Integer(),
        "invoice_date": DateTime(),
        "price": Numeric(10, 4),
        "customer_id": Integer(),
        "country": String(100),
        "total_amount": Numeric(12, 4),
    },
)

with engine.connect() as conn:
    count = conn.execute(text("SELECT COUNT(*) FROM staging_transactions;")).scalar()
print(f"Upload complete! staging_transactions now contains {count:,} rows.")
print("Next: Run Steps 2–5 of 02_import_csv_load_data.sql in MySQL Workbench, then 03_validation_checks.sql.")
