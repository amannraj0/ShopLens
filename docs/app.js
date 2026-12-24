// ShopLens dashboard. Reads data/metrics.json (written by `python -m shoplens.run`)
// and draws every chart with Plotly. No other dependencies, no tracking.
"use strict";

const $ = (s) => document.querySelector(s);
const css = (name) => getComputedStyle(document.documentElement).getPropertyValue(name).trim();
const ramp = (name) => css(name).split(",").map((s) => s.trim());

const nf = new Intl.NumberFormat("en-US");
const int = (v) => nf.format(Math.round(v));
const pct = (v, d = 1) => `${Number(v).toFixed(d)}%`;
const money = (v) => {
  const a = Math.abs(v);
  if (a >= 1e6) return `R$${(v / 1e6).toFixed(a >= 1e7 ? 1 : 2)}M`;
  if (a >= 1e3) return `R$${(v / 1e3).toFixed(a >= 1e5 ? 0 : 1)}K`;
  return `R$${v.toFixed(2)}`;
};
const monthLabel = (iso) => new Date(iso + "T00:00:00Z").toLocaleDateString("en-US", { month: "short", year: "numeric", timeZone: "UTC" });
const nice = (s) => s.replace(/_/g, " ").replace(/^./, (c) => c.toUpperCase());

const STATES = {
  AC: "Acre", AL: "Alagoas", AM: "Amazonas", AP: "Amapá", BA: "Bahia", CE: "Ceará", DF: "Distrito Federal",
  ES: "Espírito Santo", GO: "Goiás", MA: "Maranhão", MG: "Minas Gerais", MS: "Mato Grosso do Sul",
  MT: "Mato Grosso", PA: "Pará", PB: "Paraíba", PE: "Pernambuco", PI: "Piauí", PR: "Paraná",
  RJ: "Rio de Janeiro", RN: "Rio Grande do Norte", RO: "Rondônia", RR: "Roraima", RS: "Rio Grande do Sul",
  SC: "Santa Catarina", SE: "Sergipe", SP: "São Paulo", TO: "Tocantins",
};

let D = null;

// ---------- shared chart chrome (reads the palette tokens every render) ----------
function layout(extra = {}) {
  const ink2 = css("--ink-2"), grid = css("--grid"), axis = css("--axis");
  const ax = { gridcolor: grid, linecolor: axis, zerolinecolor: axis, tickfont: { color: ink2, size: 12 },
               title: { font: { color: ink2, size: 12 } }, automargin: true, fixedrange: true };
  const base = {
    paper_bgcolor: "rgba(0,0,0,0)", plot_bgcolor: "rgba(0,0,0,0)",
    font: { family: "Inter, system-ui, sans-serif", color: css("--ink"), size: 13 },
    margin: { l: 8, r: 16, t: 8, b: 8 }, showlegend: false,
    hoverlabel: { bgcolor: css("--surface"), bordercolor: grid, font: { color: css("--ink"), family: "Inter, system-ui, sans-serif" } },
    legend: { orientation: "h", x: 0, y: 1.1, font: { color: ink2, size: 12 } },
    barcornerradius: 4,
  };
  const out = { ...base, ...extra };
  for (const k of ["xaxis", "yaxis"]) {
    const e = extra[k] || {};
    out[k] = { ...ax, ...e, title: { ...ax.title, ...(e.title || {}) } };
  }
  return out;
}
const CONFIG = { displayModeBar: false, responsive: true };
const draw = (id, traces, lay) => Plotly.react(id, traces, layout(lay), CONFIG);

function table(el, rows, cols) {
  const head = cols.map((c) => `<th scope="col" class="${c.txt ? "txt" : ""}">${c.h}</th>`).join("");
  const body = rows.map((r) => `<tr>${cols.map((c, i) => {
    const v = c.f ? c.f(r[c.k], r) : r[c.k];
    return i === 0 ? `<th scope="row" class="txt">${v}</th>` : `<td class="${c.txt ? "txt" : ""}">${v}</td>`;
  }).join("")}</tr>`).join("");
  $(el).innerHTML = `<table><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table>`;
}

