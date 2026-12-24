"""Run every analysis query and save the results.

    python -m shoplens.run                    # DuckDB
    python -m shoplens.run --engine postgres  # same queries on PostgreSQL

Writes one CSV per query to results/ and a single JSON file the dashboard
reads (docs/data/metrics.json).
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import decimal
import json
import time
from pathlib import Path

from .warehouse import ROOT, SQL, connect, split_sql

QUERIES = sorted((SQL / "analysis").glob("q*.sql"))
RESULTS = ROOT / "results"
DASH_JSON = ROOT / "docs" / "data" / "metrics.json"


def _plain(v):
    if isinstance(v, decimal.Decimal):
        return float(v)
    if isinstance(v, (dt.date, dt.datetime)):
        return v.isoformat()[:10]
    return v


def run_all(engine: str = "duckdb", out: Path = RESULTS, write_json: bool = True, **kw) -> dict[str, list[dict]]:
    eng = connect(engine, **kw)
    results: dict[str, list[dict]] = {}
    try:
        for path in QUERIES:
            t0 = time.perf_counter()
            (stmt,) = split_sql(path.read_text())
            cols, rows = eng.query(stmt)
            results[path.stem] = [dict(zip(cols, map(_plain, r), strict=True)) for r in rows]
            print(f"  {path.stem:<34} {len(rows):>6} rows  {1000 * (time.perf_counter() - t0):7.1f} ms")
    finally:
        eng.close()

    out.mkdir(exist_ok=True)
    for name, rows in results.items():
        with open(out / f"{name}.csv", "w", newline="") as fh:
            if rows:
                w = csv.DictWriter(fh, fieldnames=list(rows[0]))
                w.writeheader()
                w.writerows(rows)
    if write_json:
        DASH_JSON.parent.mkdir(parents=True, exist_ok=True)
        skip = {"q13_seller_scorecard"}  # trimmed below: 800 sellers is too much for the page
        payload = {k: v for k, v in results.items() if k not in skip}
        payload["q13_seller_scorecard"] = results["q13_seller_scorecard"][:40]
        payload["q14_seller_pareto"] = _thin_pareto(results["q14_seller_pareto"])
        payload["meta"] = {"engine": engine, "built": dt.date.today().isoformat(),
                           "window": ["2017-01-01", "2018-08-31"]}
        DASH_JSON.write_text(json.dumps(payload, separators=(",", ":")))
    return results


def _thin_pareto(rows: list[dict]) -> list[dict]:
    """Keep ~200 points of the 3,000-seller curve: enough to draw it smoothly."""
    step = max(1, len(rows) // 200)
    return [r for i, r in enumerate(rows) if i % step == 0 or i == len(rows) - 1]


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--engine", choices=["duckdb", "postgres"], default="duckdb")
    ap.add_argument("--out", type=Path, default=RESULTS)
    args = ap.parse_args()
    run_all(args.engine, args.out, write_json=args.out == RESULTS)


if __name__ == "__main__":
    main()
