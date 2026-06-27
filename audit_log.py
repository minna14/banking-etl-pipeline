"""
audit_log.py
------------
Writes a row to the `pipeline_audit_log` table after every pipeline run.
This is how we knew the pipeline ran clean for 3 months — zero manual reruns.
"""

import psycopg2
from datetime import datetime

DB_CONFIG = {
    "host":     "your-rds-endpoint",
    "database": "banking_db",
    "user":     "your_db_user",
    "password": "your_db_password",
    "port":     5432,
}


def log_run(run_at: datetime, records_extracted: int, records_removed: int, records_loaded: int):
    """
    Inserts one audit record per pipeline run.

    Table schema (create once):
        CREATE TABLE pipeline_audit_log (
            id                  SERIAL PRIMARY KEY,
            run_at              TIMESTAMP NOT NULL,
            records_extracted   INT,
            records_removed     INT,
            records_loaded      INT,
            status              TEXT
        );
    """
    status = "SUCCESS" if records_loaded > 0 else "NO_RECORDS"

    conn   = psycopg2.connect(**DB_CONFIG)
    cursor = conn.cursor()

    cursor.execute(
        """
        INSERT INTO pipeline_audit_log
            (run_at, records_extracted, records_removed, records_loaded, status)
        VALUES (%s, %s, %s, %s, %s);
        """,
        (run_at, records_extracted, records_removed, records_loaded, status)
    )

    conn.commit()
    cursor.close()
    conn.close()

    print(f"[audit_log] Run logged — status: {status}, loaded: {records_loaded} rows.")
