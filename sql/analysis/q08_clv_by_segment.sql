-- Q08 · Customer lifetime value by segment
-- Question:  What is a customer in each segment worth over the next 12 months?
-- Method:    12-month CLV = average order value x expected orders in the next year, where
--            expected orders = 1 (the order they already placed is excluded: this is
--            forward-looking) x the 12-month repeat probability. That probability is
--            measured, not assumed: the share of shoppers whose first order was in
--            Jan-Aug 2017 (so every one of them has 12 months of follow-up) who
--            ordered again within 365 days. Repeat buyers get the rate measured on
--            people who had already ordered twice.
-- Technique: CTEs, LEAD to find each shopper's next order, a cross join of rates.
WITH firsts AS (
    SELECT
        customer_unique_id,
        order_seq,
        purchased_at,
        LEAD(purchased_at) OVER (PARTITION BY customer_unique_id ORDER BY order_seq) AS next_at
    FROM fct_orders
    WHERE is_valid
),
rates AS (
    SELECT
        AVG(CASE WHEN order_seq = 1 AND next_at <= purchased_at + INTERVAL '365 days' THEN 1.0 ELSE 0.0 END)
            FILTER (WHERE order_seq = 1) AS p_repeat_after_1,
        AVG(CASE WHEN order_seq = 2 AND next_at <= purchased_at + INTERVAL '365 days' THEN 1.0 ELSE 0.0 END)
            FILTER (WHERE order_seq = 2) AS p_repeat_after_2
    FROM firsts
    WHERE purchased_at >= TIMESTAMP '2017-01-01' AND purchased_at < TIMESTAMP '2017-09-01'
),
seg AS (
    SELECT
        segment,
        COUNT(*)                                AS customers,
        SUM(monetary) / SUM(frequency)          AS aov,
        AVG(monetary)                           AS historical_value,
        AVG(CASE WHEN f_tier >= 2 THEN 1.0 ELSE 0.0 END) AS repeat_share
    FROM mart_rfm
    GROUP BY segment
)
SELECT
    s.segment,
    s.customers,
    ROUND(CAST(s.aov AS NUMERIC(18, 6)), 2)                                        AS aov,
    ROUND(CAST(s.historical_value AS NUMERIC(18, 6)), 2)                           AS historical_value,
    ROUND(CAST(100 * (s.repeat_share * r.p_repeat_after_2 + (1 - s.repeat_share) * r.p_repeat_after_1) AS NUMERIC(18, 6)), 2)
                                                                            AS p_order_next_12m_pct,
    ROUND(CAST(s.aov * (s.repeat_share * r.p_repeat_after_2 + (1 - s.repeat_share) * r.p_repeat_after_1) AS NUMERIC(18, 6)), 2)
                                                                            AS clv_next_12m,
    ROUND(CAST(s.customers * s.aov * (s.repeat_share * r.p_repeat_after_2 + (1 - s.repeat_share) * r.p_repeat_after_1) AS NUMERIC(18, 6)), 0)
                                                                            AS segment_value_next_12m
FROM seg s
CROSS JOIN rates r
ORDER BY clv_next_12m DESC;
