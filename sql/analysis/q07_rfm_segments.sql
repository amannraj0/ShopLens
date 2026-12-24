-- Q07 · RFM segment summary
-- Question:  Who are our customers, and where is the money?
-- Technique: segment rules in sql/03_rfm.sql; share-of-total with SUM() OVER ()
SELECT
    segment,
    COUNT(*)                                                         AS customers,
    ROUND(CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS NUMERIC(18, 6)), 2)               AS customers_pct,
    ROUND(SUM(monetary), 2)                                          AS revenue,
    ROUND(CAST(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER () AS NUMERIC(18, 6)), 2)     AS revenue_pct,
    ROUND(CAST(AVG(recency_days) AS NUMERIC(18, 6)), 0)                     AS avg_recency_days,
    ROUND(CAST(AVG(frequency) AS NUMERIC(18, 6)), 2)                        AS avg_orders,
    ROUND(CAST(AVG(monetary) AS NUMERIC(18, 6)), 2)                         AS avg_revenue
FROM mart_rfm
GROUP BY segment
ORDER BY revenue DESC;
