"""Build the cloud_kitchen SQLite database, generate realistic synthetic CSVs,
emit SQL INSERT script (03_load_data.sql), load data, and run verification SQL.

Usage:
    python build_database.py
"""

from __future__ import annotations

import csv
import datetime as dt
import random
import sqlite3
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
DATA_DIR = BASE_DIR / "data"
SQL_DIR = BASE_DIR / "sql"
DB_PATH = BASE_DIR / "cloud_kitchen.db"
VERIFY_OUT = BASE_DIR / "verification_results.txt"

SEED = 42
ANALYSIS_END = dt.date(2026, 12, 20)


def sql_literal(value: object) -> str:
    if value is None:
        return "NULL"
    if isinstance(value, (int, float)):
        return str(value)
    escaped = str(value).replace("'", "''")
    return f"'{escaped}'"


def generate_regions() -> list[dict]:
    return [
        {
            "region_id": 1,
            "region_name": "North",
            "state_cluster": "Delhi NCR & Punjab",
            "manager_name": "Rohan Malhotra",
            "launch_date": "2024-03-15",
        },
        {
            "region_id": 2,
            "region_name": "South",
            "state_cluster": "Karnataka & Tamil Nadu",
            "manager_name": "Kavya Nair",
            "launch_date": "2024-01-10",
        },
        {
            "region_id": 3,
            "region_name": "East",
            "state_cluster": "West Bengal & Odisha",
            "manager_name": "Sourav Banerjee",
            "launch_date": "2024-07-01",
        },
        {
            "region_id": 4,
            "region_name": "West",
            "state_cluster": "Maharashtra & Gujarat",
            "manager_name": "Neha Deshmukh",
            "launch_date": "2023-11-20",
        },
    ]


def generate_outlets() -> list[dict]:
    return [
        # North (region 1)
        {
            "outlet_id": 1,
            "outlet_code": "CK-N01",
            "outlet_name": "Gurugram CyberHub Kitchen",
            "city": "Gurugram",
            "region_id": 1,
            "cuisine_focus": "North Indian Bowls",
            "kitchen_capacity_per_hr": 85,
            "opened_date": "2024-03-15",
            "is_active": 1,
        },
        {
            "outlet_id": 2,
            "outlet_code": "CK-N02",
            "outlet_name": "Noida Sector 62 Kitchen",
            "city": "Noida",
            "region_id": 1,
            "cuisine_focus": "Biryani & Kebabs",
            "kitchen_capacity_per_hr": 70,
            "opened_date": "2024-05-01",
            "is_active": 1,
        },
        {
            "outlet_id": 3,
            "outlet_code": "CK-N03",
            "outlet_name": "South Delhi Malviya Kitchen",
            "city": "New Delhi",
            "region_id": 1,
            "cuisine_focus": "Asian Express",
            "kitchen_capacity_per_hr": 75,
            "opened_date": "2024-08-12",
            "is_active": 1,
        },
        # South (region 2)
        {
            "outlet_id": 4,
            "outlet_code": "CK-S01",
            "outlet_name": "Indiranagar Central Kitchen",
            "city": "Bengaluru",
            "region_id": 2,
            "cuisine_focus": "Healthy Salads & Bowls",
            "kitchen_capacity_per_hr": 90,
            "opened_date": "2024-01-10",
            "is_active": 1,
        },
        {
            "outlet_id": 5,
            "outlet_code": "CK-S02",
            "outlet_name": "Whitefield TechPark Kitchen",
            "city": "Bengaluru",
            "region_id": 2,
            "cuisine_focus": "Continental & Wraps",
            "kitchen_capacity_per_hr": 80,
            "opened_date": "2024-04-20",
            "is_active": 1,
        },
        {
            "outlet_id": 6,
            "outlet_code": "CK-S03",
            "outlet_name": "Adyar Coastal Kitchen",
            "city": "Chennai",
            "region_id": 2,
            "cuisine_focus": "South Indian Tiffin & Meals",
            "kitchen_capacity_per_hr": 65,
            "opened_date": "2024-09-05",
            "is_active": 1,
        },
        # East (region 3)
        {
            "outlet_id": 7,
            "outlet_code": "CK-E01",
            "outlet_name": "Salt Lake Sector V Kitchen",
            "city": "Kolkata",
            "region_id": 3,
            "cuisine_focus": "Biryani & Rolls",
            "kitchen_capacity_per_hr": 70,
            "opened_date": "2024-07-01",
            "is_active": 1,
        },
        {
            "outlet_id": 8,
            "outlet_code": "CK-E02",
            "outlet_name": "Park Street Hub Kitchen",
            "city": "Kolkata",
            "region_id": 3,
            "cuisine_focus": "Asian Express",
            "kitchen_capacity_per_hr": 60,
            "opened_date": "2024-10-15",
            "is_active": 1,
        },
        {
            "outlet_id": 9,
            "outlet_code": "CK-E03",
            "outlet_name": "Patia Infocity Kitchen",
            "city": "Bhubaneswar",
            "region_id": 3,
            "cuisine_focus": "North Indian Bowls",
            "kitchen_capacity_per_hr": 55,
            "opened_date": "2025-01-18",
            "is_active": 1,
        },
        # West (region 4)
        {
            "outlet_id": 10,
            "outlet_code": "CK-W01",
            "outlet_name": "Andheri West Hub Kitchen",
            "city": "Mumbai",
            "region_id": 4,
            "cuisine_focus": "Healthy Salads & Bowls",
            "kitchen_capacity_per_hr": 95,
            "opened_date": "2023-11-20",
            "is_active": 1,
        },
        {
            "outlet_id": 11,
            "outlet_code": "CK-W02",
            "outlet_name": "Hinjewadi Phase 2 Kitchen",
            "city": "Pune",
            "region_id": 4,
            "cuisine_focus": "Continental & Wraps",
            "kitchen_capacity_per_hr": 80,
            "opened_date": "2024-02-14",
            "is_active": 1,
        },
        {
            "outlet_id": 12,
            "outlet_code": "CK-W03",
            "outlet_name": "SG Highway Kitchen",
            "city": "Ahmedabad",
            "region_id": 4,
            "cuisine_focus": "Desserts & Beverages",
            "kitchen_capacity_per_hr": 65,
            "opened_date": "2024-06-10",
            "is_active": 1,
        },
    ]


