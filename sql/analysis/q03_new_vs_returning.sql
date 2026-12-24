-- Q03 · New vs returning customers per month
-- Question:  Is growth coming from new shoppers or from people coming back?
-- Technique: order_seq (ROW_NUMBER per shopper, built in fct_orders) to tell first orders from repeats
SELECT
    purchase_month                                                       AS month,
    COUNT(DISTINCT customer_unique_id) FILTER (WHERE order_seq = 1)      AS new_customers,
    COUNT(DISTINCT customer_unique_id) FILTER (WHERE order_seq > 1)      AS returning_customers,
    ROUND(SUM(gmv) FILTER (WHERE order_seq = 1), 2)                      AS new_gmv,
    ROUND(SUM(gmv) FILTER (WHERE order_seq > 1), 2)                      AS returning_gmv,
    ROUND(CAST(100.0 * SUM(gmv) FILTER (WHERE order_seq > 1) / SUM(gmv) AS NUMERIC(18, 6)), 2)   AS returning_gmv_pct
FROM fct_orders
WHERE in_window AND is_valid
GROUP BY purchase_month
ORDER BY month;
