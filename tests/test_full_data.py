"""Pinned headline numbers on the full dataset, so a change to the SQL that moves
a published number fails loudly. Skipped when data/raw is not downloaded."""
import pytest

from shoplens.run import run_all
from shoplens.warehouse import build, connect

from .conftest import FULL


@pytest.mark.skipif(not (FULL / "olist_orders_dataset.csv").exists(), reason="run scripts/get_data.py first")
def test_published_numbers(tmp_path):
    path = tmp_path / "full.duckdb"
    eng = connect("duckdb", path=path)
    build(eng, FULL, verbose=False)
    eng.close()
    r = run_all("duckdb", tmp_path, write_json=False, path=path)
    k = r["q01_kpis"][0]
    assert (k["orders"], k["customers"], k["gmv"]) == (97910, 94707, 15688396.64)
    assert (k["repeat_customer_pct"], k["late_rate_pct"], k["avg_review"]) == (3.04, 6.79, 4.12)
    t = r["q05_repeat_timing"][0]
    assert (t["second_orders"], t["same_day_pct"]) == (2888, 30.1)
    p80 = next(x for x in r["q14_seller_pareto"] if x["cum_gmv_pct"] >= 80)
    assert (p80["seller_rank"], p80["sellers"]) == (556, 3029)
