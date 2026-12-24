"""Cut a small, deterministic sample of the real data for the unit tests.

Keeps every order (and its items, payments, reviews) of ~3% of shoppers,
chosen by a hash of customer_unique_id so the sample never changes.

    python scripts/make_fixture.py
"""

import hashlib
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
SRC, DST = ROOT / "data" / "raw", ROOT / "tests" / "fixtures"
DST.mkdir(parents=True, exist_ok=True)
read = lambda f: pd.read_csv(SRC / f, dtype=str, keep_default_na=False)  # noqa: E731

cust = read("olist_customers_dataset.csv")
keep = cust.customer_unique_id.map(lambda u: int(hashlib.md5(u.encode()).hexdigest()[:6], 16) % 100 < 3)
cust = cust[keep]
orders = read("olist_orders_dataset.csv")
orders = orders[orders.customer_id.isin(cust.customer_id)]
items = read("olist_order_items_dataset.csv")
items = items[items.order_id.isin(orders.order_id)]
pay = read("olist_order_payments_dataset.csv")
pay = pay[pay.order_id.isin(orders.order_id)]
rev = read("olist_order_reviews_dataset.csv")
rev = rev[rev.order_id.isin(orders.order_id)]
sellers = read("olist_sellers_dataset.csv")
sellers = sellers[sellers.seller_id.isin(items.seller_id)]
products = read("olist_products_dataset.csv")
products = products[products.product_id.isin(items.product_id)]
frames = {
    "olist_customers_dataset.csv": cust,
    "olist_orders_dataset.csv": orders,
    "olist_order_items_dataset.csv": items,
    "olist_order_payments_dataset.csv": pay,
    "olist_order_reviews_dataset.csv": rev,
    "olist_sellers_dataset.csv": sellers,
    "olist_products_dataset.csv": products,
    "product_category_name_translation.csv": read("product_category_name_translation.csv"),
}
for name, df in frames.items():
    df.to_csv(DST / name, index=False)
    print(f"{name:<42} {len(df):>6}")
