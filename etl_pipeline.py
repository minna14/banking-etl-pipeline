"""
etl_pipeline.py
---------------
End-to-end ETL pipeline:
  1. Pull CSV transaction data from AWS S3
  2. Clean and validate with pandas
  3. Load into PostgreSQL
  4. Write an audit log entry for every run

Ran for 3 months with zero manual reruns.
"""

import boto3
import pandas as pd
import psycopg2
from io import StringIO
from datetime import datetime
from audit_log import log_run

# ── Config ────────────────────────────────────────────────────────────────────
S3_BUCKET  = "your-banking-data-bucket"       # replace
S3_KEY     = "data/transactions.csv"           # replace

DB_CONFIG = {
    "host":     "your-rds-endpoint",           # replace
    "database": "banking_db",
    "user":     "your_db_user",
    "password": "your_db_password",
    "port":     5432,
}
# ──────────────────────────────────────────────────────────────────────────────


def run_pipeline():
    """
    Runs the full ETL pipeline. Call this directly or trigger via Lambda/cron.
    """
    run_start = datetime.utcnow()
    print(f"[{run_start}] Pipeline started.")

    # Step 1 — Extract
    raw_df = extract_from_s3(S3_BUCKET, S3_KEY)

    # Step 2 — Transform
    clean_df, removed = transform(raw_df)

    # Step 3 — Load
    rows_loaded = load_to_postgres(clean_df)

    # Step 4 — Audit log
    log_run(
        run_at=run_start,
        records_extracted=len(raw_df),
        records_removed=removed,
        records_loaded=rows_loaded,
    )

    print(f"Pipeline complete. {rows_loaded} rows loaded, {removed} rows dropped.")


# ── Extract ───────────────────────────────────────────────────────────────────

def extract_from_s3(bucket: str, key: str) -> pd.DataFrame:
    """Downloads CSV from S3 and returns a raw DataFrame."""
    s3 = boto3.client("s3")
    obj = s3.get_object(Bucket=bucket, Key=key)
    content = obj["Body"].read().decode("utf-8")
    df = pd.read_csv(StringIO(content))
    df.columns = [c.strip().lower().replace(" ", "_") for c in df.columns]
    print(f"[extract] {len(df)} records pulled from s3://{bucket}/{key}")
    return df


# ── Transform ─────────────────────────────────────────────────────────────────

def transform(df: pd.DataFrame):
    """
    Cleans the raw DataFrame:
      - Drops rows with null transaction_id or amount
      - Removes duplicate transaction_ids
      - Normalises status to uppercase
      - Parses timestamps
      - Removes negative amounts
    Returns (clean_df, count_removed)
    """
    before = len(df)

    # Drop nulls in critical columns
    df = df.dropna(subset=["transaction_id", "amount"])

    # Remove duplicates
    df = df.drop_duplicates(subset=["transaction_id"])

    # Normalise status
    if "status" in df.columns:
        df["status"] = df["status"].str.strip().str.upper()

    # Parse timestamps
    if "timestamp" in df.columns:
        df["timestamp"] = pd.to_datetime(df["timestamp"], errors="coerce")
        df = df.dropna(subset=["timestamp"])

    # Remove invalid amounts
    df = df[df["amount"] > 0]

    removed = before - len(df)
    print(f"[transform] {removed} bad/duplicate rows dropped. {len(df)} clean records remain.")
    return df, removed


# ── Load ──────────────────────────────────────────────────────────────────────

def load_to_postgres(df: pd.DataFrame) -> int:
    """
    Loads the clean DataFrame into the `transactions` table in PostgreSQL.
    Uses INSERT ... ON CONFLICT DO NOTHING to avoid re-inserting duplicates.
    """
    conn = psycopg2.connect(**DB_CONFIG)
    cursor = conn.cursor()

    insert_sql = """
        INSERT INTO transactions (transaction_id, user_id, amount, status, timestamp, response_time_ms)
        VALUES (%s, %s, %s, %s, %s, %s)
        ON CONFLICT (transaction_id) DO NOTHING;
    """

    rows = [
        (
            row["transaction_id"],
            row.get("user_id"),
            row["amount"],
            row.get("status"),
            row.get("timestamp"),
            row.get("response_time_ms"),
        )
        for _, row in df.iterrows()
    ]

    cursor.executemany(insert_sql, rows)
    conn.commit()
    loaded = cursor.rowcount if cursor.rowcount != -1 else len(rows)

    cursor.close()
    conn.close()

    print(f"[load] {len(rows)} rows inserted into PostgreSQL.")
    return len(rows)


if __name__ == "__main__":
    run_pipeline()
