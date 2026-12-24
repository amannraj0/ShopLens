-- Q10 · Delivery delay vs review score
-- Question:  How much does a late parcel cost us in customer happiness?
-- Technique: CASE bucketing on delay_days (delivered date minus promised date), ordered buckets
WITH b AS (
    SELECT
        CASE
            WHEN delay_days <= -15 THEN 1
            WHEN delay_days <= -8  THEN 2
            WHEN delay_days <= -1  THEN 3
            WHEN delay_days = 0    THEN 4
            WHEN delay_days <= 3   THEN 5
            WHEN delay_days <= 7   THEN 6
            WHEN delay_days <= 14  THEN 7
            ELSE 8
        END AS bucket_order,
        review_score
    FROM fct_orders
    WHERE in_window AND has_delivery AND review_score IS NOT NULL
)
SELECT
    bucket_order,
    CASE bucket_order
        WHEN 1 THEN '15+ days early'  WHEN 2 THEN '8-14 days early' WHEN 3 THEN '1-7 days early'
        WHEN 4 THEN 'On the promised day' WHEN 5 THEN '1-3 days late' WHEN 6 THEN '4-7 days late'
        WHEN 7 THEN '8-14 days late'  ELSE '15+ days late'
    END                                                                AS delivery,
    COUNT(*)                                                           AS orders,
    ROUND(CAST(AVG(review_score) AS NUMERIC(18, 6)), 2)                       AS avg_review,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE review_score = 1) / COUNT(*) AS NUMERIC(18, 6)), 1) AS one_star_pct,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE review_score = 5) / COUNT(*) AS NUMERIC(18, 6)), 1) AS five_star_pct
FROM b
GROUP BY bucket_order
ORDER BY bucket_order;
