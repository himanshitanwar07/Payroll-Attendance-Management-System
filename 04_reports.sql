-- Phase 3: report views, queries, index optimisation
USE payroll_db;

CREATE VIEW v_monthly_attendance AS
SELECT e.emp_id, e.full_name, DATE_FORMAT(a.work_date, '%Y-%m') AS month_,
       SUM(a.status = 'Present')  AS present_days,
       SUM(a.status = 'Half Day') AS half_days,
       SUM(a.status = 'Absent')   AS absent_days,
       SUM(IFNULL(a.check_in > '09:30:00', 0)) AS late_marks
  FROM employee e JOIN attendance a ON a.emp_id = e.emp_id
 GROUP BY e.emp_id, e.full_name, DATE_FORMAT(a.work_date, '%Y-%m');

CREATE VIEW v_salary_slip AS
SELECT p.emp_id, e.full_name, d.dept_name, e.designation,
       DATE_FORMAT(p.pay_month, '%Y-%m') AS month_,
       p.gross_pay, p.lop_days, p.lop_amount, p.tax_amount, p.net_pay
  FROM payroll p
  JOIN employee e ON e.emp_id = p.emp_id
  JOIN department d ON d.dept_id = e.dept_id;

CREATE VIEW v_late_marks AS
SELECT a.emp_id, e.full_name, a.work_date, a.check_in
  FROM attendance a JOIN employee e ON e.emp_id = a.emp_id
 WHERE a.check_in > '09:30:00';

SELECT * FROM v_monthly_attendance WHERE month_ = '2026-10' ORDER BY emp_id;
SELECT * FROM v_salary_slip WHERE emp_id = 1 ORDER BY month_;

-- Late-marks report: execution plan BEFORE the index (take a screenshot)
EXPLAIN ANALYZE
SELECT emp_id, work_date, check_in FROM attendance
 WHERE work_date BETWEEN '2026-10-01' AND '2026-10-31' AND check_in > '09:30:00';

CREATE INDEX idx_att_date_checkin ON attendance (work_date, check_in, emp_id);
CREATE INDEX idx_payroll_month ON payroll (pay_month);
ANALYZE TABLE attendance;

-- AFTER the index (take a screenshot and compare)
EXPLAIN ANALYZE
SELECT emp_id, work_date, check_in FROM attendance
 WHERE work_date BETWEEN '2026-10-01' AND '2026-10-31' AND check_in > '09:30:00';
