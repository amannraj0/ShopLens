-- Q13 · Seller performance scorecard
-- Question:  Which sellers drive the business, and which ones hurt the customer experience?
-- Scope:     sellers with at least 30 orders in the window (enough to judge them fairly)
-- Technique: per-seller CTE, RANK and NTILE(4) windows (seller_id breaks ties so every
--            engine splits equal values the same way), a simple 0-100 composite score
WITH s AS (
    SELECT
        i.seller_id,
        COUNT(DISTINCT i.order_id)                                         AS orders,
        SUM(i.price + i.freight_value)                                     AS gmv,
        AVG(i.review_score)                                                AS avg_review,
        AVG(CASE WHEN i.is_late THEN 1.0 ELSE 0.0 END)                     AS late_rate,
        AVG(i.delivery_days)                                               AS avg_delivery_days
    FROM fct_order_items i
    WHERE i.in_window AND i.is_valid
    GROUP BY i.seller_id
    HAVING COUNT(DISTINCT i.order_id) >= 30
),
ranked AS (
    SELECT
        s.*,
        RANK()   OVER (ORDER BY gmv DESC)                       AS gmv_rank,
        NTILE(4) OVER (ORDER BY avg_review, seller_id)           AS review_quartile,      -- 4 = best
        NTILE(4) OVER (ORDER BY late_rate DESC, seller_id)       AS punctuality_quartile  -- 4 = fewest late
    FROM s
)
SELECT
    r.seller_id,
    d.seller_state,
    r.orders,
    ROUND(CAST(r.gmv AS NUMERIC(18, 6)), 2)                     AS gmv,
    r.gmv_rank,
    ROUND(CAST(r.avg_review AS NUMERIC(18, 6)), 2)              AS avg_review,
    ROUND(CAST(100 * r.late_rate AS NUMERIC(18, 6)), 1)         AS late_pct,
    ROUND(CAST(r.avg_delivery_days AS NUMERIC(18, 6)), 1)       AS avg_delivery_days,
    -- 50% review quality, 30% punctuality, 20% scale (all as quartiles 1-4, scaled to 0-100)
    ROUND(CAST(100 * (0.5 * (r.review_quartile - 1) + 0.3 * (r.punctuality_quartile - 1)
          + 0.2 * (NTILE(4) OVER (ORDER BY r.gmv, r.seller_id) - 1)) / 3 AS NUMERIC(18, 6)), 0) AS score,
    CASE
        WHEN r.review_quartile = 1 AND r.gmv_rank <= 100 THEN 'Fix first: big seller, poor reviews'
        WHEN r.review_quartile >= 3 AND r.punctuality_quartile >= 3 THEN 'Star'
        WHEN r.punctuality_quartile = 1 THEN 'Ships late'
        ELSE 'Steady'
    END                                                  AS flag
FROM ranked r
JOIN dim_sellers d USING (seller_id)
ORDER BY r.gmv DESC;
