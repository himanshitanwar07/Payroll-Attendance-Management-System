# Payroll & Attendance System (MySQL + Python)

DBMS capstone for a mid-sized IT firm. Requires MySQL 8.0.18+ and Python 3.11.

## Setup (VS Code terminal, inside this folder)
```
py -3.11 -m pip install -r requirements.txt
mysql -u root -p
```
At the `mysql>` prompt, run in this order:
```
source sql/01_schema.sql
source sql/02_logic.sql
source sql/03_sample_data.sql
source sql/04_reports.sql
source sql/05_security.sql
exit
```
(If `mysql` is not recognised, open each file in MySQL Workbench and run it, in the same order.)
`01_schema.sql` drops and recreates `payroll_db`.

Then:
```
py -3.11 run_tests.py
py -3.11 app.py
```

## Demo logins
| Role | Username | Password |
|---|---|---|
| HR / Admin (full access) | pr_hr | Hr@12345 |
| Employee (read only, own records) | pr_aarav | Emp@12345 |
| Employee | pr_diya | Emp@12345 |

If your MySQL server is not on localhost:3306, edit the top of `db.py`.

A new employee added in the app gets no login. Root creates one:
```sql
CREATE USER 'pr_name'@'localhost' IDENTIFIED BY '<password>';
GRANT 'payroll_employee' TO 'pr_name'@'localhost';
SET DEFAULT ROLE ALL TO 'pr_name'@'localhost';
UPDATE payroll_db.employee SET db_username='pr_name' WHERE emp_id=<id>;
```

## Rules and assumptions
- Late = check-in after 09:30. Weekends are off. Public holidays are not modelled.
- Loss of pay = gross / 30 x (absent days + half of half days + unpaid leave weekdays).
- Tax slabs are sample values, not official income tax rules.
- A salary change applies to the whole month in which it takes effect.
- A day with no attendance entry is not treated as absent.
