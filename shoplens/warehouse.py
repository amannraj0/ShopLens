"""Build the ShopLens warehouse on DuckDB (default) or PostgreSQL.

The same SQL files run on both engines; only the bulk load differs, because
each engine has its own COPY. Usage:

    python -m shoplens.warehouse                       # DuckDB file at data/shoplens.duckdb
    python -m shoplens.warehouse --engine postgres     # uses $DATABASE_URL
"""
from __future__ import annotations

import argparse
import os
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SQL = ROOT / "sql"
RAW_DIR = Path(os.environ.get("OLIST_DIR", ROOT / "data" / "raw"))

# raw table -> CSV file name in the Olist release
TABLES = {
    "raw_orders": "olist_orders_dataset.csv",
    "raw_order_items": "olist_order_items_dataset.csv",
    "raw_order_payments": "olist_order_payments_dataset.csv",
    "raw_order_reviews": "olist_order_reviews_dataset.csv",
    "raw_customers": "olist_customers_dataset.csv",
    "raw_sellers": "olist_sellers_dataset.csv",
    "raw_products": "olist_products_dataset.csv",
    "raw_category_translation": "product_category_name_translation.csv",
}
BUILD_FILES = ["00_raw_schema.sql", "01_staging.sql", "02_marts.sql", "03_rfm.sql"]


def split_sql(text: str) -> list[str]:
    """Split a SQL file into statements (our files never put ';' inside strings)."""
    lines = [ln for ln in text.splitlines() if not ln.strip().startswith("--")]
    return [s.strip() for s in "\n".join(lines).split(";") if s.strip()]


class Engine:
    """A tiny common interface over DuckDB and psycopg connections."""

    name: str

    def execute(self, sql: str) -> None: ...
    def query(self, sql: str) -> tuple[list[str], list[tuple]]: ...
    def load_csv(self, table: str, path: Path) -> None: ...
    def close(self) -> None: ...


class DuckDBEngine(Engine):
    name = "duckdb"

    def __init__(self, path: str | Path = ROOT / "data" / "shoplens.duckdb"):
        import duckdb

        self.con = duckdb.connect(str(path))

    def execute(self, sql: str) -> None:
        self.con.execute(sql)

    def query(self, sql: str):
        cur = self.con.execute(sql)
        cols = [d[0] for d in cur.description]
        return cols, cur.fetchall()

    def load_csv(self, table: str, path: Path) -> None:
        self.con.execute(f"COPY {table} FROM '{path.as_posix()}' (HEADER, DELIMITER ',', QUOTE '\"')")

    def close(self) -> None:
        self.con.close()


class PostgresEngine(Engine):
    name = "postgres"

    def __init__(self, url: str | None = None):
        import psycopg

        self.con = psycopg.connect(url or os.environ["DATABASE_URL"], autocommit=True)

    def execute(self, sql: str) -> None:
        self.con.execute(sql)

    def query(self, sql: str):
        cur = self.con.execute(sql)
        cols = [d.name for d in cur.description]
        return cols, cur.fetchall()

    def load_csv(self, table: str, path: Path) -> None:
        with self.con.cursor() as cur, open(path, "rb") as fh:
            with cur.copy(f"COPY {table} FROM STDIN WITH (FORMAT csv, HEADER true)") as cp:
                while chunk := fh.read(1 << 20):
                    cp.write(chunk)

    def close(self) -> None:
        self.con.close()


def connect(engine: str = "duckdb", **kw) -> Engine:
    return DuckDBEngine(**kw) if engine == "duckdb" else PostgresEngine(**kw)


def build(eng: Engine, raw_dir: Path = RAW_DIR, verbose: bool = True) -> dict[str, int]:
    """Create raw tables, load the CSVs, then build staging views and marts."""
    t0 = time.perf_counter()
    for stmt in split_sql((SQL / "00_raw_schema.sql").read_text()):
        eng.execute(stmt)
    for table, fname in TABLES.items():
        path = raw_dir / fname
        if not path.exists():
            raise FileNotFoundError(f"{path} is missing - run `python scripts/get_data.py` first")
        eng.load_csv(table, path)
    for f in BUILD_FILES[1:]:
        for stmt in split_sql((SQL / f).read_text()):
            eng.execute(stmt)
    counts = {}
    for t in [*TABLES, "fct_orders", "fct_order_items", "dim_customers", "dim_sellers", "mart_rfm"]:
        counts[t] = eng.query(f"SELECT COUNT(*) FROM {t}")[1][0][0]
    if verbose:
        width = max(map(len, counts))
        for t, n in counts.items():
            print(f"  {t:<{width}}  {n:>9,}")
        print(f"built on {eng.name} in {time.perf_counter() - t0:.1f}s")
    return counts


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--engine", choices=["duckdb", "postgres"], default="duckdb")
    ap.add_argument("--raw-dir", type=Path, default=RAW_DIR)
    args = ap.parse_args()
    eng = connect(args.engine)
    try:
        build(eng, args.raw_dir)
    finally:
        eng.close()


if __name__ == "__main__":
    main()
