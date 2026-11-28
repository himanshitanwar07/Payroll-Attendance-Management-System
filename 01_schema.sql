-- Phase 1: Schema (3NF). Requires MySQL 8.0.18 or newer.
-- WARNING: drops and recreates the database payroll_db.
DROP DATABASE IF EXISTS payroll_db;
CREATE DATABASE payroll_db;
USE payroll_db;

CREATE TABLE department (
  dept_id   INT AUTO_INCREMENT PRIMARY KEY,
  dept_name VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE employee (
  emp_id      INT AUTO_INCREMENT PRIMARY KEY,
  full_name   VARCHAR(80)  NOT NULL,
  email       VARCHAR(120) NOT NULL UNIQUE,
  dept_id     INT          NOT NULL,
  designation VARCHAR(60)  NOT NULL,
  join_date   DATE         NOT NULL,
  db_username VARCHAR(32)  UNIQUE,
  is_active   BOOLEAN      NOT NULL DEFAULT TRUE,
  FOREIGN KEY (dept_id) REFERENCES department(dept_id)
);

CREATE TABLE salary (
  salary_id      INT AUTO_INCREMENT PRIMARY KEY,
  emp_id         INT  NOT NULL,
  effective_from DATE NOT NULL,
  basic          DECIMAL(10,2) NOT NULL,
  hra            DECIMAL(10,2) NOT NULL DEFAULT 0,
  allowance      DECIMAL(10,2) NOT NULL DEFAULT 0,
  UNIQUE (emp_id, effective_from),
  CHECK (basic > 0),
  CHECK (hra >= 0),
  CHECK (allowance >= 0),
  FOREIGN KEY (emp_id) REFERENCES employee(emp_id)
);

CREATE TABLE attendance (
  att_id    INT AUTO_INCREMENT PRIMARY KEY,
  emp_id    INT  NOT NULL,
  work_date DATE NOT NULL,
  check_in  TIME NULL,
  check_out TIME NULL,
  status    ENUM('Present','Absent','Half Day') NOT NULL,
  UNIQUE (emp_id, work_date),
  FOREIGN KEY (emp_id) REFERENCES employee(emp_id)
);

CREATE TABLE leave_request (
  leave_id   INT AUTO_INCREMENT PRIMARY KEY,
  emp_id     INT  NOT NULL,
  leave_type ENUM('Casual','Sick','Earned','Unpaid') NOT NULL,
  start_date DATE NOT NULL,
  end_date   DATE NOT NULL,
  status     ENUM('Pending','Approved','Rejected') NOT NULL DEFAULT 'Pending',
  reason     VARCHAR(200),
  CHECK (end_date >= start_date),
  FOREIGN KEY (emp_id) REFERENCES employee(emp_id)
);

-- gross_pay, lop_amount and tax_amount are a snapshot of what was actually paid.
CREATE TABLE payroll (
  payroll_id   INT AUTO_INCREMENT PRIMARY KEY,
  emp_id       INT  NOT NULL,
  pay_month    DATE NOT NULL,
  gross_pay    DECIMAL(10,2) NOT NULL,
  lop_days     DECIMAL(4,1)  NOT NULL,
  lop_amount   DECIMAL(10,2) NOT NULL,
  tax_amount   DECIMAL(10,2) NOT NULL,
  net_pay      DECIMAL(10,2) AS (gross_pay - lop_amount - tax_amount) STORED,
  generated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (emp_id, pay_month),
  FOREIGN KEY (emp_id) REFERENCES employee(emp_id)
);