// ---------- overview (state filter) ----------
function overview() {
  const st = $("#state").value;
  const rows = D.q19_state_monthly.filter((r) => st === "ALL" || r.state === st);
  const byMonth = new Map();
  for (const r of rows) {
    const m = byMonth.get(r.month) || { month: r.month, orders: 0, gmv: 0, first: 0 };
    m.orders += r.orders; m.gmv += r.gmv; m.first += r.first_orders; byMonth.set(r.month, m);
  }
  const months = [...byMonth.values()].sort((a, b) => a.month.localeCompare(b.month));
  const sum = (k) => rows.reduce((a, r) => a + (r[k] || 0), 0);
  const orders = sum("orders"), gmv = sum("gmv"), delivered = sum("delivered");
  const allGmv = D.q19_state_monthly.reduce((a, r) => a + r.gmv, 0);
  const tiles = [
    ["GMV", money(gmv), st === "ALL" ? "item price + freight" : `${pct((100 * gmv) / allGmv)} of all states`],
    ["Orders", int(orders), "excludes canceled"],
    ["Average order", money(gmv / orders), "GMV ÷ orders"],
    ["New shoppers", int(sum("first_orders")), "first-ever orders"],
    ["Late deliveries", pct((100 * sum("late")) / delivered), "after the promised date"],
    ["Average review", (sum("review_score_sum") / sum("reviews")).toFixed(2), `${(sum("delivery_days_sum") / delivered).toFixed(1)} days to deliver`],
  ];
  $("#tiles").innerHTML = tiles.map(([l, v, s]) => `<div class="tile"><div class="l">${l}</div><div class="v">${v}</div><div class="s">${s}</div></div>`).join("");

  const x = months.map((m) => m.month), y = months.map((m) => m.gmv);
  const last = months.length - 1;
  const peak = months.reduce((b, m, i) => (m.gmv > months[b].gmv ? i : b), 0);
  $("#gmv-take").textContent = `${st === "ALL" ? "All states" : STATES[st]}: ${money(months[0].gmv)} in ${monthLabel(x[0])}, peaking at ${money(months[peak].gmv)} in ${monthLabel(x[peak])}${x[peak] === "2017-11-01" ? " (Black Friday)" : ""}, ${money(y[last])} in ${monthLabel(x[last])}.`;
  draw("c-gmv", [{
    x, y, type: "scatter", mode: "lines+markers", line: { color: css("--s1"), width: 2, shape: "linear" },
    marker: { size: 8, color: css("--s1"), line: { color: css("--surface"), width: 2 } },
    hovertemplate: "%{x|%b %Y}<br><b>%{customdata}</b><extra></extra>", customdata: y.map(money), name: "GMV",
  }, {
    x: [x[peak]], y: [y[peak]], mode: "text", text: [money(y[peak])], textposition: "top center",
    textfont: { color: css("--ink"), size: 12 }, hoverinfo: "skip",
  }], {
    xaxis: { tickformat: "%b %Y", dtick: "M3", showgrid: false },
    yaxis: { tickprefix: "R$", tickformat: "~s", rangemode: "tozero" }, margin: { l: 8, r: 16, t: 24, b: 8 },
  });
  table("#t-gmv", months, [
    { h: "Month", k: "month", f: monthLabel }, { h: "Orders", k: "orders", f: int },
    { h: "GMV", k: "gmv", f: money }, { h: "AOV", k: "gmv", f: (v, r) => money(v / r.orders) },
    { h: "New shoppers", k: "first", f: int },
  ]);
}

