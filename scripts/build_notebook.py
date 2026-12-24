"""Write and execute notebooks/analysis.ipynb (the narrative version of the analysis).

    python scripts/build_notebook.py

The notebook runs the same SQL files the dashboard uses, so its numbers always
match. Charts are static matplotlib images so they render on GitHub.
"""

from pathlib import Path

import nbformat as nbf
from nbconvert.preprocessors import ExecutePreprocessor

ROOT = Path(__file__).resolve().parent.parent
md, code = nbf.v4.new_markdown_cell, nbf.v4.new_code_cell

cells = [
    md("""# ShopLens: where does Olist lose its customers?

A walk-through of the analysis behind the [dashboard](https://amannraj0.github.io/ShopLens/) and the
[insights memo](../reports/insights-memo.pdf). Every number below comes from a SQL file in
[`sql/analysis`](../sql/analysis); this notebook only runs them and draws the charts.

**Data:** Olist's public Brazilian e-commerce dataset, 99,441 orders from Sep 2016 to Oct 2018.
Trends use Jan 2017 to Aug 2018, the 20 months with full data.
**Engine:** DuckDB (the same SQL also runs on PostgreSQL; CI checks both give identical results)."""),
    code("""import math
from pathlib import Path

import duckdb
import matplotlib.pyplot as plt
import pandas as pd

ROOT = Path.cwd().parent if Path.cwd().name == "notebooks" else Path.cwd()
con = duckdb.connect(str(ROOT / "data" / "shoplens.duckdb"), read_only=True)

def q(name: str) -> pd.DataFrame:
    \"\"\"Run one of the documented queries in sql/analysis by its file name.\"\"\"
    sql = (ROOT / "sql" / "analysis" / f"{name}.sql").read_text()
    return con.execute(sql).df()

BLUE, ORANGE, RED, INK2, GRID = "#257de0", "#f47230", "#dc3c3d", "#666666", "#e7e7e7"
plt.rcParams.update({"figure.dpi": 110, "axes.spines.top": False, "axes.spines.right": False,
                     "axes.grid": True, "grid.color": GRID, "axes.edgecolor": "#c2c2c2",
                     "axes.labelcolor": INK2, "xtick.color": INK2, "ytick.color": INK2,
                     "font.size": 10})
pd.set_option("display.width", 160)"""),
    md("## 1. Can we trust the data?\nEach row is a check. Errors must be 0; *info* rows are documented quirks of the source data."),
    code("q('q20_data_quality')"),
    md("## 2. Headline KPIs"),
    code("""k = q('q01_kpis').iloc[0]
print(f"GMV R${k.gmv/1e6:.2f}M from {k.orders:,.0f} orders by {k.customers:,.0f} shoppers; AOV R${k.aov:.2f}")
print(f"{k.late_rate_pct:.1f}% delivered late · {k.avg_delivery_days} days on average · {k.avg_review} stars")
print(f"Only {k.repeat_customer_pct:.2f}% of shoppers ever placed a second order")"""),
    md("## 3. Growth: fast, then flat"),
    code("""g = q('q02_monthly_gmv')
fig, ax = plt.subplots(figsize=(9, 3.2))
ax.plot(g.month, g.gmv / 1e6, color=BLUE, lw=2, marker="o", ms=4)
ax.set_ylabel("GMV (R$ millions)"); ax.set_ylim(0)
ax.set_title("Monthly GMV", loc="left", fontsize=11)
plt.show()
print(f"Jan 2017 R${g.gmv.iloc[0]/1e3:.0f}K → Jan 2018 R${g.gmv.iloc[12]/1e6:.2f}M ({g.gmv.iloc[12]/g.gmv.iloc[0]:.1f}×); "
      f"Mar–Aug 2018 average R${g.gmv.iloc[14:].mean()/1e6:.2f}M a month")"""),
    md(
        "## 4. Retention: the real problem\nCohort = month of a shopper's first order. Month 0 is 100% by definition and is dropped from the heatmap."
    ),
    code("""r = q('q04_cohort_retention')
grid = r.pivot(index="cohort_month", columns="month_number", values="retention_pct")
fig, ax = plt.subplots(figsize=(9, 5))
im = ax.imshow(grid.loc[:, 1:12], cmap="Blues", aspect="auto", vmin=0, vmax=0.75)
ax.set_yticks(range(len(grid)), [d.strftime("%b %Y") for d in grid.index]); ax.set_xticks(range(12), range(1, 13))
ax.set_xlabel("Months since first order"); ax.grid(False)
fig.colorbar(im, ax=ax, label="% of cohort ordering that month")
plt.show()
print("Average retention, months 1–6:", grid.loc[:, 1:6].mean().round(2).to_dict())"""),
    code("q('q05_repeat_timing')"),
    md(
        "30% of second orders happen on the **same day** as the first: a second checkout, not loyalty. Excluding those, the median gap is 75 days."
    ),
    md("## 5. The order funnel\nOlist publishes no web sessions, so this is the post-checkout funnel."),
    code("q('q09_order_funnel')"),
    md(
        "Operations are fine (90% delivered on time, 74% end in a 4–5 star review). Only 3.3% of those happy orders lead to another purchase."
    ),
    md("## 6. Delivery delay vs review score"),
    code("""d = q('q10_delay_vs_review')
fig, ax = plt.subplots(figsize=(9, 3.2))
ax.bar(d.delivery, d.avg_review, color=[RED if b >= 5 else BLUE for b in d.bucket_order], width=0.5)
for x, y in zip(d.delivery, d.avg_review): ax.text(x, y + 0.08, f"{y:.2f}", ha="center", fontsize=9)
ax.set_ylim(0, 5.2); ax.set_ylabel("Average review"); plt.xticks(rotation=25, ha="right")
ax.set_title("Late parcels (red) lose up to 2.6 stars", loc="left", fontsize=11)
plt.show()
d"""),
    md("### Across states, reviews follow the late rate, not the wait"),
    code("""s = q('q12_delivery_by_state')
print("correlation, late % vs review:   ", round(s.late_pct.corr(s.avg_review), 2))
print("correlation, delivery days vs review:", round(s.avg_delivery_days.corr(s.avg_review), 2))
fig, ax = plt.subplots(figsize=(7, 4))
ax.scatter(s.late_pct, s.avg_review, s=20 + 400 * s.orders / s.orders.max(), color=BLUE, alpha=.8, edgecolor="white")
for _, row in s[s.state.isin(["SP", "RJ", "AL", "AM", "RR", "MA"])].iterrows():
    ax.annotate(row.state, (row.late_pct, row.avg_review), xytext=(5, 4), textcoords="offset points", fontsize=9, color=INK2)
ax.set_xlabel("Parcels later than promised (%)"); ax.set_ylabel("Average review")
plt.show()"""),
    md(
        '### Does a late *first* order stop people coming back?\nFirst orders placed Jan 2017 – Feb 2018 (everyone gets 6+ months to return); "came back" = another order within 180 days.'
    ),
    code("""t = q('q11_late_first_order_retention').set_index("first_delivery")
n1, p1 = t.loc["First order late", ["customers", "came_back_180d_pct"]]
n2, p2 = t.loc["First order on time", ["customers", "came_back_180d_pct"]]
p1, p2 = p1 / 100, p2 / 100
pool = (p1 * n1 + p2 * n2) / (n1 + n2)
z = (p2 - p1) / math.sqrt(pool * (1 - pool) * (1 / n1 + 1 / n2))
p_value = math.erfc(abs(z) / math.sqrt(2))
print(t)
print(f"\\nrelative drop {100 * (1 - p1 / p2):.0f}%, z = {z:.2f}, two-sided p = {p_value:.3f}")"""),
    md(
        "A 16% lower return rate, but **p ≈ 0.08**: suggestive, not significant at 5%. Worth an A/B test (e.g. a voucher after a late delivery) before anyone builds a business case on it."
    ),
    md(
        "## 7. RFM segments and 12-month CLV\nRecency and Monetary are quintiles (NTILE 5). Frequency is a tier (1, 2, 3+ orders) because 97% of shoppers have exactly one order."
    ),
    code("q('q07_rfm_segments')"),
    code("q('q08_clv_by_segment')"),
    md("## 8. Sellers: an 80/20 business"),
    code("""p = q('q14_seller_pareto')
row80 = p[p.cum_gmv_pct >= 80].iloc[0]
fig, ax = plt.subplots(figsize=(6, 3.4))
ax.plot(p.sellers_pct, p.cum_gmv_pct, color=BLUE, lw=2)
ax.axhline(80, color=INK2, ls="--", lw=1); ax.axvline(row80.sellers_pct, color=INK2, ls="--", lw=1)
ax.set_xlabel("Share of sellers, largest first (%)"); ax.set_ylabel("Cumulative share of GMV (%)")
plt.show()
print(f"{row80.sellers_pct:.1f}% of sellers ({int(row80.seller_rank)} of {int(row80.sellers)}) make 80% of GMV")"""),
    code("""sc = q('q13_seller_scorecard')
print(sc.flag.value_counts().to_string())
sc.head(10)"""),
    md("""## 9. What the business should do

1. **Make a second order the goal.** Run a post-delivery offer (free freight or a small voucher on the next order, 30 days) for "Promising" shoppers: 15% of customers, 28% of revenue, recent, and they spend R$303 on average.
2. **Win back "At risk" before they're lost.** 8.6% of shoppers hold 22% of revenue but haven't bought in about 13 months. A targeted campaign is cheaper than new acquisition.
3. **Stop breaking delivery promises.** Reviews depend on meeting the promised date, not on speed, so set realistic estimates in the North-east and treat a late order as a service failure (proactive apology plus a voucher), then A/B test whether that recovers the return rate.
4. **Coach the 22 big sellers with poor reviews.** They are top-100 by GMV but in the bottom review quartile; their customers are the most likely never to return."""),
]

nb = nbf.v4.new_notebook(cells=cells, metadata={"kernelspec": {"name": "python3", "display_name": "Python 3", "language": "python"}})
out = ROOT / "notebooks" / "analysis.ipynb"
ExecutePreprocessor(timeout=300, kernel_name="python3").preprocess(nb, {"metadata": {"path": str(out.parent)}})
nbf.write(nb, out)
print(f"wrote {out.relative_to(ROOT)}")
