"""
Weekly refresh: load the extract, rebuild the SQL layers, regenerate the report.

    python build.py

Folder layout this expects:

    data/              the CSVs from the client extract
    sql/staging/       one cleaning query per source table   (01_..., 02_...)
    sql/marts/         one query per business question       (q1_..., q2_..., q3_...)
    report.py          builds the dashboard / HTML report from the mart tables
"""

from pathlib import Path

from load import load
import db

ROOT = Path(__file__).parent


def main() -> None:
    print("1. Loading raw CSVs")
    load(ROOT / "data", ROOT / db.DB_PATH).close()

    print("2. Building staging layer")
    db.run_sql_folder(ROOT / "sql" / "staging")

    print("3. Building marts")
    db.run_sql_folder(ROOT / "sql" / "marts")

    report = ROOT / "report.py"
    if report.exists():
        print("4. Building report")
        import report as r  # noqa: F401  (your report.py runs on import or exposes main())
        if hasattr(r, "main"):
            r.main()
    else:
        print("4. (no report.py yet - skipping)")

    print("Done.")


if __name__ == "__main__":
    main()
