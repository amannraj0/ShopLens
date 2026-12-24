# ShopLens: where an e-commerce marketplace loses its customers

[![CI](https://github.com/amannraj0/ShopLens/actions/workflows/ci.yml/badge.svg)](https://github.com/amannraj0/ShopLens/actions/workflows/ci.yml)
[![Dashboard](https://img.shields.io/badge/dashboard-live-257de0)](https://amannraj0.github.io/ShopLens/)
[![SQL](https://img.shields.io/badge/SQL-DuckDB%20%7C%20PostgreSQL-336791)](sql/)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

A full analytics case study on **99,441 real orders** from Olist, a Brazilian marketplace that connects small shops to the big online stores.
It answers one business question: **where are we losing customers, and what should we do about it?**

**[Live dashboard](https://amannraj0.github.io/ShopLens/)** · **[2-page insights memo (PDF)](reports/insights-memo.pdf)** · **[Notebook](notebooks/analysis.ipynb)** · **[20 SQL queries](sql/)**

[![ShopLens dashboard](docs/img/dashboard.png)](https://amannraj0.github.io/ShopLens/)

## The answer in 30 seconds

| | Finding | Evidence |
|---|---|---|
| 1 | **Growth stalled because nobody comes back.** Monthly GMV grew 8.1× in a year, then flattened at about R$1.09M. | Only **3.0%** of the 94,697 shoppers who first bought in the window ever placed a second order; returning shoppers never bring in more than 3.6% of a month's GMV. |
| 2 | **Happy isn't enough.** The operation works, but satisfaction doesn't turn into loyalty. | 90.5% of orders arrive on time and 74.4% get 4–5 stars, yet only **3.3%** of those happy customers order again. |
| 3 | **Broken delivery promises are what hurt reviews, not slow delivery.** | Average review falls from 4.20 (1–7 days early) to **2.10** at 4–7 days late; 1-star reviews rise from 7% to 59%. Across states, review score tracks the late rate (r = −0.86) far more than delivery time (r = −0.52). |
| 4 | **Half the revenue sits in two segments.** | "Promising" (15% of shoppers) and "At risk" (8.6%) together hold **50%** of revenue. |
| 5 | **An 80/20 seller base.** | 18.4% of sellers (556 of 3,029) make 80% of GMV; 22 of the top 100 are in the bottom quartile for reviews. |

## What the business should do

| Action | Target | Size of the prize | Measure |
|---|---|---|---|
| **Second-order offer** (free freight or a small voucher on a next order within 30 days) | "Promising": 14,646 shoppers, AOV R$303 | Lifting their 12-month repeat chance from 4.6% to 9% ≈ **+R$195K GMV a year** | 30/90-day repeat rate vs a hold-out group |
| **Win-back campaign** | "At risk": 8,137 shoppers, AOV R$378, no order for ~13 months | 5.7% → 10% ≈ **+R$133K a year** | Reactivation rate, cost per reactivation |
| **Keep the promise**: realistic estimates where late rates are high, plus an apology and voucher when a parcel slips | All late orders (6.8%), north-east first | Protects reviews; then A/B test whether it recovers the return rate of late first orders | Late rate by state, 1-star share |
| **Seller quality reviews** | 22 large sellers with poor reviews | They serve many first-time buyers, and a bad first order makes a second one less likely | Seller review score, late rate |

The prize sizes are scenarios (AOV × segment size × an assumed lift), not forecasts. Each row says what lift it assumes.

## Inside the dashboard

<table>
<tr><td width="50%"><img src="docs/img/retention.png" alt="Cohort retention heatmap"></td><td width="50%"><img src="docs/img/delivery.png" alt="Delivery delay vs review score"></td></tr>
<tr><td><b>Retention.</b> No monthly cohort brings back more than 0.71% of its shoppers in any later month. 30% of the 2,888 "second orders" happen the same day as the first: a split checkout, not loyalty.</td><td><b>Delivery.</b> Early arrival earns almost nothing extra; late arrival costs up to 2.6 stars. Amazonas waits 26 days but reviews 4.22 because only 2.8% of its parcels are late.</td></tr>
<tr><td><img src="docs/img/funnel.png" alt="Order funnel"></td><td><img src="docs/img/segments.png" alt="RFM segments and CLV"></td></tr>
<tr><td><b>Funnel.</b> Placed → approved → shipped → delivered → on time → 4–5 stars → ordered again. Every step keeps 82–99% of orders except the last: 3.3%.</td><td><b>Segments and CLV.</b> RFM segments with a 12-month CLV built on <i>measured</i> repeat rates, not assumed ones.</td></tr>
</table>

The dashboard has a state filter, hover details, a table view under every chart, and light and dark themes ([dark mode](docs/img/dark.png)). It is a static page, with no server and no tracking.

## How it works

```
Olist CSVs ──► raw tables ──► staging views ──► star schema ──► 20 analysis queries ──► results/*.csv
 (9 files)     typed, COPY    cleaning rules    fct + dim + RFM   CTEs, windows, cohorts      │
                                                                                            ├──► dashboard (docs/, GitHub Pages)
                         same SQL on DuckDB and PostgreSQL 16                               ├──► notebook (notebooks/analysis.ipynb)
                                                                                            └──► memo (reports/insights-memo.pdf)
```

![Data model](docs/img/schema.png)

* **One source of truth.** The dashboard, notebook and memo all read the output of the same 20 SQL files, so their numbers can't disagree. The memo is generated from `results/*.csv` by `scripts/build_memo.py`.
* **Portable SQL.** Every query runs unchanged on DuckDB (local, fast) and PostgreSQL 16 (production-style). CI builds the full dataset on both and fails if any of the 20 result files differ by a single row. Making that pass meant fixing real portability traps: floating-point vs exact-decimal rounding, and `NTILE` splitting tied rows differently ([details](sql/README.md#portability-rules-followed)).
* **Cleaning decisions are written next to the code** ([01_staging.sql](sql/01_staging.sql)). For example: Olist issues a new `customer_id` for every order, so retention uses `customer_unique_id`; 547 orders have edited reviews (the latest wins); 8 orders are "delivered" with no delivery date (kept as sales, left out of delivery times); two categories missing from Olist's translation file are mapped by hand.

### The 20 queries

| # | Query | SQL techniques |
|---|---|---|
| 01 | Headline KPIs | `FILTER`, scalar subqueries |
| 02 | Monthly GMV, growth, moving average | `LAG`, `AVG() OVER (ROWS 2 PRECEDING)` |
| 03 | New vs returning shoppers | `ROW_NUMBER` order sequence |
| 04 | Monthly cohort retention | cohort arithmetic, CTEs |
| 05 | Time to second order | `LAG`, `percentile_cont` |
| 06–07 | RFM grid and segments | `NTILE(5)`, `SUM() OVER ()` shares |
| 08 | 12-month CLV by segment | `LEAD`, measured repeat probabilities |
| 09 | Order lifecycle funnel | `UNION ALL`, `FIRST_VALUE`, `LAG` |
| 10 | Delivery delay vs review | `CASE` bucketing |
| 11 | Late first order vs return rate | `LEAD`, cohort-controlled comparison |
| 12 | Delivery by state | `percentile_cont`, `RANK` |
| 13 | Seller scorecard | `RANK`, `NTILE(4)`, composite score |
| 14 | Seller Pareto (80/20) | running `SUM() OVER (ORDER BY …)` |
| 15 | Category growth and quality | `FILTER` year-on-year, `DENSE_RANK` |
| 16–18 | Payments, basket size, shopping hours | buckets, `EXTRACT(dow/hour)` |
| 19 | Monthly metrics by state (dashboard filter) | two-level grouping |
| 20 | Data-quality checks | `UNION ALL` of assertions |

Each file starts with the business question it answers ([full catalogue](sql/README.md)).

## Definitions

| Term | Definition |
|---|---|
| Analysis window | Orders placed Jan 2017 – Aug 2018. Sep–Dec 2016 (329 orders) and Sep–Oct 2018 (20 orders) are too thin for trends, but still count when deciding who is a first-time buyer. |
| GMV | Item price + freight, on orders that were not canceled or unavailable |
| Shopper | `customer_unique_id`, Olist's id for a person (its `customer_id` changes with every order) |
| Cohort | The month of a shopper's first valid order |
| Late | Delivered on a later calendar day than the estimate shown at checkout |
| RFM | Recency and Monetary are quintiles (`NTILE(5)`, 5 = best). Frequency is a tier (1, 2, 3+ orders), because 97% of shoppers have exactly one order and quintiles would split identical values at random. Snapshot date 2018-09-01. |
| 12-month CLV | AOV × the chance of another order within 365 days, measured on shoppers whose first order was in Jan–Aug 2017 (each followed for a full year): 4.6% after one order, 13.1% after two |
| Funnel | Post-checkout only. Olist publishes no web sessions, so there is no visit → cart step. |

## Testing

| What | How |
|---|---|
| Warehouse rules | One review per order, `order_seq` starts at 1 and has no gaps, invalid orders carry no GMV, every shopper gets one segment |
| Queries agree with each other | Monthly and per-state GMV add up to the KPI total; segment shares sum to 100%; the funnel never grows; the Pareto curve ends at 100% |
| Engines agree | The full query suite runs on DuckDB and PostgreSQL and must return identical rows (sample data in `pytest`, full data in CI) |
| Published numbers are pinned | `tests/test_full_data.py` fails if a SQL change moves a headline number (orders, GMV, repeat rate, late rate, Pareto point) |
| Reproducible results | CI downloads the data, rebuilds everything and fails if `results/` differs from what is committed |
| Data quality | `q20` asserts referential integrity, no negative prices, no delivery before purchase; known source quirks are listed as *info* |

16 tests run in about 4 seconds on a 3% deterministic sample of the real data ([`tests/fixtures`](tests/fixtures), 2,994 orders), plus the full-data CI job.

## Run it yourself

```bash
pip install -r requirements-dev.txt
python scripts/get_data.py          # downloads the Olist CSVs from Olist's GitHub (no Kaggle key needed)
python -m shoplens.warehouse        # builds data/shoplens.duckdb (about 3 s)
python -m shoplens.run              # runs the 20 queries -> results/ and docs/data/metrics.json
python -m http.server -d docs 8000  # dashboard at http://localhost:8000
pytest -q
```

On PostgreSQL instead: `export DATABASE_URL=postgresql://user:pass@host/db`, then add `--engine postgres` to the two `shoplens` commands.
Rebuild the notebook and memo with `python scripts/build_notebook.py` and `python scripts/build_memo.py` (the memo needs `playwright install chromium`).

## Project structure

```
sql/            00_raw_schema → 01_staging → 02_marts → 03_rfm, plus analysis/q01–q20
shoplens/       warehouse.py (load + build on either engine), run.py (run queries, export)
results/        one CSV per query, committed and checked in CI
docs/           the dashboard (GitHub Pages): index.html, app.js, data/metrics.json, img/
notebooks/      analysis.ipynb, the narrative walk-through with charts
reports/        insights-memo.pdf, the 2-page memo for stakeholders
scripts/        get_data, make_fixture, build_notebook, build_memo
tests/          pytest suite and the 3% sample fixture
```

## Limitations

* The data is a public 2016–2018 sample of Olist; today's numbers will differ.
* The late-first-order effect (2.67% vs 3.19% came back within 180 days, n = 3,667 vs 51,560) is **not statistically significant** (two-proportion z-test, p ≈ 0.08). It is presented as a hypothesis to A/B test, not a finding.
* State-level correlations describe a pattern; they don't prove cause.
* CLV is a simple, transparent 12-month model (AOV × measured repeat probability), not a probabilistic model like BG/NBD. With 97% one-time buyers, a richer model would mostly fit noise.

## Interview questions this project prepares you for

<details><summary><b>Why use customer_unique_id instead of customer_id?</b></summary>
Olist creates a new customer_id for every order, so counting customer_id would make every shopper look new and put the repeat rate at 0%. customer_unique_id is the person. 99,441 orders map to 96,096 unique shoppers.
</details>
<details><summary><b>Why isn't Frequency a quintile in your RFM?</b></summary>
97% of shoppers have exactly one order. NTILE(5) on a column where almost every value is 1 would put identical shoppers into different buckets, depending only on sort order. A tier (1, 2, 3+ orders) is honest about the data.
</details>
<details><summary><b>How do you know the dashboard, notebook and memo agree?</b></summary>
They all read the same results/*.csv produced by the 20 SQL files. The memo is generated from those CSVs, CI rebuilds them from raw data and fails on any difference, and key numbers are pinned in a test.
</details>
<details><summary><b>What broke when you ran the same SQL on PostgreSQL?</b></summary>
Two things. Rounding: DuckDB divides in floating point, so 3.805 is stored as 3.80499… and rounds to 3.80, while PostgreSQL's exact decimals round it to 3.81. I cast to NUMERIC(18, 6) before rounding. Ties: NTILE splits equal values in whatever order the engine reads them, so sellers with the same average review landed in different quartiles. I added a unique tie-breaker to every window ORDER BY.
</details>
<details><summary><b>Is "late deliveries cause churn" proven?</b></summary>
No. Late first orders came back 16% less often, but p ≈ 0.08 on this sample, so I'd run an experiment, for example a voucher after a late delivery, before building a business case. The review effect, on the other hand, is huge and consistent across all eight delay buckets.
</details>

## Data and licence

Data: [Brazilian E-Commerce Public Dataset by Olist](https://github.com/olist/work-at-olist-data) (MIT licence; also on [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)). It is downloaded at build time and not committed.
Code: MIT © 2026 [Aman Raj](https://amannraj.netlify.app) · [GitHub](https://github.com/amannraj0) · [LinkedIn](https://www.linkedin.com/in/aman-raj-a46aa431b)
