-- Q17 · Basket size
-- Question:  How many items do people buy at once, and how often from several sellers?
-- Technique: CASE buckets, share-of-total window
SELECT
    CASE WHEN items >= 4 THEN '4+' ELSE CAST(items AS VARCHAR) END   AS items_in_order,
    COUNT(*)                                                         AS orders,
    ROUND(CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS NUMERIC(18, 6)), 2)               AS orders_pct,
    ROUND(CAST(AVG(gmv) AS NUMERIC(18, 6)), 2)                              AS aov,
    ROUND(CAST(100.0 * COUNT(*) FILTER (WHERE sellers > 1) / COUNT(*) AS NUMERIC(18, 6)), 2) AS multi_seller_pct
FROM fct_orders
WHERE in_window AND is_valid AND items > 0
GROUP BY 1
ORDER BY 1;