def generate_customers(rng: random.Random, n_customers: int = 600) -> list[dict]:
    first_names = [
        "Aarav", "Vivaan", "Aditya", "Arjun", "Reyansh", "Kabir", "Rohan", "Siddharth",
        "Karan", "Vikram", "Nikhil", "Varun", "Pranav", "Ishaan", "Ananya", "Diya",
        "Aadhya", "Saanvi", "Meera", "Priya", "Sneha", "Neha", "Riya", "Pooja",
        "Shreya", "Tanvi", "Ishita", "Nandini", "Kritika", "Aditi", "Rahul", "Manish",
        "Deepak", "Suresh", "Ankita", "Divya", "Harsh", "Kunal", "Swati", "Tanya",
    ]
    last_names = [
        "Sharma", "Verma", "Patel", "Mehta", "Gupta", "Reddy", "Nair", "Iyer",
        "Rao", "Kulkarni", "Joshi", "Desai", "Singh", "Kapoor", "Malhotra", "Bhatia",
        "Chatterjee", "Banerjee", "Sen", "Das", "Mishra", "Pandey", "Khanna", "Agarwal",
        "Bansal", "Jain", "Thakur", "Menon", "Pillai", "Chowdhury", "Bose", "Ghosh",
    ]
    region_weights = [
        (1, 0.26),  # North
        (2, 0.28),  # South
        (3, 0.18),  # East
        (4, 0.28),  # West
    ]
    customer_types = ["Individual", "Corporate", "Subscription"]
    type_weights = [0.55, 0.20, 0.25]

    signup_start = dt.date(2026, 1, 1)
    signup_end = dt.date(2026, 10, 31)
    total_days = (signup_end - signup_start).days

    customers: list[dict] = []
    used_emails: set[str] = set()
    used_phones: set[str] = set()

    for cid in range(1, n_customers + 1):
        fname = rng.choice(first_names)
        lname = rng.choice(last_names)
        full_name = f"{fname} {lname}"

        email_base = f"{fname.lower()}.{lname.lower()}"
        email = f"{email_base}{cid}@example.com"
        while email in used_emails:
            email = f"{email_base}{cid}_{rng.randint(10, 99)}@example.com"
        used_emails.add(email)

        phone = f"+91-{rng.randint(70000, 99999)}{rng.randint(10000, 99999)}"
        while phone in used_phones:
            phone = f"+91-{rng.randint(70000, 99999)}{rng.randint(10000, 99999)}"
        used_phones.add(phone)

        region_id = rng.choices(
            [r for r, _ in region_weights],
            weights=[w for _, w in region_weights],
            k=1,
        )[0]
        cust_type = rng.choices(customer_types, weights=type_weights, k=1)[0]

        if cust_type == "Corporate":
            channel = rng.choices(
                ["Corporate Sales", "Website", "Referral"],
                weights=[0.70, 0.20, 0.10],
                k=1,
            )[0]
        elif cust_type == "Subscription":
            channel = rng.choices(
                ["Direct App", "Referral", "Website", "Food Aggregator"],
                weights=[0.55, 0.22, 0.15, 0.08],
                k=1,
            )[0]
        else:
            channel = rng.choices(
                ["Food Aggregator", "Direct App", "Website", "Referral"],
                weights=[0.42, 0.32, 0.14, 0.12],
                k=1,
            )[0]

        # Slight front-loading so earlier cohorts have richer multi-month history
        u = rng.random() ** 1.15
        signup_date = signup_start + dt.timedelta(days=int(u * total_days))

        customers.append(
            {
                "customer_id": cid,
                "full_name": full_name,
                "email": email,
                "phone": phone,
                "customer_type": cust_type,
                "region_id": region_id,
                "acquisition_channel": channel,
                "signup_date": signup_date.isoformat(),
            }
        )
    return customers


