-- 00_raw_schema.sql
-- Raw tables, one per Olist CSV, typed but otherwise untouched.
-- Portable: runs unchanged on DuckDB and PostgreSQL. The loader
-- (shoplens/warehouse.py) fills them with each engine's own COPY.
-- The geolocation CSV is not loaded: every regional question here is
-- answered at state level, which customers and sellers already carry.

DROP TABLE IF EXISTS raw_orders CASCADE;
CREATE TABLE raw_orders (
    order_id                       VARCHAR PRIMARY KEY,
    customer_id                    VARCHAR NOT NULL,
    order_status                   VARCHAR NOT NULL,
    order_purchase_timestamp       TIMESTAMP NOT NULL,
    order_approved_at              TIMESTAMP,
    order_delivered_carrier_date   TIMESTAMP,
    order_delivered_customer_date  TIMESTAMP,
    order_estimated_delivery_date  TIMESTAMP
);

DROP TABLE IF EXISTS raw_order_items CASCADE;
CREATE TABLE raw_order_items (
    order_id             VARCHAR NOT NULL,
    order_item_id        INTEGER NOT NULL,
    product_id           VARCHAR NOT NULL,
    seller_id            VARCHAR NOT NULL,
    shipping_limit_date  TIMESTAMP,
    price                NUMERIC(10, 2) NOT NULL,
    freight_value        NUMERIC(10, 2) NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);

DROP TABLE IF EXISTS raw_order_payments CASCADE;
CREATE TABLE raw_order_payments (
    order_id              VARCHAR NOT NULL,
    payment_sequential    INTEGER NOT NULL,
    payment_type          VARCHAR NOT NULL,
    payment_installments  INTEGER NOT NULL,
    payment_value         NUMERIC(10, 2) NOT NULL
);

DROP TABLE IF EXISTS raw_order_reviews CASCADE;
CREATE TABLE raw_order_reviews (
    review_id                VARCHAR NOT NULL,
    order_id                 VARCHAR NOT NULL,
    review_score             INTEGER NOT NULL,
    review_comment_title     VARCHAR,
    review_comment_message   VARCHAR,
    review_creation_date     TIMESTAMP,
    review_answer_timestamp  TIMESTAMP
);

DROP TABLE IF EXISTS raw_customers CASCADE;
CREATE TABLE raw_customers (
    customer_id               VARCHAR PRIMARY KEY,
    customer_unique_id        VARCHAR NOT NULL,
    customer_zip_code_prefix  VARCHAR,
    customer_city             VARCHAR,
    customer_state            VARCHAR(2)
);

DROP TABLE IF EXISTS raw_sellers CASCADE;
CREATE TABLE raw_sellers (
    seller_id               VARCHAR PRIMARY KEY,
    seller_zip_code_prefix  VARCHAR,
    seller_city             VARCHAR,
    seller_state            VARCHAR(2)
);

DROP TABLE IF EXISTS raw_products CASCADE;
CREATE TABLE raw_products (
    product_id                  VARCHAR PRIMARY KEY,
    product_category_name       VARCHAR,
    product_name_lenght         INTEGER,
    product_description_lenght  INTEGER,
    product_photos_qty          INTEGER,
    product_weight_g            INTEGER,
    product_length_cm           INTEGER,
    product_height_cm           INTEGER,
    product_width_cm            INTEGER
);

DROP TABLE IF EXISTS raw_category_translation CASCADE;
CREATE TABLE raw_category_translation (
    product_category_name          VARCHAR PRIMARY KEY,
    product_category_name_english  VARCHAR NOT NULL
);
