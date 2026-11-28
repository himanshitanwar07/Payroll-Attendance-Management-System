-- Phase 2: functions, procedures, triggers
USE payroll_db;
DELIMITER $$

CREATE FUNCTION fn_gross(p_emp INT, p_month DATE) RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
  DECLARE v_gross DECIMAL(10,2);
  SET v_gross = (SELECT basic + hra + allowance FROM salary
                 WHERE emp_id = p_emp AND effective_from <= LAST_DAY(p_month)
                 ORDER BY effective_from DESC LIMIT 1);
  RETURN IFNULL(v_gross, 0);
END$$

-- Loss-of-pay days: Absent = 1, Half Day = 0.5, approved Unpaid leave = 1 per weekday
CREATE FUNCTION fn_lop_days(p_emp INT, p_month DATE) RETURNS DECIMAL(4,1)
READS SQL DATA
BEGIN
  DECLARE v_att DECIMAL(4,1);
  DECLARE v_leave INT;

  SELECT IFNULL(SUM(CASE status WHEN 'Absent' THEN 1 WHEN 'Half Day' THEN 0.5 ELSE 0 END), 0)
    INTO v_att FROM attendance
   WHERE emp_id = p_emp AND work_date BETWEEN p_month AND LAST_DAY(p_month);

  WITH RECURSIVE d AS (
    SELECT p_month AS day_
    UNION ALL
    SELECT day_ + INTERVAL 1 DAY FROM d WHERE day_ < LAST_DAY(p_month)
  )
  SELECT COUNT(*) INTO v_leave
    FROM d JOIN leave_request l ON d.day_ BETWEEN l.start_date AND l.end_date
   WHERE l.emp_id = p_emp AND l.status = 'Approved' AND l.leave_type = 'Unpaid'
     AND DAYOFWEEK(d.day_) NOT IN (1, 7);

  RETURN v_att + v_leave;
END$$

-- Sample slabs for demonstration only (not official income tax rules)
-- Annual: up to 4L nil, 4L-8L 5%, 8L-12L 10%, above 12L 15%
CREATE FUNCTION fn_tax(p_monthly DECIMAL(10,2)) RETURNS DECIMAL(10,2)
DETERMINISTIC NO SQL
BEGIN
  DECLARE v_annual DECIMAL(12,2) DEFAULT p_monthly * 12;
  DECLARE v_tax DECIMAL(12,2);
  IF v_annual <= 400000 THEN
    SET v_tax = 0;
  ELSEIF v_annual <= 800000 THEN
    SET v_tax = (v_annual - 400000) * 0.05;
  ELSEIF v_annual <= 1200000 THEN
    SET v_tax = 20000 + (v_annual - 800000) * 0.10;
  ELSE
    SET v_tax = 60000 + (v_annual - 1200000) * 0.15;
  END IF;
  RETURN ROUND(v_tax / 12, 2);
END$$

CREATE PROCEDURE sp_generate_payroll(IN p_month DATE)
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  IF DAYOFMONTH(p_month) <> 1 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Month must be given as its first date';
  END IF;
  IF LAST_DAY(p_month) >= CURDATE() THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Month is not over yet';
  END IF;

  START TRANSACTION;
  IF EXISTS (SELECT 1 FROM payroll WHERE pay_month = p_month) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Payroll already generated for this month';
  END IF;

  INSERT INTO payroll (emp_id, pay_month, gross_pay, lop_days, lop_amount, tax_amount)
  SELECT emp_id, p_month, gross, lop,
         LEAST(gross, ROUND(gross / 30 * lop, 2)),
         fn_tax(GREATEST(gross - ROUND(gross / 30 * lop, 2), 0))
    FROM (SELECT emp_id, fn_gross(emp_id, p_month) AS gross, fn_lop_days(emp_id, p_month) AS lop
            FROM employee
           WHERE is_active AND join_date <= p_month) t
   WHERE gross > 0;
  COMMIT;
END$$

CREATE PROCEDURE sp_update_salary(IN p_emp INT, IN p_from DATE,
    IN p_basic DECIMAL(10,2), IN p_hra DECIMAL(10,2), IN p_allow DECIMAL(10,2))
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;
  START TRANSACTION;
  INSERT INTO salary (emp_id, effective_from, basic, hra, allowance)
  VALUES (p_emp, p_from, p_basic, p_hra, p_allow);
  COMMIT;
END$$

CREATE PROCEDURE sp_check_attendance(IN p_emp INT, IN p_date DATE,
    IN p_in TIME, IN p_out TIME, IN p_status VARCHAR(10))
BEGIN
  IF p_date > CURDATE() THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Attendance cannot be in the future';
  END IF;
  IF DAYOFWEEK(p_date) IN (1, 7) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Attendance cannot be marked on a weekend';
  END IF;
  IF p_date < (SELECT join_date FROM employee WHERE emp_id = p_emp) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Date is before joining date';
  END IF;
  IF p_status = 'Absent' AND (p_in IS NOT NULL OR p_out IS NOT NULL) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Absent entry cannot have timings';
  END IF;
  IF p_status <> 'Absent' AND p_in IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Check-in time is required';
  END IF;
  IF p_out IS NOT NULL AND p_out <= p_in THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Check-out must be after check-in';
  END IF;
  IF EXISTS (SELECT 1 FROM leave_request WHERE emp_id = p_emp AND status = 'Approved'
             AND p_date BETWEEN start_date AND end_date) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Employee is on approved leave on this date';
  END IF;
END$$

CREATE TRIGGER trg_attendance_bi BEFORE INSERT ON attendance FOR EACH ROW
BEGIN
  CALL sp_check_attendance(NEW.emp_id, NEW.work_date, NEW.check_in, NEW.check_out, NEW.status);
END$$

CREATE TRIGGER trg_attendance_bu BEFORE UPDATE ON attendance FOR EACH ROW
BEGIN
  CALL sp_check_attendance(NEW.emp_id, NEW.work_date, NEW.check_in, NEW.check_out, NEW.status);
END$$

CREATE PROCEDURE sp_check_leave(IN p_id INT, IN p_emp INT, IN p_start DATE, IN p_end DATE)
BEGIN
  IF EXISTS (SELECT 1 FROM leave_request
             WHERE emp_id = p_emp AND status = 'Approved' AND leave_id <> p_id
               AND start_date <= p_end AND end_date >= p_start) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Overlaps an approved leave';
  END IF;
  IF EXISTS (SELECT 1 FROM attendance
             WHERE emp_id = p_emp AND work_date BETWEEN p_start AND p_end) THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Attendance already marked in these dates';
  END IF;
END$$

CREATE TRIGGER trg_leave_bi BEFORE INSERT ON leave_request FOR EACH ROW
BEGIN
  IF NEW.status = 'Approved' THEN
    CALL sp_check_leave(0, NEW.emp_id, NEW.start_date, NEW.end_date);
  END IF;
END$$

CREATE TRIGGER trg_leave_bu BEFORE UPDATE ON leave_request FOR EACH ROW
BEGIN
  IF NEW.status = 'Approved' THEN
    CALL sp_check_leave(OLD.leave_id, NEW.emp_id, NEW.start_date, NEW.end_date);
  END IF;
END$$

DELIMITER ;
