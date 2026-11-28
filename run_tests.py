"""Phase 4 tests. Runs against the live database and writes docs/test_results.md.
Run after the five SQL scripts:  py -3.11 run_tests.py"""
import os
from datetime import datetime

import mysql.connector

import db

ATT = "INSERT INTO attendance (emp_id,work_date,check_in,check_out,status) VALUES (%s,'{}','09:10','18:00','Present')"
LEAVE = "INSERT INTO leave_request (emp_id,leave_type,start_date,end_date,status) VALUES (1,'Casual','{}','{}','Approved')"

# (name, kind, user, statements, expectation)  expectation: "ok", "error" or an expected single value
TESTS = [
    ("Valid attendance entry", "Valid", "hr", [ATT.replace("%s", "1").format("2026-11-02")], "ok"),
    ("Duplicate attendance entry", "Invalid", "hr", [ATT.replace("%s", "1").format("2026-11-02")] * 2, "error"),
    ("Attendance in the future", "Invalid", "hr", [ATT.replace("%s", "1").format("2030-01-07")], "error"),
    ("Attendance on approved leave", "Invalid", "hr", [ATT.replace("%s", "1").format("2026-09-14")], "error"),
    ("Negative salary", "Invalid", "hr", ["CALL sp_update_salary(1,'2027-01-01',-5000,0,0)"], "error"),
    ("Zero basic salary", "Boundary", "hr", ["CALL sp_update_salary(1,'2027-01-01',0,0,0)"], "error"),
    ("Overlapping approved leave", "Invalid", "hr", [LEAVE.format("2026-12-08", "2026-12-09")], "error"),
    ("Leave starting the day after another", "Boundary", "hr", [LEAVE.format("2026-12-09", "2026-12-09")], "ok"),
    ("Leave end before start", "Invalid", "hr", [LEAVE.format("2026-12-20", "2026-12-18")], "error"),
    ("Payroll generated twice", "Invalid", "hr", ["CALL sp_generate_payroll('2026-10-01')"], "error"),
    ("Tax below slab (30000)", "Valid", "hr", ["SELECT fn_tax(30000)"], 0.0),
    ("Tax in 5% slab (50000)", "Valid", "hr", ["SELECT fn_tax(50000)"], 833.33),
    ("Tax at 12 lakh yearly (100000)", "Boundary", "hr", ["SELECT fn_tax(100000)"], 5000.0),
    ("Employee reads salary table", "Unauthorized", "emp", ["SELECT * FROM salary"], "error"),
    ("Employee changes own attendance", "Unauthorized", "emp", ["UPDATE my_attendance SET status='Present'"], "error"),
    ("Employee runs payroll", "Unauthorized", "emp", ["CALL sp_generate_payroll('2026-10-01')"], "error"),
    ("Employee sees only own slips", "Valid", "emp", ["SELECT COUNT(DISTINCT emp_id) FROM my_salary_slip"], 1),
]
LOGINS = {"hr": ("pr_hr", "Hr@12345"), "emp": ("pr_aarav", "Emp@12345")}


def run(user, statements):
    conn = db.connect(*LOGINS[user])
    conn.autocommit = False          # everything is rolled back afterwards
    try:
        cur = conn.cursor()
        value = None
        for sql in statements:
            cur.execute(sql)
            if cur.description:
                value = cur.fetchall()[0][0]
        return None, value
    except mysql.connector.Error as err:
        return err.msg, None
    finally:
        conn.rollback()
        conn.close()


def main():
    lines = ["# Test results", "", f"Run on {datetime.now():%Y-%m-%d %H:%M}", "",
             "| # | Test | Type | Expected | Actual | Result |", "|---|---|---|---|---|---|"]
    passed = 0
    for number, (name, kind, user, statements, expected) in enumerate(TESTS, 1):
        error, value = run(user, statements)
        if expected == "error":
            ok = error is not None
        elif expected == "ok":
            ok = error is None
        else:
            ok = error is None and value is not None and abs(float(value) - expected) < 0.005
        passed += ok
        actual = error or ("accepted" if value is None else str(value))
        lines.append(f"| {number} | {name} | {kind} | {expected} | {actual} | {'PASS' if ok else 'FAIL'} |")
        print(f"{'PASS' if ok else 'FAIL'}  {name}: {actual}")
    lines += ["", f"**{passed} of {len(TESTS)} passed**"]
    print(f"\n{passed} of {len(TESTS)} passed")
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "docs", "test_results.md")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
