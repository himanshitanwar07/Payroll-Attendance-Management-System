-- Phase 4: role based access control (run as root). Demo passwords only.
USE payroll_db;

CREATE VIEW my_profile AS
SELECT e.emp_id, e.full_name, e.email, d.dept_name, e.designation, e.join_date
  FROM employee e JOIN department d ON d.dept_id = e.dept_id
 WHERE e.db_username = SUBSTRING_INDEX(USER(), '@', 1);

CREATE VIEW my_attendance AS
SELECT work_date, check_in, check_out, status FROM attendance
 WHERE emp_id IN (SELECT emp_id FROM employee WHERE db_username = SUBSTRING_INDEX(USER(), '@', 1));

CREATE VIEW my_salary_slip AS
SELECT * FROM v_salary_slip
 WHERE emp_id IN (SELECT emp_id FROM employee WHERE db_username = SUBSTRING_INDEX(USER(), '@', 1));

CREATE VIEW my_leave AS
SELECT leave_type, start_date, end_date, status, reason FROM leave_request
 WHERE emp_id IN (SELECT emp_id FROM employee WHERE db_username = SUBSTRING_INDEX(USER(), '@', 1));

DROP USER IF EXISTS 'pr_hr'@'localhost', 'pr_aarav'@'localhost', 'pr_diya'@'localhost';
DROP ROLE IF EXISTS 'payroll_hr', 'payroll_employee';
CREATE ROLE 'payroll_hr', 'payroll_employee';

GRANT ALL PRIVILEGES ON payroll_db.* TO 'payroll_hr';
GRANT SELECT ON payroll_db.my_profile     TO 'payroll_employee';
GRANT SELECT ON payroll_db.my_attendance  TO 'payroll_employee';
GRANT SELECT ON payroll_db.my_salary_slip TO 'payroll_employee';
GRANT SELECT ON payroll_db.my_leave       TO 'payroll_employee';

CREATE USER 'pr_hr'@'localhost'    IDENTIFIED BY 'Hr@12345';
CREATE USER 'pr_aarav'@'localhost' IDENTIFIED BY 'Emp@12345';
CREATE USER 'pr_diya'@'localhost'  IDENTIFIED BY 'Emp@12345';

GRANT 'payroll_hr' TO 'pr_hr'@'localhost';
GRANT 'payroll_employee' TO 'pr_aarav'@'localhost', 'pr_diya'@'localhost';
SET DEFAULT ROLE ALL TO 'pr_hr'@'localhost', 'pr_aarav'@'localhost', 'pr_diya'@'localhost';
