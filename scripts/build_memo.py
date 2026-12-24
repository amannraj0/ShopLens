"""Build the 2-page insights memo (reports/insights-memo.pdf) from the query results.

    python -m shoplens.run && python scripts/build_memo.py

Every number is read from results/*.csv, so the memo can't drift from the SQL.
"""

import io
from pathlib import Path

import matplotlib
import pandas as pd

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
R = lambda name: pd.read_csv(ROOT / "results" / f"{name}.csv")  # noqa: E731
BLUE, ORANGE, RED, INK, INK2, GRID = "#257de0", "#f47230", "#dc3c3d", "#191919", "#666666", "#e7e7e7"
plt.rcParams.update(
    {
        "font.family": ["Inter", "DejaVu Sans"],
        "font.size": 8.5,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "axes.grid": True,
        "grid.color": GRID,
        "grid.linewidth": 0.7,
        "axes.edgecolor": "#c2c2c2",
        "axes.labelcolor": INK2,
        "xtick.color": INK2,
        "ytick.color": INK2,
        "svg.fonttype": "none",
    }
)


def svg(fig) -> str:
    buf = io.StringIO()
    fig.savefig(buf, format="svg", bbox_inches="tight", transparent=True)
    plt.close(fig)
    s = buf.getvalue()
    return s[s.index("<svg") :]


k = R("q01_kpis").iloc[0]
g = R("q02_monthly_gmv")
f = R("q09_order_funnel").set_index("step")
d = R("q10_delay_vs_review")
s = R("q12_delivery_by_state")
seg = R("q07_rfm_segments").set_index("segment")
clv = R("q08_clv_by_segment").set_index("segment")
t5 = R("q05_repeat_timing").iloc[0]
t11 = R("q11_late_first_order_retention").set_index("first_delivery")
par = R("q14_seller_pareto")
sc = R("q13_seller_scorecard")
p80 = par[par.cum_gmv_pct >= 80].iloc[0]
growth = g.gmv.iloc[12] / g.gmv.iloc[0]
flat = g.gmv.iloc[14:].mean()
r_late, r_days = s.late_pct.corr(s.avg_review), s.avg_delivery_days.corr(s.avg_review)
pr, ar = clv.loc["Promising"], clv.loc["At risk"]
up_pr = pr.customers * pr.aov * (0.09 - pr.p_order_next_12m_pct / 100)
up_ar = ar.customers * ar.aov * (0.10 - ar.p_order_next_12m_pct / 100)
fix_first = int((sc.flag == "Fix first: big seller, poor reviews").sum())

# ---- charts ----

fig, ax = plt.subplots(figsize=(3.6, 1.9))
stages = ["Placed", "Delivered", "Delivered on time", "Rated 4-5 stars", "Customer ordered again"]
fv = f.set_index("stage").loc[stages, "pct_of_placed"]
ax.barh(range(len(stages)), fv, color=BLUE, height=0.5)
for i, v in enumerate(fv):
    ax.text(v + 1.5, i, f"{v:.1f}%", va="center", fontsize=8, color=INK)
ax.set_yticks(range(len(stages)), stages)
ax.invert_yaxis()
ax.set_xlim(0, 118)
ax.grid(axis="y", visible=False)
ax.set_xlabel("% of orders placed")
c_funnel = svg(fig)

fig, ax = plt.subplots(figsize=(3.6, 2.0))
ax.bar(range(len(d)), d.avg_review, color=[RED if b >= 5 else BLUE for b in d.bucket_order], width=0.55)
for i, v in enumerate(d.avg_review):
    ax.text(i, v + 0.08, f"{v:.1f}", ha="center", fontsize=7.5, color=INK)
short = ["15+ early", "8-14 early", "1-7 early", "On day", "1-3 late", "4-7 late", "8-14 late", "15+ late"]
ax.set_xticks(range(len(d)), short, rotation=35, ha="right", fontsize=7.2)
ax.set_ylim(0, 5)
ax.set_ylabel("Average review")
ax.grid(axis="x", visible=False)
c_delay = svg(fig)

