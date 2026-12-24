-- 01_staging.sql
-- Cleaned, one-row-per-thing views over the raw tables.
-- Every cleaning decision is written down here, next to the code that makes it.

-- The analysis window. Olist's data starts in Sep 2016 and ends in Oct 2018,
-- but Sep-Dec 2016 has only 329 orders and Sep-Oct 2018 only 20, so trends,
-- cohorts and KPIs use Jan 2017 - Aug 2018 (20 full months). Earlier orders
-- still count when deciding whether someone is a first-time or repeat buyer.
DROP TABLE IF EXISTS params CASCADE;
CREATE TABLE params AS
SELECT DATE '2017-01-01' AS window_start,
       DATE '2018-08-31' AS window_end,
       DATE '2018-09-01' AS snapshot_date;   -- "today" for recency in RFM

-- Orders, with the person behind them. Olist issues a new customer_id for every
-- order; customer_unique_id is the actual shopper, so that is what retention uses.
CREATE OR REPLACE VIEW stg_orders AS
SELECT
    o.order_id,
    c.customer_unique_id,
    c.customer_state,
    o.order_status,
    o.order_purchase_timestamp                         AS purchased_at,
    o.order_approved_at                                AS approved_at,
    o.order_delivered_carrier_date                     AS shipped_at,
    o.order_delivered_customer_date                    AS delivered_at,
    o.order_estimated_delivery_date                    AS estimated_at,
    CAST(date_trunc('month', o.order_purchase_timestamp) AS DATE) AS purchase_month,
    -- canceled / unavailable orders never turned into a sale
    o.order_status NOT IN ('canceled', 'unavailable')   AS is_valid,
    -- 8 orders are marked delivered but have no delivery date; they are kept as
    -- sales but left out of every delivery-time statistic
    o.order_status = 'delivered'
        AND o.order_delivered_customer_date IS NOT NULL AS has_delivery,
    CAST(o.order_delivered_customer_date AS DATE)
        - CAST(o.order_purchase_timestamp AS DATE)      AS delivery_days,
    -- positive = arrived after the date promised at checkout
    CAST(o.order_delivered_customer_date AS DATE)
        - CAST(o.order_estimated_delivery_date AS DATE) AS delay_days
FROM raw_orders o
JOIN raw_customers c ON c.customer_id = o.customer_id;

-- Items, with an English category. 610 products have no category; they are
-- labelled 'unknown' rather than dropped so GMV still adds up. Two Portuguese
-- categories are missing from Olist's translation file and are mapped here.
CREATE OR REPLACE VIEW stg_order_items AS
SELECT
    i.order_id,
    i.order_item_id,
    i.product_id,
    i.seller_id,
    COALESCE(
        t.product_category_name_english,
        CASE p.product_category_name
            WHEN 'pc_gamer' THEN 'gaming_pcs'
            WHEN 'portateis_cozinha_e_preparadores_de_alimentos' THEN 'portable_kitchen_appliances'
        END,
        'unknown') AS category,
    i.price,
    i.freight_value
FROM raw_order_items i
LEFT JOIN raw_products p             ON p.product_id = i.product_id
LEFT JOIN raw_category_translation t ON t.product_category_name = p.product_category_name;

-- One review per order. 547 orders have two or more reviews (the customer
-- edited it); the most recent answer wins.
CREATE OR REPLACE VIEW stg_reviews AS
SELECT order_id, review_score, has_comment
FROM (
    SELECT
        order_id,
        review_score,
        review_comment_message IS NOT NULL AND length(trim(review_comment_message)) > 0 AS has_comment,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY review_answer_timestamp DESC, review_creation_date DESC, review_id
        ) AS rn
    FROM raw_order_reviews
) r
WHERE rn = 1;

-- One payment row per order: total paid, the method that paid the most, and
-- the largest instalment count.
CREATE OR REPLACE VIEW stg_payments AS
SELECT order_id, payment_value, payment_type, installments
FROM (
    SELECT
        order_id,
        SUM(payment_value) OVER (PARTITION BY order_id)        AS payment_value,
        payment_type,
        MAX(payment_installments) OVER (PARTITION BY order_id) AS installments,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY payment_value DESC, payment_sequential
        ) AS rn
    FROM raw_order_payments
) p
WHERE rn = 1;
