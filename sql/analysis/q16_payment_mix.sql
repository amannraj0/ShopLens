-- Q16 · Payment methods and instalments
-- Question:  How do Brazilians pay, and do instalments go with bigger baskets?
-- Technique: GROUPING by a CASE bucket, share of total with a window
SELECT
    payment_type,
    CASE
        WHEN installments <= 1 THEN '1 (paid in full)'
        WHEN installments <= 3 THEN '2-3'
        WHEN installments <= 6 THEN '4-6'
        ELSE '7+'
    END                                                         AS installments,
    COUNT(*)                                                    AS orders,
    ROUND(CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS NUMERIC(18, 6)), 2)          AS orders_pct,
    ROUND(CAST(AVG(gmv) AS NUMERIC(18, 6)), 2)                         AS aov
FROM fct_orders
WHERE in_window AND is_valid AND payment_type IS NOT NULL
GROUP BY 1, 2
ORDER BY orders DESC;
