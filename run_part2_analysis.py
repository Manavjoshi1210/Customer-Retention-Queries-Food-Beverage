"""Execute Part 2 Customer Retention Analysis SQL scripts against cloud_kitchen.db,
export every query output table to CSV under part2_outputs/, and print summaries.

Usage:
    python run_part2_analysis.py
"""

from __future__ import annotations

import csv
import re
import sqlite3
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
DB_PATH = BASE_DIR / "cloud_kitchen.db"
SQL_DIR = BASE_DIR / "sql"
OUT_DIR = BASE_DIR / "part2_outputs"

SQL_FILES = [
    "05_churn_analysis.sql",
    "06_repeat_purchase_analysis.sql",
    "07_cohort_retention_analysis.sql",
]


def parse_named_queries(sql_path: Path) -> list[tuple[str, str, str]]:
    text = sql_path.read_text(encoding="utf-8")
    pattern = re.compile(
        r"-- QUERY_ID:\s*(\S+)\s*\n-- TITLE:\s*(.+?)\n(.*?)(?=\n-- QUERY_ID:|\Z)",
        re.DOTALL,
    )
    queries: list[tuple[str, str, str]] = []
    for match in pattern.finditer(text):
        qid = match.group(1).strip()
        title = match.group(2).strip()
        sql = match.group(3).strip().rstrip(";").strip()
        queries.append((qid, title, sql))
    return queries


def format_md_table(headers: list[str], rows: list[tuple], max_rows: int = 25) -> str:
    shown = rows[:max_rows]
    lines = [
        "| " + " | ".join(headers) + " |",
        "| " + " | ".join(["---"] * len(headers)) + " |",
    ]
    for row in shown:
        vals = ["—" if v is None else str(v) for v in row]
        lines.append("| " + " | ".join(vals) + " |")
    if len(rows) > max_rows:
        lines.append(f"\n*Showing top {max_rows} of {len(rows)} rows — full table exported to CSV.*")
    return "\n".join(lines)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(DB_PATH)
    conn.execute("PRAGMA foreign_keys = ON;")
    cur = conn.cursor()

    summary_lines: list[str] = []
    try:
        for fname in SQL_FILES:
            sql_path = SQL_DIR / fname
            queries = parse_named_queries(sql_path)
            print(f"\n{'=' * 78}\nFILE: {fname} ({len(queries)} queries)\n{'=' * 78}")
            for qid, title, sql in queries:
                cur.execute(sql)
                headers = [d[0] for d in cur.description]
                rows = cur.fetchall()

                csv_path = OUT_DIR / f"{qid}.csv"
                with csv_path.open("w", newline="", encoding="utf-8") as f:
                    writer = csv.writer(f)
                    writer.writerow(headers)
                    writer.writerows(rows)

                print(f"\n[{qid}] {title} ({len(rows)} rows -> {csv_path.name})")
                max_show = 20 if qid.endswith("_list") else (15 if qid.endswith("_long") else 30)
                print(format_md_table(headers, rows, max_rows=max_show))

                summary_lines.append(f"## {qid} — {title} ({len(rows)} rows)\n")
                summary_lines.append(format_md_table(headers, rows, max_rows=100 if not qid.endswith("_long") else 20))
                summary_lines.append("\n")
    finally:
        conn.close()

    (OUT_DIR / "_raw_markdown_tables.md").write_text("\n".join(summary_lines), encoding="utf-8")
    print(f"\nDone. Exported CSV tables to {OUT_DIR}")


if __name__ == "__main__":
    main()
