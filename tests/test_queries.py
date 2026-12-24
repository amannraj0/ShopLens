"""Each analysis query runs, and the queries agree with each other."""
import math

from shoplens.run import QUERIES


def close(a, b, tol=0.02):
    return math.isclose(float(a), float(b), abs_tol=tol)


def test_all_queries_run(sample_results):
    assert len(sample_results) == len(QUERIES) == 20
    assert all(rows for rows in sample_results.values()), "every query returns rows"


def test_no_data_quality_errors(sample_results):
    errors = [r for r in sample_results["q20_data_quality"] if r["severity"] == "error" and r["failing_rows"]]
    assert errors == []


def test_monthly_gmv_adds_up_to_kpi(sample_results):
    kpi = sample_results["q01_kpis"][0]
    assert close(sum(r["gmv"] for r in sample_results["q02_monthly_gmv"]), kpi["gmv"], tol=0.2)
    assert sum(r["orders"] for r in sample_results["q02_monthly_gmv"]) == kpi["orders"]


def test_state_breakdown_adds_up_to_kpi(sample_results):
    kpi = sample_results["q01_kpis"][0]
    rows = sample_results["q19_state_monthly"]
    assert close(sum(r["gmv"] for r in rows), kpi["gmv"], tol=1.0)
    assert sum(r["orders"] for r in rows) == kpi["orders"]


def test_cohorts_start_at_100(sample_results):
    zero = [r for r in sample_results["q04_cohort_retention"] if r["month_number"] == 0]
    assert zero and all(r["retention_pct"] == 100 for r in zero)
    assert all(0 <= r["retention_pct"] <= 100 for r in sample_results["q04_cohort_retention"])


def test_funnel_never_grows(sample_results):
    orders = [r["orders"] for r in sample_results["q09_order_funnel"]]
    assert orders == sorted(orders, reverse=True)


def test_segments_cover_everyone(sample_results):
    seg = sample_results["q07_rfm_segments"]
    assert close(sum(r["customers_pct"] for r in seg), 100, tol=0.1)
    assert close(sum(r["revenue_pct"] for r in seg), 100, tol=0.1)
    grid = sample_results["q06_rfm_grid"]
    assert sum(r["customers"] for r in grid) == sum(r["customers"] for r in seg)


def test_pareto_ends_at_100(sample_results):
    curve = sample_results["q14_seller_pareto"]
    assert close(curve[-1]["cum_gmv_pct"], 100)
    assert all(a["cum_gmv_pct"] <= b["cum_gmv_pct"] for a, b in zip(curve, curve[1:], strict=False))


def test_delay_buckets_cover_reviewed_deliveries(sample_results):
    buckets = sample_results["q10_delay_vs_review"]
    assert [r["bucket_order"] for r in buckets] == sorted(r["bucket_order"] for r in buckets)
    assert all(1 <= r["avg_review"] <= 5 for r in buckets)
