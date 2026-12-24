-- 03_rfm.sql
-- One row per shopper with Recency, Frequency and Monetary scores and a segment.
--
-- Why frequency is not a quintile: 97% of Olist shoppers ordered exactly once,
-- so NTILE(5) on order count would split identical values at random. Frequency
-- is therefore a tier (1 order, 2 orders, 3+ orders); Recency and Monetary are
-- true quintiles (NTILE(5), 5 = best).
--
-- Snapshot: 2018-09-01, the day after the analysis window. Orders after it are ignored.

DROP TABLE IF EXISTS mart_rfm CASCADE;
CREATE TABLE mart_rfm AS
WITH base AS (
    SELECT
        customer_unique_id,
        MAX(CASE WHEN order_seq = 1 THEN customer_state END)          AS customer_state,
        (SELECT snapshot_date FROM params) - CAST(MAX(purchased_at) AS DATE) AS recency_days,
        COUNT(*)                                                      AS frequency,
        SUM(gmv)                                                      AS monetary
    FROM fct_orders
    WHERE is_valid
      AND CAST(purchased_at AS DATE) < (SELECT snapshot_date FROM params)
    GROUP BY customer_unique_id
),
scored AS (
    SELECT
        b.*,
        NTILE(5) OVER (ORDER BY recency_days DESC, customer_unique_id) AS r_score,
        CASE WHEN frequency = 1 THEN 1 WHEN frequency = 2 THEN 2 ELSE 3 END AS f_tier,
        NTILE(5) OVER (ORDER BY monetary, customer_unique_id)          AS m_score
    FROM base b
)
SELECT
    s.*,
    CASE
        WHEN f_tier >= 2 AND r_score >= 4             THEN 'Champions'
        WHEN f_tier >= 2 AND r_score = 3              THEN 'Loyal'
        WHEN r_score <= 2 AND (f_tier >= 2 OR m_score = 5) THEN 'At risk'
        WHEN r_score >= 4 AND m_score >= 4            THEN 'Promising'
        WHEN r_score >= 4                             THEN 'New'
        WHEN r_score = 3                              THEN 'Need attention'
        WHEN r_score = 2                              THEN 'Hibernating'
        ELSE 'Lost'
    END AS segment
FROM scored s;
