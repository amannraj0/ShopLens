-- Q20 · Data-quality checks
-- Question:  Can we trust the numbers above? Each row is one check; failing_rows should be 0
--            unless the check is marked 'info' (a known, documented quirk of the source data).
-- Technique: UNION ALL of scalar checks
SELECT 'orders without a customer'           AS check_name, 'error' AS severity,
       (SELECT COUNT(*) FROM raw_orders o LEFT JOIN raw_customers c USING (customer_id) WHERE c.customer_id IS NULL) AS failing_rows
UNION ALL
SELECT 'items pointing at a missing order', 'error',
       (SELECT COUNT(*) FROM raw_order_items i LEFT JOIN raw_orders o USING (order_id) WHERE o.order_id IS NULL)
UNION ALL
SELECT 'items pointing at a missing seller', 'error',
       (SELECT COUNT(*) FROM raw_order_items i LEFT JOIN raw_sellers s USING (seller_id) WHERE s.seller_id IS NULL)
UNION ALL
SELECT 'fct_orders row count differs from raw', 'error',
       (SELECT ABS((SELECT COUNT(*) FROM fct_orders) - (SELECT COUNT(*) FROM raw_orders)))
UNION ALL
SELECT 'more than one review row per order in stg_reviews', 'error',
       (SELECT COUNT(*) FROM (SELECT order_id FROM stg_reviews GROUP BY order_id HAVING COUNT(*) > 1) d)
UNION ALL
SELECT 'negative prices or freight', 'error',
       (SELECT COUNT(*) FROM raw_order_items WHERE price < 0 OR freight_value < 0)
UNION ALL
SELECT 'delivered before purchase', 'error',
       (SELECT COUNT(*) FROM fct_orders WHERE delivery_days < 0)
UNION ALL
SELECT 'payments differ from GMV by more than R$1 (valid orders)', 'info',
       (SELECT COUNT(*) FROM fct_orders WHERE is_valid AND ABS(COALESCE(payment_value, 0) - gmv) > 1)
UNION ALL
SELECT 'delivered orders with no delivery date', 'info',
       (SELECT COUNT(*) FROM raw_orders WHERE order_status = 'delivered' AND order_delivered_customer_date IS NULL)
UNION ALL
SELECT 'valid orders with no items', 'info',
       (SELECT COUNT(*) FROM fct_orders WHERE is_valid AND items = 0)
UNION ALL
SELECT 'orders with no review', 'info',
       (SELECT COUNT(*) FROM fct_orders WHERE review_score IS NULL);
