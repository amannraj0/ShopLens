-- Q04 · Monthly cohort retention
-- Question:  Of the people who first bought in a given month, what share came back in each later month?
-- Technique: cohort = month of first valid order (dim_customers); month offset from
--            year*12+month arithmetic so it runs on DuckDB and PostgreSQL alike.
--            Month 0 is always 100%. Only offsets that are fully observed are returned.
WITH activity AS (
    SELECT DISTINCT
        c.cohort_month,
        o.customer_unique_id,
        CAST((EXTRACT(YEAR FROM o.purchase_month) * 12 + EXTRACT(MONTH FROM o.purchase_month))
           - (EXTRACT(YEAR FROM c.cohort_month)   * 12 + EXTRACT(MONTH FROM c.cohort_month)) AS INTEGER) AS month_number
    FROM fct_orders o
    JOIN dim_customers c USING (customer_unique_id)
    WHERE o.is_valid
      AND c.cohort_month BETWEEN (SELECT window_start FROM params) AND (SELECT window_end FROM params)
      AND CAST(o.purchased_at AS DATE) <= (SELECT window_end FROM params)
),
sizes AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM dim_customers
    WHERE cohort_month BETWEEN (SELECT window_start FROM params) AND (SELECT window_end FROM params)
    GROUP BY cohort_month
)
SELECT
    a.cohort_month,
    s.cohort_size,
    a.month_number,
    COUNT(*)                                          AS active_customers,
    ROUND(CAST(100.0 * COUNT(*) / s.cohort_size AS NUMERIC(18, 6)), 2)        AS retention_pct
FROM activity a
JOIN sizes s USING (cohort_month)
GROUP BY a.cohort_month, s.cohort_size, a.month_number
ORDER BY a.cohort_month, a.month_number;
