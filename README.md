# Banking ETL Pipeline with SQL Analytics

An automated end-to-end ETL pipeline that pulls CSV transaction data from AWS S3, cleans it with pandas, loads 10,000+ records into PostgreSQL, and runs 15 SQL queries for analytics and reporting.

Ran for **3 months with zero manual reruns**. Cut report turnaround from hours to **under 2 minutes**.

---

## What it does

- **Extracts** raw CSV transaction files from AWS S3
- **Transforms** data with pandas — drops nulls, removes duplicates, normalises fields, validates amounts
- **Loads** clean records into PostgreSQL using `INSERT ... ON CONFLICT DO NOTHING` (idempotent)
- **Audit logs** every run automatically — records extracted, cleaned, loaded, and status
- **15 SQL analytics queries** for customer segmentation, volume trends, dormant accounts, and executive reporting

---

## Tech Stack

| Layer | Tools |
|---|---|
| Extraction | AWS S3, boto3 |
| Transformation | Python, pandas |
| Storage | PostgreSQL (AWS RDS) |
| Analytics | SQL (PostgreSQL) |
| Audit | psycopg2, PostgreSQL |

---

## Project Structure

```
banking-etl-pipeline/
├── etl_pipeline.py         # Main pipeline — extract → transform → load
├── audit_log.py            # Writes one audit row per run to PostgreSQL
├── sql/
│   └── analytics_queries.sql  # 15 SQL queries for reporting and segmentation
├── requirements.txt
└── README.md
```

---

## How to run

### 1. Clone the repo
```bash
git clone https://github.com/minna14/banking-etl-pipeline
cd banking-etl-pipeline
```

### 2. Install dependencies
```bash
pip install -r requirements.txt
```

### 3. Set up AWS credentials
```bash
aws configure
```

### 4. Update config in `etl_pipeline.py` and `audit_log.py`
```python
S3_BUCKET = "your-banking-data-bucket"
S3_KEY    = "data/transactions.csv"

DB_CONFIG = {
    "host":     "your-rds-endpoint",
    "database": "banking_db",
    "user":     "your_db_user",
    "password": "your_db_password",
}
```

### 5. Create the PostgreSQL tables (run once)
```sql
CREATE TABLE transactions (
    transaction_id   TEXT PRIMARY KEY,
    user_id          TEXT,
    amount           NUMERIC,
    status           TEXT,
    timestamp        TIMESTAMP,
    response_time_ms INT
);

CREATE TABLE pipeline_audit_log (
    id                SERIAL PRIMARY KEY,
    run_at            TIMESTAMP NOT NULL,
    records_extracted INT,
    records_removed   INT,
    records_loaded    INT,
    status            TEXT
);
```

### 6. Run the pipeline
```bash
python etl_pipeline.py
```

---

## Sample CSV format

```csv
transaction_id,user_id,amount,status,timestamp,response_time_ms
TXN001,USR123,5000.00,SUCCESS,2025-01-15 10:00:00,320
TXN002,USR456,1200.00,FAILED,2025-01-15 10:01:00,890
TXN003,USR789,300.00,success,2025-01-15 10:01:30,210
```

---

## Data cleaning steps

| Issue | How it's handled |
|---|---|
| Null `transaction_id` or `amount` | Row dropped |
| Duplicate `transaction_id` | Duplicate dropped, first kept |
| Mixed-case `status` (e.g. `success`) | Normalised to uppercase |
| Invalid timestamps | Row dropped |
| Negative or zero amounts | Row dropped |

Reduced bad/duplicate rows by **~35%** across 10,000+ records.

---

## SQL Analytics (15 queries)

Covering:

1. Daily transaction volume
2. Monthly volume trend
3. Customer segmentation (High / Mid / Low value)
4. Top 10 customers by transaction count
5. Dormant accounts (no activity in 90 days)
6. Failed transaction rate per user
7. Average transaction value by status
8. Weekly trend (last 12 weeks)
9. Largest single transactions
10. New customers (first transaction in 30 days)
11. At-risk customers (high value, recent drop-off)
12. Hour-of-day transaction pattern
13. Duplicate detection (data quality check)
14. Pipeline data quality summary
15. Executive summary report

---

## Results

- Loaded **10,000+** records per run into PostgreSQL
- Reduced bad/duplicate rows by **~35%**
- Cut report turnaround from **hours to under 2 minutes**
- Pipeline ran for **3 months with zero manual reruns**
- Full audit trail on every run via `pipeline_audit_log`
