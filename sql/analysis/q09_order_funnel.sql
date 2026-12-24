-- Q09 · Order lifecycle funnel
-- Question:  Where do orders fall out between checkout and a happy, returning customer?
-- Note:      Olist publishes no web sessions, so this is the post-checkout funnel:
--            placed -> approved -> handed to carrier -> delivered -> on time -> rated 4-5 -> bought again.
-- Technique: one pass of conditional counts, then UNION ALL into long form, LAG for step conversion
WITH c AS (
    SELECT
        COUNT(*)                                                         AS placed,
        COUNT(*) FILTER (WHERE approved_at IS NOT NULL AND is_valid)     AS approved,
        COUNT(*) FILTER (WHERE shipped_at  IS NOT NULL AND is_valid)     AS shipped,
        COUNT(*) FILTER (WHERE has_delivery)                             AS delivered,
        COUNT(*) FILTER (WHERE has_delivery AND NOT is_late)             AS on_time,
        COUNT(*) FILTER (WHERE has_delivery AND NOT is_late AND review_score >= 4) AS rated_4_5,
        COUNT(*) FILTER (WHERE has_delivery AND NOT is_late AND review_score >= 4
                         AND o.order_seq < d.orders)                     AS ordered_again
    FROM fct_orders o
    LEFT JOIN dim_customers d USING (customer_unique_id)
    WHERE o.in_window
),
steps AS (
    SELECT 1 AS step, 'Placed' AS stage, placed AS orders FROM c
    UNION ALL SELECT 2, 'Payment approved', approved FROM c
    UNION ALL SELECT 3, 'Handed to carrier', shipped FROM c
    UNION ALL SELECT 4, 'Delivered', delivered FROM c
    UNION ALL SELECT 5, 'Delivered on time', on_time FROM c
    UNION ALL SELECT 6, 'Rated 4-5 stars', rated_4_5 FROM c
    UNION ALL SELECT 7, 'Customer ordered again', ordered_again FROM c
)
SELECT
    step,
    stage,
    orders,
    ROUND(CAST(100.0 * orders / FIRST_VALUE(orders) OVER (ORDER BY step) AS NUMERIC(18, 6)), 2)   AS pct_of_placed,
    ROUND(CAST(100.0 * orders / LAG(orders) OVER (ORDER BY step) AS NUMERIC(18, 6)), 2)           AS pct_of_previous
FROM steps
ORDER BY step;
