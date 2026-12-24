-- Q19 · Monthly metrics by customer state
-- Question:  Feeds the dashboard's state filter: the same KPIs for any one state.
-- Technique: two-level GROUP BY; sums and counts only, so the dashboard can re-add them for "All states"
SELECT
    purchase_month                                   AS month,
    customer_state                                   AS state,
    COUNT(*)                                         AS orders,
    COUNT(DISTINCT customer_unique_id)               AS customers,
    COUNT(*) FILTER (WHERE order_seq = 1)            AS first_orders,
    ROUND(SUM(gmv), 2)                               AS gmv,
    COUNT(*) FILTER (WHERE has_delivery)             AS delivered,
    COUNT(*) FILTER (WHERE is_late)                  AS late,
    SUM(delivery_days)                               AS delivery_days_sum,
    COUNT(review_score)                              AS reviews,
    SUM(review_score)                                AS review_score_sum
FROM fct_orders
WHERE in_window AND is_valid
GROUP BY 1, 2
ORDER BY 1, 2;
