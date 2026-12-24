-- Q18 · When do people shop?
-- Question:  Which weekday and hour carry the most orders (for campaign and support timing)?
-- Technique: EXTRACT(dow/hour), 0 = Sunday on both engines
SELECT
    CAST(EXTRACT(DOW FROM purchased_at) AS INTEGER)  AS weekday,
    CAST(EXTRACT(HOUR FROM purchased_at) AS INTEGER) AS hour,
    COUNT(*)                                         AS orders
FROM fct_orders
WHERE in_window AND is_valid
GROUP BY 1, 2
ORDER BY 1, 2;
