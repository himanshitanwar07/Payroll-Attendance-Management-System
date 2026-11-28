-- Phase 2: 12 employees, Aug-Oct 2026
USE payroll_db;

INSERT INTO department (dept_name) VALUES ('Development'), ('QA'), ('HR'), ('Support');

INSERT INTO employee (full_name, email, dept_id, designation, join_date, db_username) VALUES
('Aarav Sharma','aarav@firm.test',1,'Software Engineer','2024-02-05','pr_aarav'),
('Diya Verma','diya@firm.test',2,'QA Engineer','2024-03-11','pr_diya'),
('Kabir Singh','kabir@firm.test',1,'Senior Developer','2023-07-03',NULL),
('Ananya Gupta','ananya@firm.test',3,'HR Executive','2022-11-14',NULL),
('Rohan Mehta','rohan@firm.test',4,'Support Engineer','2025-01-06',NULL),
('Isha Nair','isha@firm.test',1,'Software Engineer','2025-04-21',NULL),
('Vivaan Joshi','vivaan@firm.test',2,'QA Lead','2022-05-09',NULL),
('Meera Iyer','meera@firm.test',1,'Tech Lead','2021-09-01',NULL),
('Arjun Rao','arjun@firm.test',4,'Support Lead','2023-01-16',NULL),
('Sara Khan','sara@firm.test',1,'Intern','2026-06-01',NULL),
('Dev Malhotra','dev@firm.test',3,'HR Manager','2021-02-15',NULL),
('Nisha Patel','nisha@firm.test',1,'Developer','2024-08-19',NULL);

INSERT INTO salary (emp_id, effective_from, basic, hra, allowance) VALUES
(1,'2026-04-01',35000,14000,6000), (2,'2026-04-01',30000,12000,5000),
(3,'2026-04-01',60000,24000,12000),(4,'2026-04-01',28000,11000,4000),
(5,'2026-04-01',25000,10000,3000), (6,'2026-04-01',34000,13000,6000),
(7,'2026-04-01',55000,22000,10000),(8,'2026-04-01',75000,30000,15000),
(9,'2026-04-01',45000,18000,8000), (10,'2026-06-01',18000,5000,2000),
(11,'2026-04-01',65000,26000,12000),(12,'2026-04-01',38000,15000,7000);

-- Leaves are inserted before attendance so that no attendance exists on these dates
INSERT INTO leave_request (emp_id, leave_type, start_date, end_date, status, reason) VALUES
(1,'Casual','2026-09-14','2026-09-15','Approved','Family function'),
(2,'Sick','2026-08-10','2026-08-11','Approved','Fever'),
(5,'Unpaid','2026-10-05','2026-10-07','Approved','Personal work'),
(8,'Earned','2026-10-26','2026-10-30','Approved','Vacation'),
(1,'Earned','2026-12-07','2026-12-08','Approved','Travel'),
(3,'Casual','2026-12-21','2026-12-22','Pending','Personal');

INSERT INTO attendance (emp_id, work_date, check_in, check_out, status)
WITH RECURSIVE d AS (
  SELECT CAST('2026-08-01' AS DATE) AS day_
  UNION ALL
  SELECT day_ + INTERVAL 1 DAY FROM d WHERE day_ < '2026-10-31'
),
x AS (
  SELECT e.emp_id, d.day_,
         CASE WHEN MOD(e.emp_id * 5 + DAYOFYEAR(d.day_), 29) = 0 THEN 'Absent'
              WHEN MOD(e.emp_id * 3 + DAYOFYEAR(d.day_), 37) = 0 THEN 'Half Day'
              ELSE 'Present' END AS st,
         MOD(e.emp_id * 7 + DAYOFYEAR(d.day_), 11) AS late_key
    FROM employee e CROSS JOIN d
   WHERE DAYOFWEEK(d.day_) NOT IN (1, 7)
     AND NOT EXISTS (SELECT 1 FROM leave_request l WHERE l.emp_id = e.emp_id
                     AND l.status = 'Approved' AND d.day_ BETWEEN l.start_date AND l.end_date)
)
SELECT emp_id, day_,
       CASE WHEN st = 'Absent' THEN NULL WHEN late_key = 0 THEN '09:50:00' ELSE '09:15:00' END,
       CASE WHEN st = 'Absent' THEN NULL WHEN st = 'Half Day' THEN '13:30:00' ELSE '18:15:00' END,
       st
  FROM x;

CALL sp_generate_payroll('2026-08-01');
CALL sp_generate_payroll('2026-09-01');
CALL sp_generate_payroll('2026-10-01');