// ---------- retention ----------
function retention() {
  const rows = D.q04_cohort_retention;
  const cohorts = [...new Set(rows.map((r) => r.cohort_month))];
  const size = Object.fromEntries(rows.filter((r) => r.month_number === 0).map((r) => [r.cohort_month, r.cohort_size]));
  const maxM = 12;
  const xs = Array.from({ length: maxM }, (_, i) => i + 1);
  const idx = new Map(rows.map((r) => [`${r.cohort_month}|${r.month_number}`, r]));
  // a missing row means nobody came back (0%), unless that month is after the data ends
  const end = new Date("2018-08-01T00:00:00Z");
  const observed = (c, m) => { const d = new Date(c + "T00:00:00Z"); d.setUTCMonth(d.getUTCMonth() + m); return d <= end; };
  const cell = (c, m, k) => (observed(c, m) ? idx.get(`${c}|${m}`)?.[k] ?? 0 : null);
  const z = cohorts.map((c) => xs.map((m) => cell(c, m, "retention_pct")));
  const cd = cohorts.map((c) => xs.map((m) => cell(c, m, "active_customers")));
  const ylab = cohorts.map((c) => `${monthLabel(c)} · ${int(size[c])}`);
  const seq = ramp("--seq");
  draw("c-cohort", [{
    type: "heatmap", x: xs, y: ylab, z, customdata: cd, zmin: 0, zmax: 0.75, xgap: 2, ygap: 2,
    colorscale: seq.map((c, i) => [i / (seq.length - 1), c]),
    colorbar: { title: { text: "Retained", font: { color: css("--ink-2"), size: 12 } }, ticksuffix: "%", tickfont: { color: css("--ink-2") }, outlinewidth: 0, thickness: 12, len: 0.6 },
    hovertemplate: "%{y}<br>Month %{x}: <b>%{z:.2f}%</b> (%{customdata} shoppers)<extra></extra>", hoverongaps: false,
  }], {
    xaxis: { title: { text: "Months since first order" }, dtick: 1, showgrid: false, side: "top" },
    yaxis: { autorange: "reversed", showgrid: false }, margin: { l: 8, r: 8, t: 8, b: 8 },
  });
  table("#t-cohort", cohorts.map((c) => ({ c, ...Object.fromEntries(xs.map((m) => [m, cell(c, m, "retention_pct")])) })), [
    { h: "Cohort (size)", k: "c", f: (c) => `${monthLabel(c)} (${int(size[c])})` },
    ...xs.map((m) => ({ h: `M${m}`, k: m, f: (v) => (v == null ? "" : v.toFixed(2)) })),
  ]);

  const q3 = D.q03_new_vs_returning;
  draw("c-returning", [{
    x: q3.map((r) => r.month), y: q3.map((r) => r.returning_gmv_pct), type: "scatter", mode: "lines",
    line: { color: css("--s1"), width: 2 }, hovertemplate: "%{x|%b %Y}: <b>%{y:.2f}%</b> of GMV<extra></extra>",
  }], { xaxis: { tickformat: "%b %y", dtick: "M4", showgrid: false }, yaxis: { ticksuffix: "%", range: [0, 10], dtick: 2 } });
  table("#t-returning", q3, [
    { h: "Month", k: "month", f: monthLabel }, { h: "New shoppers", k: "new_customers", f: int },
    { h: "Returning", k: "returning_customers", f: int }, { h: "Returning GMV share", k: "returning_gmv_pct", f: (v) => pct(v, 2) },
  ]);

  const t = D.q05_repeat_timing[0];
  $("#timing-take").textContent = `${pct(t.same_day_pct)} of the ${int(t.second_orders)} "second orders" were placed the same day as the first: a split checkout, not loyalty.`;
  $("#timing").innerHTML = [
    [int(t.second_orders), "shoppers ever ordered twice"], [pct(t.same_day_pct), "of those did it the same day"],
    [`${t.median_days_excl_same_day} days`, "median gap, ignoring same-day"], [pct(t.within_90d_pct), "came back within 90 days"],
  ].map(([v, l]) => `<div><div class="v">${v}</div><div class="l">${l}</div></div>`).join("");
}

// ---------- funnel ----------
function funnel() {
  const f = D.q09_order_funnel;
  const ord = ramp("--ord");
  draw("c-funnel", [{
    type: "bar", orientation: "h", y: f.map((r) => r.stage), x: f.map((r) => r.orders),
    marker: { color: f.map((_, i) => ord[i % ord.length]) },
    text: f.map((r) => `${pct(r.pct_of_placed)} · ${int(r.orders)}`), textposition: "outside", cliponaxis: false,
    textfont: { color: css("--ink"), size: 12 },
    hovertemplate: "%{y}<br>%{x:,} orders<extra></extra>",
  }], {
    yaxis: { autorange: "reversed", showgrid: false }, xaxis: { showgrid: true, tickformat: "~s", range: [0, 118000] },
    bargap: 0.5, margin: { l: 8, r: 24, t: 4, b: 8 },
  });
  table("#t-funnel", f, [
    { h: "Stage", k: "stage" }, { h: "Orders", k: "orders", f: int },
    { h: "% of placed", k: "pct_of_placed", f: (v) => pct(v, 2) }, { h: "% of previous step", k: "pct_of_previous", f: (v) => (v == null ? "" : pct(v, 2)) },
  ]);
}

