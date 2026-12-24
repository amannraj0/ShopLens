-- Q14 · Seller Pareto (80/20) curve
-- Question:  How concentrated is revenue among sellers?
-- Technique: running SUM() OVER (ORDER BY gmv DESC) for cumulative share, ROW_NUMBER for rank
WITH s AS (
    SELECT seller_id, SUM(price + freight_value) AS gmv
    FROM fct_order_items
    WHERE in_window AND is_valid
    GROUP BY seller_id
),
c AS (
    SELECT
        seller_id,
        gmv,
        ROW_NUMBER() OVER (ORDER BY gmv DESC, seller_id)                        AS seller_rank,
        COUNT(*) OVER ()                                                        AS sellers,
        SUM(gmv) OVER (ORDER BY gmv DESC, seller_id ROWS UNBOUNDED PRECEDING)   AS cum_gmv,
        SUM(gmv) OVER ()                                                        AS total_gmv
    FROM s
)
SELECT
    seller_rank,
    sellers,
    ROUND(CAST(100.0 * seller_rank / sellers AS NUMERIC(18, 6)), 2)              AS sellers_pct,
    ROUND(CAST(100 * cum_gmv / total_gmv AS NUMERIC(18, 6)), 2) AS cum_gmv_pct
FROM c
ORDER BY seller_rank;