def generate_orders(
    rng: random.Random,
    customers: list[dict],
    outlets: list[dict],
) -> list[dict]:
    outlets_by_region: dict[int, list[dict]] = {}
    for ot in outlets:
        outlets_by_region.setdefault(ot["region_id"], []).append(ot)

    # Retention / repeat behavior parameters by customer_type
    # (prob_first_order, monthly_continue_prob, avg_gap_days, items_range, base_item_price)
    type_params = {
        "Individual": (0.95, 0.56, 26, (1, 4), (160, 260)),
        "Corporate": (0.99, 0.78, 17, (4, 14), (210, 310)),
        "Subscription": (0.98, 0.85, 13, (1, 3), (180, 270)),
    }
    # Regional retention modifier (West & South strongest, North medium, East softer)
    region_mod = {
        1: 0.96,  # North
        2: 1.04,  # South
        3: 0.89,  # East
        4: 1.06,  # West
    }

    orders: list[dict] = []
    order_id = 1

    for cust in customers:
        ctype = cust["customer_type"]
        rid = cust["region_id"]
        signup_date = dt.date.fromisoformat(cust["signup_date"])
        p_first, base_cont, avg_gap, (min_items, max_items), (p_lo, p_hi) = type_params[ctype]

        # Some signups never place a first order
        if rng.random() > p_first:
            continue

        # Individual customers have slightly more heterogeneity (some churn fast, some loyal)
        personal_loyalty = min(0.95, max(0.20, base_cont * region_mod[rid] + rng.uniform(-0.14, 0.10)))

        # First order 0 to 10 days after signup
        cur_date = signup_date + dt.timedelta(days=rng.randint(0, 10))
        if cur_date > ANALYSIS_END:
            continue

        # Generate sequential orders until customer churns or passes ANALYSIS_END
        max_orders_cap = 26 if ctype == "Subscription" else (20 if ctype == "Corporate" else 14)
        for idx in range(max_orders_cap):
            if idx > 0:
                if rng.random() > personal_loyalty:
                    break
                gap = max(2, int(rng.expovariate(1.0 / avg_gap)))
                cur_date = cur_date + dt.timedelta(days=gap)
                if cur_date > ANALYSIS_END:
                    break

            # 95% orders at home region outlet, 5% cross-region
            if rng.random() < 0.95:
                outlet = rng.choice(outlets_by_region[rid])
            else:
                outlet = rng.choice(outlets)

            # Ensure order date >= outlet opened_date (all outlets opened <= 2025-01-18)
            hour = rng.choices(
                [12, 13, 14, 19, 20, 21, 22, 17, 18],
                weights=[18, 22, 10, 18, 22, 14, 6, 4, 6],
                k=1,
            )[0]
            minute = rng.randint(0, 59)
            second = rng.randint(0, 59)
            order_ts = f"{cur_date.isoformat()} {hour:02d}:{minute:02d}:{second:02d}"

            if ctype == "Corporate":
                order_channel = rng.choices(
                    ["Corporate Portal", "Website", "Direct App"],
                    weights=[0.72, 0.18, 0.10],
                    k=1,
                )[0]
                payment = rng.choices(
                    ["Corporate Invoice", "Credit Card", "UPI"],
                    weights=[0.78, 0.15, 0.07],
                    k=1,
                )[0]
            elif ctype == "Subscription":
                order_channel = rng.choices(
                    ["Direct App", "Website"],
                    weights=[0.82, 0.18],
                    k=1,
                )[0]
                payment = rng.choices(
                    ["Wallet", "UPI", "Credit Card", "Debit Card"],
                    weights=[0.38, 0.36, 0.18, 0.08],
                    k=1,
                )[0]
            else:
                order_channel = rng.choices(
                    ["Food Aggregator", "Direct App", "Website"],
                    weights=[0.46, 0.38, 0.16],
                    k=1,
                )[0]
                payment = rng.choices(
                    ["UPI", "Credit Card", "Debit Card", "Wallet"],
                    weights=[0.52, 0.22, 0.14, 0.12],
                    k=1,
                )[0]

            items_count = rng.randint(min_items, max_items)
            order_amount = round(sum(rng.uniform(p_lo, p_hi) for _ in range(items_count)), 2)

            if ctype == "Subscription":
                disc_rate = rng.choice([0.10, 0.15, 0.15, 0.20])
            elif ctype == "Corporate":
                disc_rate = rng.choice([0.05, 0.10, 0.10, 0.12])
            else:
                disc_rate = rng.choice([0.0, 0.0, 0.05, 0.10, 0.15])
            discount_amount = round(order_amount * disc_rate, 2)
            net_amount = round(order_amount - discount_amount, 2)

            # Delivery time varies slightly by region & peak hour
            base_deliv = 28 if rid in (2, 4) else (32 if rid == 1 else 36)
            peak_bump = 6 if hour in (13, 20) else 0
            delivery_mins = max(14, int(rng.gauss(base_deliv + peak_bump, 7)))

            # Status probabilities (higher cancellation/refund in East or slow delivery)
            cancel_prob = 0.065 if rid in (2, 4) else (0.085 if rid == 1 else 0.115)
            refund_prob = 0.030 if delivery_mins <= 40 else 0.070
            roll = rng.random()
            if roll < cancel_prob:
                status = "Cancelled"
            elif roll < cancel_prob + refund_prob:
                status = "Refunded"
            else:
                status = "Completed"

            orders.append(
                {
                    "order_id": order_id,
                    "customer_id": cust["customer_id"],
                    "outlet_id": outlet["outlet_id"],
                    "order_timestamp": order_ts,
                    "order_date": cur_date.isoformat(),
                    "order_channel": order_channel,
                    "items_count": items_count,
                    "order_amount": f"{order_amount:.2f}",
                    "discount_amount": f"{discount_amount:.2f}",
                    "net_amount": f"{net_amount:.2f}",
                    "payment_method": payment,
                    "delivery_time_mins": delivery_mins,
                    "order_status": status,
                }
            )
            order_id += 1

    # Re-sort chronologically and reassign sequential order_id for realism
    orders.sort(key=lambda r: (r["order_timestamp"], r["customer_id"]))
    for new_id, row in enumerate(orders, start=1):
        row["order_id"] = new_id
    return orders