// ---------- delivery ----------
function delivery() {
  const q = D.q10_delay_vs_review;
  const late = (r) => r.bucket_order >= 5;
  const split = (key, fmt) => [
    { name: "Early or on the promised day", rows: q.filter((r) => !late(r)), color: css("--s1") },
    { name: "Late", rows: q.filter(late), color: css("--late") },
  ].map((g) => ({
    type: "bar", name: g.name, x: g.rows.map((r) => r.delivery), y: g.rows.map((r) => r[key]),
    marker: { color: g.color }, text: g.rows.map((r) => fmt(r[key])), textposition: "outside", cliponaxis: false,
    textfont: { color: css("--ink"), size: 12 }, customdata: g.rows.map((r) => r.orders),
    hovertemplate: "%{x}<br><b>" + (key === "avg_review" ? "%{y:.2f} stars" : "%{y:.1f}% 1-star") + "</b> · %{customdata:,} orders<extra></extra>",
  }));
  const common = { showlegend: true, bargap: 0.6, xaxis: { showgrid: false, tickangle: -30 }, margin: { l: 8, r: 8, t: 36, b: 8 } };
  draw("c-delay", split("avg_review", (v) => v.toFixed(2)), { ...common, yaxis: { range: [0, 5.4], dtick: 1 } });
  draw("c-onestar", split("one_star_pct", (v) => `${v.toFixed(0)}%`), { ...common, yaxis: { range: [0, 80], ticksuffix: "%" } });
  table("#t-delay", q, [
    { h: "Delivery", k: "delivery" }, { h: "Orders", k: "orders", f: int }, { h: "Avg review", k: "avg_review", f: (v) => v.toFixed(2) },
    { h: "1-star", k: "one_star_pct", f: (v) => pct(v) }, { h: "5-star", k: "five_star_pct", f: (v) => pct(v) },
  ]);
  const [l, o] = ["First order late", "First order on time"].map((k) => D.q11_late_first_order_retention.find((r) => r.first_delivery === k));
  $("#late-take").textContent = `Shoppers whose first order arrived late came back ${(100 * (1 - l.came_back_180d_pct / o.came_back_180d_pct)).toFixed(0)}% less often within 180 days. The direction is clear but the sample is small: the gap is not statistically significant (two-proportion z-test, p ≈ 0.08), so treat it as a lead to test, not a proven effect.`;
  $("#late-facts").innerHTML = [
    [pct(o.came_back_180d_pct, 2), `came back · first order on time (${int(o.customers)} shoppers)`],
    [pct(l.came_back_180d_pct, 2), `came back · first order late (${int(l.customers)} shoppers)`],
    [o.avg_first_review.toFixed(2), "first review when on time"], [l.avg_first_review.toFixed(2), "first review when late"],
  ].map(([v, t]) => `<div><div class="v">${v}</div><div class="l">${t}</div></div>`).join("");

  const sc = D.q12_delivery_by_state;
  const lab = { SP: "top right", RJ: "top center", AL: "top center", AM: "middle left", RR: "bottom center", MA: "top center" };
  draw("c-late-review", [{
    type: "scatter", mode: "markers+text", x: sc.map((r) => r.late_pct), y: sc.map((r) => r.avg_review),
    text: sc.map((r) => (lab[r.state] ? STATES[r.state] : "")), textposition: sc.map((r) => lab[r.state] || "top center"), textfont: { color: css("--ink-2"), size: 11 },
    marker: { color: css("--s1"), size: sc.map((r) => 8 + 22 * Math.sqrt(r.orders / 41022)), line: { color: css("--surface"), width: 2 }, opacity: 0.9 },
    customdata: sc.map((r) => [STATES[r.state], r.avg_delivery_days, r.orders]),
    hovertemplate: "%{customdata[0]}<br>%{x:.1f}% late · %{y:.2f} stars<br>%{customdata[1]:.1f} days · %{customdata[2]:,} orders<extra></extra>",
  }], { xaxis: { title: { text: "Parcels later than promised" }, ticksuffix: "%", range: [0, 25] }, yaxis: { title: { text: "Average review" }, range: [3.5, 4.4] } });

  const s = [...D.q12_delivery_by_state].sort((a, b) => a.avg_delivery_days - b.avg_delivery_days);
  draw("c-states", [{
    type: "bar", orientation: "h", y: s.map((r) => `${STATES[r.state]} (${r.state})`), x: s.map((r) => r.avg_delivery_days),
    marker: { color: css("--s1") }, text: s.map((r) => `${r.avg_delivery_days.toFixed(1)} d`), textposition: "outside", cliponaxis: false,
    textfont: { color: css("--ink-2"), size: 11 },
    customdata: s.map((r) => [r.late_pct, r.avg_review, r.orders]),
    hovertemplate: "%{y}<br>%{x:.1f} days on average<br>%{customdata[0]:.1f}% late · %{customdata[1]:.2f} stars · %{customdata[2]:,} orders<extra></extra>",
  }], { xaxis: { title: { text: "Average days from purchase to delivery" }, range: [0, 34] }, yaxis: { showgrid: false, dtick: 1 }, bargap: 0.3 });
  table("#t-states", D.q12_delivery_by_state, [
    { h: "State", k: "state", f: (v) => `${STATES[v]} (${v})` }, { h: "Orders", k: "orders", f: int }, { h: "GMV", k: "gmv", f: money },
    { h: "Avg days", k: "avg_delivery_days", f: (v) => v.toFixed(1) }, { h: "Median days", k: "median_delivery_days" },
    { h: "Late", k: "late_pct", f: (v) => pct(v) }, { h: "Avg review", k: "avg_review", f: (v) => v.toFixed(2) },
  ]);
}

