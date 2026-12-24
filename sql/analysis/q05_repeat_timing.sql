-- Q05 · How long until the second order?
-- Question:  When people do come back, how soon - and how many "repeats" are really
--            a second checkout on the same day?
-- Technique: LAG over each shopper's orders, percentile_cont for the distribution
WITH gaps AS (
    SELECT
        customer_unique_id,
        order_seq,
        CAST(purchased_at AS DATE)
          - CAST(LAG(purchased_at) OVER (PARTITION BY customer_unique_id ORDER BY order_seq) AS DATE) AS days_since_prev
    FROM fct_orders
    WHERE is_valid
),
second AS (
    SELECT days_since_prev FROM gaps WHERE order_seq = 2
)
SELECT
    COUNT(*)                                                                  AS second_orders,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE days_since_prev = 0)   / COUNT(*) AS NUMERIC(18, 6)), 1) AS same_day_pct,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE days_since_prev <= 30) / COUNT(*) AS NUMERIC(18, 6)), 1) AS within_30d_pct,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE days_since_prev <= 90) / COUNT(*) AS NUMERIC(18, 6)), 1) AS within_90d_pct,
    ROUND(CAST(percentile_cont(0.5) WITHIN GROUP (ORDER BY days_since_prev) AS NUMERIC(18, 6)), 0)  AS median_days,
    ROUND(CAST(percentile_cont(0.5) WITHIN GROUP (ORDER BY days_since_prev)
               FILTER (WHERE days_since_prev > 0) AS NUMERIC(18, 6)), 0)              AS median_days_excl_same_day,
    ROUND(CAST(percentile_cont(0.75) WITHIN GROUP (ORDER BY days_since_prev) AS NUMERIC(18, 6)), 0) AS p75_days
FROM second;