def write_csv(path: Path, rows: list[dict]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)


def write_load_sql(
    path: Path,
    regions: list[dict],
    outlets: list[dict],
    customers: list[dict],
    orders: list[dict],
) -> None:
    lines: list[str] = [
        "-- ============================================================================",
        "-- Project  : Cloud Kitchen Network - Customer Retention Analytics (Stage 1)",
        "-- File     : 03_load_data.sql",
        "-- Purpose  : Deterministic SQL INSERT script generated from data/*.csv",
        "--            Loads Regions, Outlets, Customers, and Orders in FK-safe order.",
        "-- Note     : Synthetic dataset created for project demonstration (no raw",
        "--            external dataset was provided).",
        "-- ============================================================================",
        "",
        "PRAGMA foreign_keys = ON;",
        "BEGIN TRANSACTION;",
        "",
    ]

    def emit_inserts(table: str, rows: list[dict], batch_size: int = 200) -> None:
        cols = list(rows[0].keys())
        col_list = ", ".join(cols)
        lines.append(f"-- {table} ({len(rows)} rows)")
        for start in range(0, len(rows), batch_size):
            chunk = rows[start : start + batch_size]
            lines.append(f"INSERT INTO {table} ({col_list}) VALUES")
            value_lines = []
            for r in chunk:
                vals = ", ".join(sql_literal(r[c]) for c in cols)
                value_lines.append(f"    ({vals})")
            lines.append(",\n".join(value_lines) + ";")
            lines.append("")

    emit_inserts("Regions", regions, batch_size=50)
    emit_inserts("Outlets", outlets, batch_size=50)
    emit_inserts("Customers", customers, batch_size=100)
    emit_inserts("Orders", orders, batch_size=250)

    lines.append("COMMIT;")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def run_verification(conn: sqlite3.Connection, verify_sql_path: Path) -> str:
    sql_text = verify_sql_path.read_text(encoding="utf-8")
    # Split statements cleanly while ignoring comments and blank chunks
    statements = [s.strip() for s in sql_text.split(";") if s.strip()]
    out_lines: list[str] = [
        "CLOUD_KITCHEN DATABASE VERIFICATION REPORT",
        "=" * 78,
        f"Database : {DB_PATH}",
        f"SQLite   : {sqlite3.sqlite_version}",
        "",
    ]

    cur = conn.cursor()
    qnum = 0
    for stmt in statements:
        non_comment = [
            ln for ln in stmt.splitlines() if ln.strip() and not ln.strip().startswith("--")
        ]
        if not non_comment:
            continue
        first_token = non_comment[0].upper()
        if first_token.startswith("PRAGMA FOREIGN_KEYS"):
            cur.execute(stmt)
            continue

        qnum += 1
        title_comment = next(
            (ln.strip().lstrip("-").strip() for ln in stmt.splitlines() if ln.strip().startswith("--")),
            f"Statement {qnum}",
        )
        out_lines.append(f"[{qnum}] {title_comment}")
        cur.execute(stmt)
        rows = cur.fetchall()
        headers = [d[0] for d in cur.description] if cur.description else []
        if not rows:
            out_lines.append("    (0 rows returned - PASS)" if "foreign_key_check" in stmt.lower() else "    (0 rows returned)")
            out_lines.append("")
            continue
        widths = [len(h) for h in headers]
        str_rows = [["" if v is None else str(v) for v in row] for row in rows]
        for sr in str_rows:
            for i, val in enumerate(sr):
                widths[i] = max(widths[i], len(val))
        sep = "+-" + "-+-".join("-" * w for w in widths) + "-+"
        out_lines.append(sep)
        out_lines.append("| " + " | ".join(h.ljust(widths[i]) for i, h in enumerate(headers)) + " |")
        out_lines.append(sep)
        for sr in str_rows:
            out_lines.append("| " + " | ".join(sr[i].ljust(widths[i]) for i in range(len(headers))) + " |")
        out_lines.append(sep)
        out_lines.append("")

    return "\n".join(out_lines)


