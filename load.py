"""
Load the Brightwell CSVs into a local DuckDB database.

Usage:
    python load.py                # loads data/*.csv into brightwell.duckdb
    python load.py --data path/to/data --db other.duckdb

Each CSV becomes a table with the same name as the file (e.g. DIM_PRODUCT_HISTORY).
Re-running replaces the tables, so this is safe to run every week on a fresh extract.
"""

import argparse
from pathlib import Path

import duckdb

# Columns whose types we don't want DuckDB to guess.
# EAN must stay text so leading zeros aren't lost.
TYPE_OVERRIDES = {
    "DIM_ACCOUNT_PRODUCT": {"EAN": "VARCHAR"},
}


def load(data_dir: Path, db_path: Path) -> duckdb.DuckDBPyConnection:
    csvs = sorted(data_dir.glob("*.csv"))
    if not csvs:
        raise FileNotFoundError(f"No CSV files found in {data_dir.resolve()}")

    con = duckdb.connect(str(db_path))
    for csv in csvs:
        table = csv.stem.upper()
        overrides = TYPE_OVERRIDES.get(table)
        types_arg = ""
        if overrides:
            pairs = ", ".join(f"'{col}': '{typ}'" for col, typ in overrides.items())
            types_arg = f", types = {{{pairs}}}"

        con.execute(f"""
            CREATE OR REPLACE TABLE {table} AS
            SELECT * FROM read_csv('{csv.as_posix()}', header = true{types_arg})
        """)
        n = con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        print(f"  {table:<34} {n:>7,} rows")

    return con


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--data", default="data", type=Path)
    parser.add_argument("--db", default="brightwell.duckdb", type=Path)
    args = parser.parse_args()

    print(f"Loading {args.data}/ into {args.db}")
    load(args.data, args.db).close()
    print("Done.")
