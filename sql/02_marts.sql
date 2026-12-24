-- 02_marts.sql
-- The star schema every analysis query reads from:
--   fct_orders  (one row per order)      fct_order_items (one row per item)
--   dim_customers (one row per shopper)  dim_sellers     (one row per seller)
-- Materialised as tables so the 19 analysis queries stay fast on both engines.

-- GMV = item price + freight, the amount the customer paid for the goods and
-- delivery. Canceled and unavailable orders are excluded from GMV.
DROP TABLE IF EXISTS fct_orders CASCADE;
CREATE TABLE fct_orders AS
WITH items AS (
    SELECT order_id,
           COUNT(*)            AS items,
           COUNT(DISTINCT seller_id) AS sellers,
           SUM(price)          AS items_value,
           SUM(freight_value)  AS freight_value
    FROM stg_order_items
    GROUP BY order_id
)
SELECT
    o.order_id,
    o.customer_unique_id,
    o.customer_state,
    o.order_status,
    o.purchased_at,
    o.approved_at,
    o.shipped_at,
    o.delivered_at,
    o.estimated_at,
    o.purchase_month,
    o.is_valid,
    o.has_delivery,
    CASE WHEN o.has_delivery THEN o.delivery_days END                    AS delivery_days,
    CASE WHEN o.has_delivery THEN o.delay_days END                       AS delay_days,
    CASE WHEN o.has_delivery THEN o.delay_days > 0 END                   AS is_late,
    COALESCE(i.items, 0)                                                 AS items,
    COALESCE(i.sellers, 0)                                               AS sellers,
    COALESCE(i.items_value, 0)                                           AS items_value,
    COALESCE(i.freight_value, 0)                                         AS freight_value,
    CASE WHEN o.is_valid THEN COALESCE(i.items_value, 0) + COALESCE(i.freight_value, 0) ELSE 0 END AS gmv,
    p.payment_value,
    p.payment_type,
    p.installments,
    r.review_score,
    r.has_comment,
    -- 1 = this shopper's first valid order, 2 = second, ...  NULL for invalid orders
    CASE WHEN o.is_valid THEN
        ROW_NUMBER() OVER (
            PARTITION BY o.customer_unique_id, o.is_valid
            ORDER BY o.purchased_at, o.order_id
        )
    END AS order_seq,
    o.purchased_at >= (SELECT window_start FROM params)
        AND CAST(o.purchased_at AS DATE) <= (SELECT window_end FROM params) AS in_window
FROM stg_orders o
LEFT JOIN items        i ON i.order_id = o.order_id
LEFT JOIN stg_payments p ON p.order_id = o.order_id
LEFT JOIN stg_reviews  r ON r.order_id = o.order_id;

DROP TABLE IF EXISTS fct_order_items CASCADE;
CREATE TABLE fct_order_items AS
SELECT
    i.order_id,
    i.order_item_id,
    i.product_id,
    i.seller_id,
    i.category,
    i.price,
    i.freight_value,
    o.customer_unique_id,
    o.customer_state,
    o.purchase_month,
    o.purchased_at,
    o.is_valid,
    o.in_window,
    o.is_late,
    o.delivery_days,
    o.review_score
FROM stg_order_items i
JOIN fct_orders o ON o.order_id = i.order_id;

-- A shopper's cohort is the month of their first valid order.
DROP TABLE IF EXISTS dim_customers CASCADE;
CREATE TABLE dim_customers AS
SELECT
    customer_unique_id,
    MAX(CASE WHEN order_seq = 1 THEN customer_state END)  AS customer_state,
    MIN(purchased_at)                                     AS first_order_at,
    CAST(date_trunc('month', MIN(purchased_at)) AS DATE)  AS cohort_month,
    MAX(purchased_at)                                     AS last_order_at,
    COUNT(*)                                              AS orders,
    SUM(gmv)                                              AS revenue
FROM fct_orders
WHERE is_valid
GROUP BY customer_unique_id;

DROP TABLE IF EXISTS dim_sellers CASCADE;
CREATE TABLE dim_sellers AS
SELECT seller_id, seller_city, seller_state
FROM raw_sellers;
