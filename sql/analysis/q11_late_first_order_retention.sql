-- Q11 · Does a late first delivery stop people coming back?
-- Question:  Compare shoppers whose FIRST order arrived late with those whose first order was on time.
-- Design:    first orders placed Jan 2017 - Feb 2018, so everyone has at least 6 months to return;
--            "came back" = a second valid order within 180 days of the first.
-- Technique: LEAD for the next order, cohort-controlled comparison
WITH o AS (
    SELECT
        customer_unique_id,
        order_seq,
        purchased_at,
        is_late,
        has_delivery,
        review_score,
        LEAD(purchased_at) OVER (PARTITION BY customer_unique_id ORDER BY order_seq) AS next_at
    FROM fct_orders
    WHERE is_valid
)
SELECT
    CASE WHEN is_late THEN 'First order late' ELSE 'First order on time' END AS first_delivery,
    COUNT(*)                                                                  AS customers,
    ROUND(CAST(AVG(review_score) AS NUMERIC(18, 6)), 2)                              AS avg_first_review,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE next_at <= purchased_at + INTERVAL '180 days') / COUNT(*) AS NUMERIC(18, 6)), 2) AS came_back_180d_pct
FROM o
WHERE order_seq = 1
  AND has_delivery
  AND purchased_at >= TIMESTAMP '2017-01-01'
  AND purchased_at <  TIMESTAMP '2018-03-01'
GROUP BY 1
ORDER BY 1;