// ---------- segments ----------
function segments() {
  const q = [...D.q07_rfm_segments].sort((a, b) => a.revenue_pct - b.revenue_pct);
  const bar = (k, name, color) => ({
    type: "bar", orientation: "h", name, y: q.map((r) => r.segment), x: q.map((r) => r[k]), marker: { color },
    hovertemplate: `%{y}<br>${name}: <b>%{x:.1f}%</b><extra></extra>`,
  });
  draw("c-rfm", [bar("customers_pct", "Share of customers", css("--s1")), bar("revenue_pct", "Share of revenue", css("--s2"))], {
    barmode: "group", bargap: 0.3, bargroupgap: 0.08, showlegend: true, legend: { orientation: "h", x: 0, y: 1.12, traceorder: "normal" },
    xaxis: { ticksuffix: "%", range: [0, 32] }, yaxis: { showgrid: false }, margin: { l: 8, r: 8, t: 36, b: 8 },
  });
  table("#t-rfm", D.q07_rfm_segments, [
    { h: "Segment", k: "segment" }, { h: "Customers", k: "customers", f: int }, { h: "% customers", k: "customers_pct", f: (v) => pct(v) },
    { h: "Revenue", k: "revenue", f: money }, { h: "% revenue", k: "revenue_pct", f: (v) => pct(v) },
    { h: "Days since last order", k: "avg_recency_days", f: int }, { h: "Avg orders", k: "avg_orders", f: (v) => v.toFixed(2) },
  ]);
  table("#t-clv", D.q08_clv_by_segment, [
    { h: "Segment", k: "segment" }, { h: "Customers", k: "customers", f: int }, { h: "AOV", k: "aov", f: money },
    { h: "P(order) 12 mo", k: "p_order_next_12m_pct", f: (v) => pct(v) },
    { h: "CLV 12 mo", k: "clv_next_12m", f: (v) => `R$${v.toFixed(2)}` }, { h: "Total", k: "segment_value_next_12m", f: money },
  ]);
}

