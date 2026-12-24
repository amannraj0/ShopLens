.PHONY: data build run notebook memo test all

data:      ## download the Olist CSVs into data/raw
	python scripts/get_data.py
build:     ## build the warehouse (DuckDB)
	python -m shoplens.warehouse
run:       ## run all 20 queries -> results/ and docs/data/metrics.json
	python -m shoplens.run
notebook:  ## execute notebooks/analysis.ipynb
	python scripts/build_notebook.py
memo:      ## render reports/insights-memo.pdf
	python scripts/build_memo.py
test:
	pytest -q
all: data build run notebook memo test
