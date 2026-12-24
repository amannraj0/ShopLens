import os
from pathlib import Path

import pytest

from shoplens.run import run_all
from shoplens.warehouse import ROOT, build, connect

FIXTURES = Path(__file__).parent / "fixtures"
FULL = ROOT / "data" / "raw"


@pytest.fixture(scope="session")
def sample_db(tmp_path_factory):
    """A DuckDB warehouse built from the 3% fixture sample."""
    path = tmp_path_factory.mktemp("db") / "sample.duckdb"
    eng = connect("duckdb", path=path)
    counts = build(eng, FIXTURES, verbose=False)
    eng.close()
    return path, counts


@pytest.fixture(scope="session")
def sample_results(sample_db, tmp_path_factory):
    path, _ = sample_db
    out = tmp_path_factory.mktemp("results")
    return run_all("duckdb", out, write_json=False, path=path)


def postgres_url():
    return os.environ.get("DATABASE_URL")
