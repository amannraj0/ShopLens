-- Q15 · Category performance and growth
-- Question:  Which categories are big, which are growing, and which disappoint customers?
-- Technique: FILTER to compare Jan-Aug 2018 with Jan-Aug 2017, DENSE_RANK on GMV
WITH c AS (
    SELECT
        category,
        COUNT(DISTINCT order_id)                                                    AS orders,
        SUM(price + freight_value)                                                  AS gmv,
        SUM(price + freight_value) FILTER (WHERE purchased_at >= TIMESTAMP '2017-01-01' AND purchased_at < TIMESTAMP '2017-09-01') AS gmv_2017_jan_aug,
        SUM(price + freight_value) FILTER (WHERE purchased_at >= TIMESTAMP '2018-01-01' AND purchased_at < TIMESTAMP '2018-09-01') AS gmv_2018_jan_aug,
        AVG(review_score)                                                           AS avg_review,
        AVG(CASE WHEN is_late THEN 1.0 ELSE 0.0 END)                                AS late_rate
    FROM fct_order_items
    WHERE in_window AND is_valid
    GROUP BY category
)
SELECT
    category,
    DENSE_RANK() OVER (ORDER BY gmv DESC)                                        AS gmv_rank,
    orders,
    ROUND(CAST(gmv AS NUMERIC(18, 6)), 2)                                               AS gmv,
    ROUND(CAST(100 * gmv / SUM(gmv) OVER () AS NUMERIC(18, 6)), 2)                      AS gmv_pct,
    ROUND(CAST(100 * (gmv_2018_jan_aug - gmv_2017_jan_aug) / NULLIF(gmv_2017_jan_aug, 0) AS NUMERIC(18, 6)), 1) AS yoy_growth_pct,
    ROUND(CAST(avg_review AS NUMERIC(18, 6)), 2)                                        AS avg_review,
    ROUND(CAST(100 * late_rate AS NUMERIC(18, 6)), 1)                                   AS late_pct
FROM c
ORDER BY gmv DESC;
