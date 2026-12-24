# SQL

All SQL is portable between **DuckDB** and **PostgreSQL 16**: the same files run on both, and CI checks
that every query returns identical rows on each engine.

| Layer | File | What it does |
|---|---|---|
| Raw | [`00_raw_schema.sql`](00_raw_schema.sql) | One typed table per Olist CSV; filled by each engine's own `COPY` in `shoplens/warehouse.py` |
| Staging | [`01_staging.sql`](01_staging.sql) | Cleaned views: real shopper id, validity, delivery and delay days, one review and one payment row per order |
| Marts | [`02_marts.sql`](02_marts.sql) | Star schema: `fct_orders`, `fct_order_items`, `dim_customers`, `dim_sellers` |
| RFM | [`03_rfm.sql`](03_rfm.sql) | `mart_rfm`: one row per shopper with R/F/M scores and a segment |

![Data model](../docs/img/schema.png)

## The 20 analysis queries

| File | Question | Technique |
|---|---|---|
| [`q01_kpis.sql`](analysis/q01_kpis.sql) | **Headline KPIs**. How big is the business, and how healthy are the basics? | conditional aggregation with FILTER, a CTE per grain |
| [`q02_monthly_gmv.sql`](analysis/q02_monthly_gmv.sql) | **Monthly GMV, orders and AOV with growth**. Is the business growing, and how fast? | LAG for month-over-month growth, AVG OVER a 3-row frame for a moving average |
| [`q03_new_vs_returning.sql`](analysis/q03_new_vs_returning.sql) | **New vs returning customers per month**. Is growth coming from new shoppers or from people coming back? | order_seq (ROW_NUMBER per shopper, built in fct_orders) to tell first orders from repeats |
| [`q04_cohort_retention.sql`](analysis/q04_cohort_retention.sql) | **Monthly cohort retention**. Of the people who first bought in a given month, what share came back in each later month? | cohort = month of first valid order (dim_customers); month offset from year*12+month arithmetic so it runs on DuckDB and PostgreSQL alike. Month 0 is always 100%. Only offsets that are fully observed are returned. |
| [`q05_repeat_timing.sql`](analysis/q05_repeat_timing.sql) | **How long until the second order?** When people do come back, how soon - and how many "repeats" are really a second checkout on the same day? | LAG over each shopper's orders, percentile_cont for the distribution |
| [`q06_rfm_grid.sql`](analysis/q06_rfm_grid.sql) | **RFM score grid**. How are shoppers spread across Recency and Monetary scores? | reads mart_rfm (NTILE(5) quintiles, built in sql/03_rfm.sql) |
| [`q07_rfm_segments.sql`](analysis/q07_rfm_segments.sql) | **RFM segment summary**. Who are our customers, and where is the money? | segment rules in sql/03_rfm.sql; share-of-total with SUM() OVER () |
| [`q08_clv_by_segment.sql`](analysis/q08_clv_by_segment.sql) | **Customer lifetime value by segment**. What is a customer in each segment worth over the next 12 months? | CTEs, LEAD to find each shopper's next order, a cross join of rates. |
| [`q09_order_funnel.sql`](analysis/q09_order_funnel.sql) | **Order lifecycle funnel**. Where do orders fall out between checkout and a happy, returning customer? | one pass of conditional counts, then UNION ALL into long form, LAG for step conversion |
| [`q10_delay_vs_review.sql`](analysis/q10_delay_vs_review.sql) | **Delivery delay vs review score**. How much does a late parcel cost us in customer happiness? | CASE bucketing on delay_days (delivered date minus promised date), ordered buckets |
| [`q11_late_first_order_retention.sql`](analysis/q11_late_first_order_retention.sql) | **Does a late first delivery stop people coming back?** Compare shoppers whose FIRST order arrived late with those whose first order was on time. | LEAD for the next order, cohort-controlled comparison |
| [`q12_delivery_by_state.sql`](analysis/q12_delivery_by_state.sql) | **Delivery performance by customer state**. Which regions wait longest, get the most late parcels, and review worst? | percentile_cont for the median, RANK() to order states, a GMV share window |
| [`q13_seller_scorecard.sql`](analysis/q13_seller_scorecard.sql) | **Seller performance scorecard**. Which sellers drive the business, and which ones hurt the customer experience? | per-seller CTE, RANK and NTILE(4) windows (seller_id breaks ties so every engine splits equal values the same way), a simple 0-100 composite score |
| [`q14_seller_pareto.sql`](analysis/q14_seller_pareto.sql) | **Seller Pareto (80/20) curve**. How concentrated is revenue among sellers? | running SUM() OVER (ORDER BY gmv DESC) for cumulative share, ROW_NUMBER for rank |
| [`q15_category_performance.sql`](analysis/q15_category_performance.sql) | **Category performance and growth**. Which categories are big, which are growing, and which disappoint customers? | FILTER to compare Jan-Aug 2018 with Jan-Aug 2017, DENSE_RANK on GMV |
| [`q16_payment_mix.sql`](analysis/q16_payment_mix.sql) | **Payment methods and instalments**. How do Brazilians pay, and do instalments go with bigger baskets? | GROUPING by a CASE bucket, share of total with a window |
| [`q17_basket_size.sql`](analysis/q17_basket_size.sql) | **Basket size**. How many items do people buy at once, and how often from several sellers? | CASE buckets, share-of-total window |
| [`q18_weekday_hour.sql`](analysis/q18_weekday_hour.sql) | **When do people shop?** Which weekday and hour carry the most orders (for campaign and support timing)? | EXTRACT(dow/hour), 0 = Sunday on both engines |
| [`q19_state_monthly.sql`](analysis/q19_state_monthly.sql) | **Monthly metrics by customer state**. Feeds the dashboard's state filter: the same KPIs for any one state. | two-level GROUP BY; sums and counts only, so the dashboard can re-add them for "All states" |
| [`q20_data_quality.sql`](analysis/q20_data_quality.sql) | **Data-quality checks**. Can we trust the numbers above? Each row is one check; failing_rows should be 0 unless the check is marked 'info' (a known, documented quirk of the source data). | UNION ALL of scalar checks |

## Portability rules followed

* Date differences use `CAST(a AS DATE) - CAST(b AS DATE)` and month offsets use `year*12 + month` arithmetic: no engine-specific `date_diff`/`age`.
* Every ratio and average is rounded as `ROUND(CAST(x AS NUMERIC(18, 6)), n)`. DuckDB divides in floating point and PostgreSQL in exact decimals, so rounding a tie such as `3.805` directly can differ by 0.01; the cast makes both engines round the same value.
* Every `NTILE` and `ROW_NUMBER` orders by a unique key last (`seller_id`, `customer_unique_id`), so tied rows land in the same bucket on both engines.
* No column aliases reused inside the same `SELECT`, no boolean averages, no integer division.
