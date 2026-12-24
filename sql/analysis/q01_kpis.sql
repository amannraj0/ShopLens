-- Q01 · Headline KPIs
-- Question:  How big is the business, and how healthy are the basics?
-- Technique: conditional aggregation with FILTER, a CTE per grain
-- Scope:     orders placed Jan 2017 - Aug 2018; review and delivery averages use valid orders only
WITH w AS (
    SELECT * FROM fct_orders WHERE in_window
),
shoppers AS (
    SELECT * FROM dim_customers
    WHERE cohort_month BETWEEN (SELECT window_start FROM params) AND (SELECT window_end FROM params)
)
SELECT
    COUNT(*) FILTER (WHERE is_valid)                                         AS orders,
    COUNT(DISTINCT customer_unique_id) FILTER (WHERE is_valid)               AS customers,
    ROUND(SUM(gmv), 2)                                                       AS gmv,
    ROUND(CAST(SUM(gmv) / COUNT(*) FILTER (WHERE is_valid) AS NUMERIC(18, 6)), 2)                    AS aov,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE NOT is_valid) / COUNT(*) AS NUMERIC(18, 6)), 2)        AS cancel_rate_pct,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE is_late) / COUNT(*) FILTER (WHERE has_delivery) AS NUMERIC(18, 6)), 2) AS late_rate_pct,
    ROUND(CAST(AVG(delivery_days) FILTER (WHERE is_valid) AS NUMERIC(18, 6)), 1)   AS avg_delivery_days,
    ROUND(CAST(AVG(review_score) FILTER (WHERE is_valid) AS NUMERIC(18, 6)), 2)    AS avg_review,
    (SELECT ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE orders > 1) / COUNT(*) AS NUMERIC(18, 6)), 2) FROM shoppers) AS repeat_customer_pct
FROM w;
