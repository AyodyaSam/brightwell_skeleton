"""
Small helpers for working with the Brightwell DuckDB database
from a script or a notebook.

    from db import q, run_sql_file, describe

    q("SELECT * FROM DIM_RETAILER")            # returns a pandas DataFrame
    describe("DIM_PRODUCT_HISTORY")            # columns, types, nulls, distincts
    run_sql_file("sql/staging/stg_history.sql")
"""

from pathlib import Path

import duckdb
import pandas as pd

DB_PATH = "brightwell.duckdb"

_con = None


def con() -> duckdb.DuckDBPyConnection:
    global _con
    if _con is None:
        _con = duckdb.connect(DB_PATH)
    return _con


def q(sql: str) -> pd.DataFrame:
    """Run a query and return the result as a DataFrame."""
    return con().execute(sql).df()


def run_sql_file(path: str | Path) -> None:
    """Run every statement in a .sql file (e.g. CREATE OR REPLACE VIEW ...)."""
    con().execute(Path(path).read_text())


def run_sql_folder(folder: str | Path) -> None:
    """Run every .sql file in a folder, in filename order (prefix files 01_, 02_ ...)."""
    for f in sorted(Path(folder).glob("*.sql")):
        print(f"  running {f}")
        run_sql_file(f)


def describe(table: str) -> pd.DataFrame:
    """Quick look at a table: column types plus DuckDB's SUMMARIZE stats."""
    return q(f"SUMMARIZE {table}")


def tables() -> pd.DataFrame:
    """List tables and views in the database."""
    return q("SELECT table_name, table_type FROM information_schema.tables ORDER BY 1")