// ---------- sellers, categories, timing ----------
function sellers() {
  const p = D.q14_seller_pareto;
  const at = (t) => p.find((r) => r.cum_gmv_pct >= t);
  const p80 = at(80), p50 = at(50);
  $("#pareto-take").textContent = `${pct(p80.sellers_pct)} of sellers (${int(p80.seller_rank)} of ${int(p80.sellers)}) bring in 80% of GMV; the top ${pct(p50.sellers_pct)} bring in half.`;
  const ink2 = css("--ink-2");
  Plotly.react("c-pareto", [{
    x: p.map((r) => r.sellers_pct), y: p.map((r) => r.cum_gmv_pct), type: "scatter", mode: "lines",
    line: { color: css("--s1"), width: 2 }, hovertemplate: "Top %{x:.1f}% of sellers → %{y:.1f}% of GMV<extra></extra>",
  }], layout({
    xaxis: { ticksuffix: "%", title: { text: "Share of sellers, largest first" }, range: [0, 100] },
    yaxis: { ticksuffix: "%", range: [0, 102] },
    shapes: [
      { type: "line", x0: 0, x1: 100, y0: 80, y1: 80, line: { color: ink2, width: 1.5, dash: "6px,4px" } },
      { type: "line", x0: p80.sellers_pct, x1: p80.sellers_pct, y0: 0, y1: 80, line: { color: ink2, width: 1.5, dash: "6px,4px" } },
    ],
    annotations: [{ x: 100, y: 80, xanchor: "right", yanchor: "bottom", text: `80% of GMV · ${pct(p80.sellers_pct)} of sellers`, showarrow: false, font: { color: ink2, size: 12 } }],
  }), CONFIG);

  const h = D.q18_weekday_hour;
  const days = [1, 2, 3, 4, 5, 6, 0], names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
  const z = days.map((d) => Array.from({ length: 24 }, (_, hr) => h.find((r) => r.weekday === d && r.hour === hr)?.orders ?? 0));
  const seq = ramp("--seq");
  draw("c-hours", [{
    type: "heatmap", z, x: Array.from({ length: 24 }, (_, i) => i), y: names, xgap: 2, ygap: 2,
    colorscale: seq.map((c, i) => [i / (seq.length - 1), c]), showscale: false,
    hovertemplate: "%{y} %{x}:00 · <b>%{z:,} orders</b><extra></extra>",
  }], { xaxis: { title: { text: "Hour of day (Brasília time)" }, dtick: 3, showgrid: false }, yaxis: { autorange: "reversed", showgrid: false } });

  const FLAG = {
    Star: ["--good-text", "Star"], Steady: ["--axis", "Steady"],
    "Ships late": ["--s2", "Ships late"], "Fix first: big seller, poor reviews": ["--late", "Fix first: big, poor reviews"],
  };
  table("#t-sellers", D.q13_seller_scorecard, [
    { h: "Seller", k: "seller_id", f: (v) => `<code title="${v}">${v.slice(0, 8)}</code>` }, { h: "State", k: "seller_state" },
    { h: "GMV rank", k: "gmv_rank" }, { h: "Orders", k: "orders", f: int }, { h: "GMV", k: "gmv", f: money },
    { h: "Avg review", k: "avg_review", f: (v) => v.toFixed(2) }, { h: "Late", k: "late_pct", f: (v) => pct(v) },
    { h: "Score", k: "score", f: int },
    { h: "Flag", k: "flag", txt: true, f: (v) => `<span class="flag"><i style="background:${css(FLAG[v][0])}"></i>${FLAG[v][1]}</span>` },
  ]);
  table("#t-cats", D.q15_category_performance.slice(0, 15), [
    { h: "Category", k: "category", f: nice }, { h: "GMV", k: "gmv", f: money }, { h: "Share", k: "gmv_pct", f: (v) => pct(v) },
    { h: "Orders", k: "orders", f: int }, { h: "YoY growth", k: "yoy_growth_pct", f: (v) => (v == null ? "–" : `${v > 0 ? "+" : ""}${v.toFixed(0)}%`) },
    { h: "Avg review", k: "avg_review", f: (v) => v.toFixed(2) }, { h: "Late", k: "late_pct", f: (v) => pct(v) },
  ]);
}

function renderAll() { overview(); retention(); funnel(); delivery(); segments(); sellers(); }

async function main() {
  try {
    const saved = localStorage.getItem("shoplens-theme");
    if (saved) document.documentElement.dataset.theme = saved;
  } catch (_) { /* storage blocked: follow the OS theme */ }
  D = await (await fetch("data/metrics.json")).json();
  $("[data-k=repeat_customer_pct]").textContent = pct(D.q01_kpis[0].repeat_customer_pct);
  const sel = $("#state");
  const states = [...new Set(D.q19_state_monthly.map((r) => r.state))].sort((a, b) => STATES[a].localeCompare(STATES[b]));
  sel.insertAdjacentHTML("beforeend", states.map((s) => `<option value="${s}">${STATES[s]}</option>`).join(""));
  sel.addEventListener("change", overview);
  $("#theme").addEventListener("click", () => {
    const dark = getComputedStyle(document.documentElement).colorScheme.includes("dark");
    document.documentElement.dataset.theme = dark ? "light" : "dark";
    try { localStorage.setItem("shoplens-theme", document.documentElement.dataset.theme); } catch (_) { /* ignore */ }
    renderAll();
  });
  $("#built").textContent = `Data refreshed ${D.meta.built} on ${D.meta.engine === "duckdb" ? "DuckDB" : "PostgreSQL"}.`;
  renderAll();
}
window.addEventListener("DOMContentLoaded", main);
