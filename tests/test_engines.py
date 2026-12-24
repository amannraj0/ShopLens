"""The same SQL gives identical answers on DuckDB and PostgreSQL.

Skipped unless DATABASE_URL points at a PostgreSQL database (CI provides one).
"""
import pytest

from shoplens.run import run_all
from shoplens.warehouse import build, connect

from .conftest import FIXTURES, postgres_url


@pytest.mark.skipif(not postgres_url(), reason="set DATABASE_URL to run against PostgreSQL")
def test_postgres_matches_duckdb(sample_results, tmp_path):
    eng = connect("postgres")
    build(eng, FIXTURES, verbose=False)
    eng.close()
    pg = run_all("postgres", tmp_path, write_json=False)
    for name, rows in sample_results.items():
        key = lambda r: tuple(str(v) for v in r.values())  # noqa: E731
        assert sorted(pg[name], key=key) == sorted(rows, key=key), name
