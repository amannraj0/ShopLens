"""The warehouse builds, and the cleaning rules hold."""


def test_every_raw_row_is_loaded(sample_db):
    _, c = sample_db
    assert c["raw_orders"] == c["raw_customers"] == 2994  # one customer row per order in Olist
    assert c["fct_orders"] == c["raw_orders"]
    assert c["fct_order_items"] == c["raw_order_items"]


def test_one_review_per_order(sample_db):
    import duckdb

    con = duckdb.connect(str(sample_db[0]), read_only=True)
    dupes = con.execute("SELECT COUNT(*) FROM (SELECT order_id FROM stg_reviews GROUP BY 1 HAVING COUNT(*) > 1)").fetchone()[0]
    assert dupes == 0


def test_order_seq_starts_at_one_per_shopper(sample_db):
    import duckdb

    con = duckdb.connect(str(sample_db[0]), read_only=True)
    bad = con.execute("""
        SELECT COUNT(*) FROM (
            SELECT customer_unique_id, MIN(order_seq) AS lo, MAX(order_seq) AS hi, COUNT(*) AS n
            FROM fct_orders WHERE is_valid GROUP BY 1
        ) WHERE lo <> 1 OR hi <> n
    """).fetchone()[0]
    assert bad == 0


def test_gmv_excludes_invalid_orders(sample_db):
    import duckdb

    con = duckdb.connect(str(sample_db[0]), read_only=True)
    assert con.execute("SELECT SUM(gmv) FROM fct_orders WHERE NOT is_valid").fetchone()[0] == 0


def test_every_shopper_gets_one_segment(sample_db):
    import duckdb

    con = duckdb.connect(str(sample_db[0]), read_only=True)
    n_rfm, n_seg = con.execute("SELECT COUNT(*), COUNT(segment) FROM mart_rfm").fetchone()
    assert n_rfm == n_seg > 0