def main() -> None:
    rng = random.Random(SEED)
    regions = generate_regions()
    outlets = generate_outlets()
    customers = generate_customers(rng, n_customers=600)
    orders = generate_orders(rng, customers, outlets)

    # 1. Export CSVs
    write_csv(DATA_DIR / "regions.csv", regions)
    write_csv(DATA_DIR / "outlets.csv", outlets)
    write_csv(DATA_DIR / "customers.csv", customers)
    write_csv(DATA_DIR / "orders.csv", orders)

    # 2. Emit 03_load_data.sql
    write_load_sql(SQL_DIR / "03_load_data.sql", regions, outlets, customers, orders)

    # 3. Build SQLite database from SQL scripts
    if DB_PATH.exists():
        DB_PATH.unlink()

    conn = sqlite3.connect(DB_PATH)
    try:
        conn.execute("PRAGMA foreign_keys = ON;")
        conn.executescript((SQL_DIR / "02_create_tables.sql").read_text(encoding="utf-8"))
        conn.executescript((SQL_DIR / "03_load_data.sql").read_text(encoding="utf-8"))
        conn.commit()

        # 4. Run verification queries
        report = run_verification(conn, SQL_DIR / "04_verify_data.sql")
        VERIFY_OUT.write_text(report, encoding="utf-8")
        print(report)
    finally:
        conn.close()

    print(
        f"\nBuilt {DB_PATH.name} ({DB_PATH.stat().st_size:,} bytes): "
        f"{len(regions)} regions, {len(outlets)} outlets, "
        f"{len(customers)} customers, {len(orders)} orders."
    )


if __name__ == "__main__":
    main()