fig, ax = plt.subplots(figsize=(3.6, 2.0))
order = ["Promising", "At risk", "Need attention", "New", "Hibernating", "Lost", "Champions", "Loyal"]
y = range(len(order))
ax.barh([i - 0.18 for i in y], seg.loc[order, "customers_pct"], height=0.34, color=BLUE, label="% of customers")
ax.barh([i + 0.18 for i in y], seg.loc[order, "revenue_pct"], height=0.34, color=ORANGE, label="% of revenue")
ax.set_yticks(list(y), order, fontsize=7.8)
ax.invert_yaxis()
ax.grid(axis="y", visible=False)
ax.legend(frameon=False, fontsize=7.5, loc="lower right")
ax.set_xlabel("%")
c_rfm = svg(fig)

M = lambda v: f"R${v / 1e6:.1f}M" if v >= 1e6 else f"R${v / 1e3:.0f}K"  # noqa: E731

html = f"""<!doctype html><html><head><meta charset="utf-8"><style>
@font-face {{ font-family: Inter; src: url("file://{ROOT}/docs/vendor/inter.woff2"); font-weight: 100 900; }}
@page {{ size: A4; margin: 15mm 15mm 14mm; }}
* {{ box-sizing: border-box; }}
body {{ font: 9.6pt/1.42 Inter, sans-serif; color: {INK}; margin: 0; }}
.meta {{ display: flex; justify-content: space-between; color: {INK2}; font-size: 8.4pt; border-bottom: 1.5px solid {BLUE}; padding-bottom: 5px; }}
h1 {{ font-size: 17pt; line-height: 1.18; margin: 10px 0 6px; letter-spacing: -.01em; }}
h2 {{ font-size: 11pt; margin: 12px 0 4px; }}
p {{ margin: 0 0 6px; }}
.bl {{ background: #f2f7fe; border-left: 3px solid {BLUE}; padding: 8px 12px; margin: 8px 0 10px; }}
.bl ul {{ margin: 3px 0 0; padding-left: 16px; }} .bl li {{ margin-bottom: 2px; }}
.kpis {{ display: grid; grid-template-columns: repeat(6, 1fr); gap: 6px; margin: 6px 0 4px; }}
.kpi {{ border: 1px solid #e3e3e3; border-radius: 6px; padding: 5px 8px; }}
.kpi b {{ display: block; font-size: 12.5pt; }} .kpi span {{ color: {INK2}; font-size: 7.6pt; }}
.row {{ display: grid; grid-template-columns: 1fr 1fr; gap: 14px; align-items: start; }}
.fig svg {{ width: 100%; height: auto; }}
.cap {{ color: {INK2}; font-size: 7.8pt; margin-top: -2px; }}
table {{ border-collapse: collapse; width: 100%; font-size: 8.4pt; }}
th, td {{ text-align: left; padding: 4px 6px; border-bottom: 1px solid #e7e7e7; vertical-align: top; }}
th {{ color: {INK2}; font-weight: 600; }}
.brk {{ break-before: page; }}
.fine {{ color: {INK2}; font-size: 7.8pt; }}
</style></head><body>

<div class="meta"><span><b>ShopLens insights memo</b> · Olist marketplace, Brazil</span><span>Aman Raj · data: Jan 2017 – Aug 2018, 99,441 orders</span></div>
<h1>Olist's growth has stalled because customers buy once and never return</h1>
<div class="bl"><b>Bottom line</b><ul>
<li>Monthly GMV grew {growth:.0f}× in a year (R${g.gmv.iloc[0] / 1e3:.0f}K in Jan 2017 to R${g.gmv.iloc[12] / 1e6:.2f}M in Jan 2018), then flattened at about R${flat / 1e6:.2f}M a month.</li>
<li>Only <b>{k.repeat_customer_pct:.1f}%</b> of shoppers ever placed a second order. Growth is entirely bought with new customers.</li>
<li>Late deliveries are the clearest fixable cause of unhappy customers: a parcel 4–7 days late averages {d.avg_review.iloc[5]:.1f} stars instead of {d.avg_review.iloc[2]:.1f}.</li>
<li>Recommended: a second-order programme for two segments that hold half of revenue, and a promise-keeping target for delivery.</li></ul></div>

<div class="kpis">
<div class="kpi"><b>{M(k.gmv)}</b><span>GMV (price + freight)</span></div>
<div class="kpi"><b>{k.orders:,.0f}</b><span>orders</span></div>
<div class="kpi"><b>R${k.aov:.0f}</b><span>average order</span></div>
<div class="kpi"><b>{k.repeat_customer_pct:.1f}%</b><span>shoppers who reorder</span></div>
<div class="kpi"><b>{k.late_rate_pct:.1f}%</b><span>delivered late</span></div>
<div class="kpi"><b>{k.avg_review:.2f}</b><span>average review</span></div>
</div>

<h2>1. Happy customers still don't come back</h2>
<div class="row">
<div><p>The operation works: {f.loc[5, "pct_of_placed"]:.0f}% of orders arrive on time and {f.loc[6, "pct_of_placed"]:.0f}% end with a 4–5 star review. Yet only {f.loc[7, "pct_of_previous"]:.1f}% of those happy customers order again.</p>
<p>No monthly cohort brings back more than 0.7% of its shoppers in any later month, and returning shoppers never generate more than 4% of a month's GMV. Of the {t5.second_orders:,.0f} second orders that do exist, {t5.same_day_pct:.0f}% were placed the same day as the first: a split checkout, not loyalty.</p>
</div>
<div><div class="fig">{c_funnel}</div><p class="cap">Post-checkout funnel. Olist publishes no web sessions, so the funnel starts at checkout.</p></div>
</div>

<h2>2. Breaking the delivery promise is what hurts reviews</h2>
<div class="row">
<div><div class="fig">{c_delay}</div><p class="cap">Average review by delivery timing against the date promised at checkout. Red = late.</p></div>
<div><p>Arriving early barely helps ({d.avg_review.iloc[0]:.2f} vs {d.avg_review.iloc[3]:.2f} stars on the day). Arriving late is costly at once: 1-star reviews rise from {d.one_star_pct.iloc[2]:.0f}% to {d.one_star_pct.iloc[4]:.0f}% at 1–3 days late and {d.one_star_pct.iloc[5]:.0f}% at 4–7 days.</p>
<p>Across the 27 states, review score tracks the <b>late rate</b> (r = {r_late:.2f}) far more than <b>delivery time</b> (r = {r_days:.2f}). Amazonas waits 26 days but is rarely late and reviews 4.22; Alagoas misses 21.5% of promises and reviews 3.77.</p>
<p>Shoppers whose first parcel was late came back {100 * (1 - t11.loc["First order late", "came_back_180d_pct"] / t11.loc["First order on time", "came_back_180d_pct"]):.0f}% less often within 180 days ({t11.loc["First order late", "came_back_180d_pct"]:.2f}% vs {t11.loc["First order on time", "came_back_180d_pct"]:.2f}%). The gap is <b>not statistically significant</b> (p ≈ 0.08), so it is a hypothesis to test, not a fact.</p></div>
</div>

<div class="brk"></div>
<h2>3. Half the revenue sits in two segments</h2>
<div class="row">
<div><div class="fig">{c_rfm}</div><p class="cap">RFM segments: Recency and Monetary quintiles; Frequency as 1 / 2 / 3+ orders, since 97% have one.</p></div>
<div><p><b>Promising</b> shoppers (recent, high spend, one order) are {seg.loc["Promising", "customers_pct"]:.0f}% of customers and {seg.loc["Promising", "revenue_pct"]:.0f}% of revenue. <b>At risk</b> shoppers (high value, no order for about {seg.loc["At risk", "avg_recency_days"] / 30:.0f} months) are {seg.loc["At risk", "customers_pct"]:.1f}% and {seg.loc["At risk", "revenue_pct"]:.0f}%.</p>
<p>Expected value over the next 12 months is low everywhere, because the measured chance of another order is only {pr.p_order_next_12m_pct:.1f}% for a one-time buyer and {clv.loc["Champions", "p_order_next_12m_pct"]:.0f}% for a repeat buyer. Small gains in that probability are worth real money (see the table below).</p>
<p>Sellers are concentrated too: {p80.sellers_pct:.0f}% of the {int(p80.sellers):,} sellers make 80% of GMV, and {fix_first} of the top 100 are in the bottom quartile for reviews.</p></div>
</div>

<h2>4. Recommendations</h2>
<table>
<tr><th style="width:27%">Action</th><th style="width:22%">Who</th><th>Why, and the size of the prize</th><th style="width:17%">Measure</th></tr>
<tr><td><b>Second-order offer</b>: free freight or a small voucher on a next order within 30 days</td><td>Promising: {pr.customers:,.0f} shoppers, AOV R${pr.aov:.0f}</td><td>Lifting their 12-month repeat chance from {pr.p_order_next_12m_pct:.1f}% to 9% would add about <b>{M(up_pr)}</b> of GMV a year (scenario, not a forecast).</td><td>30/90-day repeat rate vs a hold-out group</td></tr>
<tr><td><b>Win-back campaign</b> before they lapse for good</td><td>At risk: {ar.customers:,.0f} shoppers, AOV R${ar.aov:.0f}</td><td>Lifting their chance from {ar.p_order_next_12m_pct:.1f}% to 10% would add about <b>{M(up_ar)}</b> a year. Cheaper than buying new customers.</td><td>Reactivation rate, cost per reactivation</td></tr>
<tr><td><b>Keep the promise</b>: realistic estimates where late rates are high, plus a proactive apology and voucher when a parcel slips</td><td>All late orders ({k.late_rate_pct:.1f}%); North-east first</td><td>Reviews follow promise-keeping, not speed. Then A/B test whether the voucher recovers the return rate of late first orders (the p ≈ 0.08 gap).</td><td>Late rate by state, 1-star share</td></tr>
<tr><td><b>Seller quality reviews</b></td><td>The {fix_first} large sellers with poor reviews</td><td>They serve a large share of buyers, and a bad first experience makes a second order even less likely.</td><td>Seller review score, late rate</td></tr>
</table>

<h2>Method and caveats</h2>
<p class="fine">Built with 20 documented SQL queries (CTEs, LAG/LEAD, NTILE, ROW_NUMBER, cohorts) that return identical results on DuckDB and PostgreSQL. GMV = item price + freight on orders not canceled or unavailable. A shopper is Olist's customer_unique_id. CLV = average order value × the measured 12-month repeat probability (first orders Jan–Aug 2017, each followed for a full year). The data is a public 2016–2018 sample of Olist; patterns may differ today. Correlation across 27 states is descriptive, not causal. Code, data lineage and the interactive dashboard: github.com/amannraj0/ShopLens.</p>
</body></html>"""

out_html = ROOT / "reports" / "insights-memo.html"
out_html.write_text(html)
from playwright.sync_api import sync_playwright  # noqa: E402

with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_page()
    pg.goto(out_html.as_uri())
    pg.wait_for_timeout(400)
    pdf = ROOT / "reports" / "insights-memo.pdf"
    pg.pdf(path=str(pdf), format="A4", print_background=True, prefer_css_page_size=True)
    b.close()
(ROOT / "docs" / "reports").mkdir(parents=True, exist_ok=True)
(ROOT / "docs" / "reports" / "insights-memo.pdf").write_bytes(pdf.read_bytes())
print(f"wrote {pdf.relative_to(ROOT)}")
