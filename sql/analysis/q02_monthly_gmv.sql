-- Q02 · Monthly GMV, orders and AOV with growth
-- Question:  Is the business growing, and how fast?
-- Technique: LAG for month-over-month growth, AVG OVER a 3-row frame for a moving average
WITH m AS (
    SELECT
        purchase_month                         AS month,
        COUNT(*)                               AS orders,
        COUNT(DISTINCT customer_unique_id)     AS customers,
        SUM(gmv)                               AS gmv
    FROM fct_orders
    WHERE in_window AND is_valid
    GROUP BY purchase_month
)
SELECT
    month,
    orders,
    customers,
    ROUND(gmv, 2)                                                        AS gmv,
    ROUND(CAST(gmv / orders AS NUMERIC(18, 6)), 2)                                               AS aov,
    ROUND(CAST(100.0 * (gmv - LAG(gmv) OVER (ORDER BY month)) / LAG(gmv) OVER (ORDER BY month) AS NUMERIC(18, 6)), 1) AS gmv_mom_pct,
    ROUND(CAST(AVG(gmv) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS NUMERIC(18, 6)), 2) AS gmv_3m_avg
FROM m
ORDER BY month;
