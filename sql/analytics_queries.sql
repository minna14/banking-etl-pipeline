-- =============================================================
-- BANKING ETL PIPELINE — SQL ANALYTICS QUERIES
-- =============================================================
-- 15 queries for customer segmentation, volume trends,
-- dormant account detection, and reporting.
-- All queries target the `transactions` table in PostgreSQL.
-- =============================================================


-- ---------------------------------------------------------------
-- 1. Total transaction volume by day
-- ---------------------------------------------------------------
SELECT
    DATE(timestamp)   AS txn_date,
    COUNT(*)          AS total_transactions,
    SUM(amount)       AS total_volume,
    AVG(amount)       AS avg_transaction_value
FROM transactions
GROUP BY DATE(timestamp)
ORDER BY txn_date DESC;


-- ---------------------------------------------------------------
-- 2. Transaction volume by month
-- ---------------------------------------------------------------
SELECT
    TO_CHAR(timestamp, 'YYYY-MM') AS month,
    COUNT(*)                       AS total_transactions,
    SUM(amount)                    AS total_volume
FROM transactions
GROUP BY TO_CHAR(timestamp, 'YYYY-MM')
ORDER BY month DESC;


-- ---------------------------------------------------------------
-- 3. Customer segmentation by total spend
--    High value: > 50,000 | Mid value: 10,000–50,000 | Low: < 10,000
-- ---------------------------------------------------------------
SELECT
    user_id,
    SUM(amount)  AS total_spend,
    COUNT(*)     AS total_transactions,
    CASE
        WHEN SUM(amount) > 50000  THEN 'High Value'
        WHEN SUM(amount) > 10000  THEN 'Mid Value'
        ELSE                           'Low Value'
    END          AS segment
FROM transactions
WHERE status = 'SUCCESS'
GROUP BY user_id
ORDER BY total_spend DESC;


-- ---------------------------------------------------------------
-- 4. Top 10 customers by transaction count
-- ---------------------------------------------------------------
SELECT
    user_id,
    COUNT(*)    AS total_transactions,
    SUM(amount) AS total_amount
FROM transactions
WHERE status = 'SUCCESS'
GROUP BY user_id
ORDER BY total_transactions DESC
LIMIT 10;


-- ---------------------------------------------------------------
-- 5. Dormant accounts — no activity in last 90 days
-- ---------------------------------------------------------------
SELECT
    user_id,
    MAX(timestamp) AS last_transaction_date,
    COUNT(*)       AS total_transactions
FROM transactions
GROUP BY user_id
HAVING MAX(timestamp) < NOW() - INTERVAL '90 days'
ORDER BY last_transaction_date ASC;


-- ---------------------------------------------------------------
-- 6. Failed transaction rate per user
-- ---------------------------------------------------------------
SELECT
    user_id,
    COUNT(*)                                                   AS total,
    SUM(CASE WHEN status = 'FAILED' THEN 1 ELSE 0 END)        AS failed,
    ROUND(
        SUM(CASE WHEN status = 'FAILED' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2
    )                                                          AS failure_rate_pct
FROM transactions
GROUP BY user_id
HAVING COUNT(*) >= 5
ORDER BY failure_rate_pct DESC
LIMIT 20;


-- ---------------------------------------------------------------
-- 7. Average transaction value by status
-- ---------------------------------------------------------------
SELECT
    status,
    COUNT(*)        AS count,
    ROUND(AVG(amount), 2) AS avg_amount,
    SUM(amount)     AS total_amount
FROM transactions
GROUP BY status;


-- ---------------------------------------------------------------
-- 8. Weekly transaction trend (last 12 weeks)
-- ---------------------------------------------------------------
SELECT
    DATE_TRUNC('week', timestamp) AS week_start,
    COUNT(*)                       AS transactions,
    SUM(amount)                    AS volume
FROM transactions
WHERE timestamp >= NOW() - INTERVAL '12 weeks'
GROUP BY DATE_TRUNC('week', timestamp)
ORDER BY week_start;


-- ---------------------------------------------------------------
-- 9. Largest single transactions
-- ---------------------------------------------------------------
SELECT
    transaction_id,
    user_id,
    amount,
    status,
    timestamp
FROM transactions
ORDER BY amount DESC
LIMIT 20;


-- ---------------------------------------------------------------
-- 10. New customers — first transaction in last 30 days
-- ---------------------------------------------------------------
SELECT
    user_id,
    MIN(timestamp) AS first_transaction,
    COUNT(*)       AS transactions_since_joining
FROM transactions
GROUP BY user_id
HAVING MIN(timestamp) >= NOW() - INTERVAL '30 days'
ORDER BY first_transaction DESC;


-- ---------------------------------------------------------------
-- 11. Customers at risk — high value but recent drop in activity
-- ---------------------------------------------------------------
SELECT
    user_id,
    SUM(amount)                                       AS lifetime_spend,
    MAX(timestamp)                                    AS last_active,
    COUNT(*)                                          AS total_transactions
FROM transactions
WHERE status = 'SUCCESS'
GROUP BY user_id
HAVING SUM(amount) > 20000
   AND MAX(timestamp) < NOW() - INTERVAL '30 days'
ORDER BY lifetime_spend DESC;


-- ---------------------------------------------------------------
-- 12. Hour-of-day transaction pattern
--     Useful for capacity planning and support staffing.
-- ---------------------------------------------------------------
SELECT
    EXTRACT(HOUR FROM timestamp) AS hour_of_day,
    COUNT(*)                      AS transaction_count,
    SUM(amount)                   AS volume
FROM transactions
GROUP BY EXTRACT(HOUR FROM timestamp)
ORDER BY hour_of_day;


-- ---------------------------------------------------------------
-- 13. Duplicate transaction check (data quality)
-- ---------------------------------------------------------------
SELECT
    transaction_id,
    COUNT(*) AS occurrences
FROM transactions
GROUP BY transaction_id
HAVING COUNT(*) > 1
ORDER BY occurrences DESC;


-- ---------------------------------------------------------------
-- 14. Pipeline data quality summary
-- ---------------------------------------------------------------
SELECT
    COUNT(*)                                               AS total_records,
    SUM(CASE WHEN amount IS NULL THEN 1 ELSE 0 END)       AS null_amounts,
    SUM(CASE WHEN user_id IS NULL THEN 1 ELSE 0 END)      AS null_users,
    SUM(CASE WHEN amount <= 0 THEN 1 ELSE 0 END)          AS invalid_amounts,
    SUM(CASE WHEN status NOT IN ('SUCCESS','FAILED','PENDING') THEN 1 ELSE 0 END) AS unknown_status
FROM transactions;


-- ---------------------------------------------------------------
-- 15. Executive summary report
--     Paste this output into management reporting.
-- ---------------------------------------------------------------
SELECT
    COUNT(DISTINCT user_id)                                             AS total_customers,
    COUNT(*)                                                            AS total_transactions,
    SUM(amount)                                                         AS total_volume,
    ROUND(AVG(amount), 2)                                              AS avg_transaction,
    SUM(CASE WHEN status = 'FAILED' THEN 1 ELSE 0 END)                AS total_failures,
    ROUND(
        SUM(CASE WHEN status = 'FAILED' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2
    )                                                                   AS failure_rate_pct,
    MIN(timestamp)                                                      AS data_from,
    MAX(timestamp)                                                      AS data_to
FROM transactions;
