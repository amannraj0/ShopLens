-- Q06 · RFM score grid
-- Question:  How are shoppers spread across Recency and Monetary scores?
-- Technique: reads mart_rfm (NTILE(5) quintiles, built in sql/03_rfm.sql)
SELECT
    r_score,
    m_score,
    COUNT(*)                         AS customers,
    ROUND(SUM(monetary), 2)          AS revenue,
    COUNT(*) FILTER (WHERE f_tier >= 2) AS repeat_customers
FROM mart_rfm
GROUP BY r_score, m_score
ORDER BY r_score DESC, m_score DESC;
