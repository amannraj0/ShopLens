"""Download the Olist dataset into data/raw/.

The CSVs come from Olist's own GitHub repository (olist/work-at-olist-data,
MIT licence), which publishes the same files as the Kaggle release
(olistbr/brazilian-ecommerce). No Kaggle account or API key is needed.

    python scripts/get_data.py
"""
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = "https://github.com/olist/work-at-olist-data.git"
ROOT = Path(__file__).resolve().parent.parent
DEST = ROOT / "data" / "raw"
NEEDED = [
    "olist_orders_dataset.csv", "olist_order_items_dataset.csv", "olist_order_payments_dataset.csv",
    "olist_order_reviews_dataset.csv", "olist_customers_dataset.csv", "olist_sellers_dataset.csv",
    "olist_products_dataset.csv", "product_category_name_translation.csv",
]


def main() -> None:
    if all((DEST / f).exists() for f in NEEDED):
        print(f"data already in {DEST.relative_to(ROOT)}")
        return
    DEST.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        run = lambda *a: subprocess.run(["git", *a], cwd=tmp, check=True, capture_output=True)  # noqa: E731
        run("clone", "--depth", "1", "--filter=blob:none", "--no-checkout", REPO, "olist")
        repo = Path(tmp) / "olist"
        subprocess.run(["git", "checkout", "HEAD", "--", *[f"datasets/{f}" for f in NEEDED]],
                       cwd=repo, check=True, capture_output=True)
        for f in NEEDED:
            shutil.copy(repo / "datasets" / f, DEST / f)
    print(f"downloaded {len(NEEDED)} files to {DEST.relative_to(ROOT)}")


if __name__ == "__main__":
    sys.exit(main())
