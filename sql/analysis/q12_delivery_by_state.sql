-- Q12 · Delivery performance by customer state
-- Question:  Which regions wait longest, get the most late parcels, and review worst?
-- Technique: percentile_cont for the median, RANK() to order states, a GMV share window
SELECT
    customer_state                                                          AS state,
    COUNT(*)                                                                AS orders,
    ROUND(SUM(gmv), 2)                                                      AS gmv,
    ROUND(CAST(100.0 * SUM(gmv) / SUM(SUM(gmv)) OVER () AS NUMERIC(18, 6)), 2)                      AS gmv_pct,
    ROUND(CAST(AVG(delivery_days) AS NUMERIC(18, 6)), 1)                           AS avg_delivery_days,
    ROUND(CAST(percentile_cont(0.5) WITHIN GROUP (ORDER BY delivery_days) AS NUMERIC(18, 6)), 0) AS median_delivery_days,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE is_late) / COUNT(*) FILTER (WHERE has_delivery) AS NUMERIC(18, 6)), 1) AS late_pct,
    ROUND(CAST(AVG(review_score) AS NUMERIC(18, 6)), 2)                            AS avg_review,
    RANK() OVER (ORDER BY AVG(delivery_days) DESC)                          AS slowest_rank
FROM fct_orders
WHERE in_window AND is_valid
GROUP BY customer_state
ORDER BY avg_delivery_days DESC;
