"""Payroll & Attendance System - role based PyQt5 interface.  Run: py -3.11 app.py"""
import sys

import mysql.connector
from PyQt5.QtWidgets import (QApplication, QWidget, QVBoxLayout, QFormLayout, QHBoxLayout,
                             QLineEdit, QPushButton, QTabWidget, QTableWidget,
                             QTableWidgetItem, QMessageBox, QInputDialog, QLabel)

import db

STYLE = """
QWidget { background: #eef2f7; font-family: Segoe UI; font-size: 12px; }
QLineEdit, QTableWidget { background: white; border: 1px solid #d7dce3; padding: 4px; }
QPushButton { background: #2c5f8a; color: white; border-radius: 6px; padding: 8px 14px; font-weight: bold; }
QPushButton:hover { background: #3a76ab; }
"""


class Page(QWidget):
    """A tab: optional filter box, a result table and action buttons."""

    def __init__(self, conn, sql, actions=(), filter_label=None, default=""):
        super().__init__()
        self.conn, self.sql, self.box = conn, sql, None
        layout = QVBoxLayout(self)
        top = QHBoxLayout()
        if filter_label:
            top.addWidget(QLabel(filter_label))
            self.box = QLineEdit(default)
            top.addWidget(self.box)
        buttons = [("Refresh", None)] + list(actions)
        for text, action in buttons:
            button = QPushButton(text)
            button.clicked.connect(lambda _, a=action: self.run(a))
            top.addWidget(button)
        layout.addLayout(top)
        self.table = QTableWidget()
        self.table.setEditTriggers(QTableWidget.NoEditTriggers)
        layout.addWidget(self.table)
        self.run(None)

    def run(self, action):
        try:
            if action and action(self) is False:
                return
            params = (self.box.text().strip(),) if self.box else ()
            columns, rows = db.query(self.conn, self.sql, params)
            self.table.setColumnCount(len(columns))
            self.table.setHorizontalHeaderLabels(columns)
            self.table.setRowCount(len(rows))
            for r, row in enumerate(rows):
                for c, value in enumerate(row):
                    self.table.setItem(r, c, QTableWidgetItem("" if value is None else str(value)))
            self.table.resizeColumnsToContents()
        except mysql.connector.Error as err:
            QMessageBox.warning(self, "Database", err.msg)


def ask(page, title, labels):
    """Asks for several values one by one. Returns None if cancelled."""
    values = []
    for label in labels:
        text, ok = QInputDialog.getText(page, title, label)
        if not ok:
            return None
        values.append(text.strip() or None)
    return values


def form_action(title, labels, sql):
    def action(page):
        values = ask(page, title, labels)
        if values is None:
            return False
        changed = db.execute(page.conn, sql, values)
        if sql.startswith("UPDATE") and changed == 0:
            QMessageBox.warning(page, title, "Nothing changed: check the ID")
            return
        QMessageBox.information(page, title, "Saved")
    return action


def hr_tabs(conn):
    employees = Page(conn, """SELECT e.emp_id, e.full_name, e.email, d.dept_name, e.designation,
        e.join_date, e.is_active FROM employee e JOIN department d USING (dept_id) ORDER BY e.emp_id""",
        [("Add", form_action("Add employee",
              ["Full name", "Email", "Department ID (1 Dev, 2 QA, 3 HR, 4 Support)",
               "Designation", "Join date (YYYY-MM-DD)"],
              "INSERT INTO employee (full_name,email,dept_id,designation,join_date) VALUES (%s,%s,%s,%s,%s)")),
         ("Edit designation", form_action("Edit", ["New designation", "Employee ID"],
              "UPDATE employee SET designation=%s WHERE emp_id=%s")),
         ("Deactivate", form_action("Deactivate", ["Employee ID"],
              "UPDATE employee SET is_active=FALSE WHERE emp_id=%s"))])

    attendance = Page(conn, """SELECT a.emp_id, e.full_name, a.work_date, a.check_in, a.check_out, a.status
        FROM attendance a JOIN employee e USING (emp_id) ORDER BY a.work_date DESC, a.emp_id LIMIT 200""",
        [("Mark attendance", form_action("Attendance",
              ["Employee ID", "Date (YYYY-MM-DD)", "Check in (HH:MM, blank if absent)",
               "Check out (HH:MM, may be blank)", "Status (Present / Absent / Half Day)"],
              "INSERT INTO attendance (emp_id,work_date,check_in,check_out,status) VALUES (%s,%s,%s,%s,%s)"))])

    leaves = Page(conn, """SELECT l.leave_id, l.emp_id, e.full_name, l.leave_type, l.start_date,
        l.end_date, l.status FROM leave_request l JOIN employee e USING (emp_id) ORDER BY l.leave_id DESC""",
        [("Add request", form_action("Leave",
              ["Employee ID", "Type (Casual / Sick / Earned / Unpaid)", "Start date", "End date", "Reason"],
              "INSERT INTO leave_request (emp_id,leave_type,start_date,end_date,reason) VALUES (%s,%s,%s,%s,%s)")),
         ("Approve", form_action("Approve", ["Leave ID"],
              "UPDATE leave_request SET status='Approved' WHERE leave_id=%s")),
         ("Reject", form_action("Reject", ["Leave ID"],
              "UPDATE leave_request SET status='Rejected' WHERE leave_id=%s"))])

    def generate(page):
        db.execute(page.conn, "CALL sp_generate_payroll(%s)", (page.box.text().strip() + "-01",))
        QMessageBox.information(page, "Payroll", "Payroll generated")

    slips = Page(conn, "SELECT * FROM v_salary_slip WHERE month_ = %s ORDER BY emp_id",
        [("Generate payroll", generate),
         ("Update salary", form_action("Salary",
              ["Employee ID", "Effective from (YYYY-MM-DD)", "Basic", "HRA", "Allowance"],
              "CALL sp_update_salary(%s,%s,%s,%s,%s)"))],
        "Month (YYYY-MM)", "2026-10")

    summary = Page(conn, "SELECT * FROM v_monthly_attendance WHERE month_ = %s ORDER BY emp_id",
                   filter_label="Month (YYYY-MM)", default="2026-10")
    late = Page(conn, "SELECT * FROM v_late_marks WHERE LEFT(work_date, 7) = %s ORDER BY work_date, emp_id", filter_label="Month (YYYY-MM)", default="2026-10")

    return [("Employees", employees), ("Attendance", attendance), ("Leave", leaves),
            ("Salary & Payroll", slips), ("Attendance summary", summary), ("Late marks", late)]


def employee_tabs(conn):
    return [("My profile", Page(conn, "SELECT * FROM my_profile")),
            ("My attendance", Page(conn, "SELECT * FROM my_attendance ORDER BY work_date DESC")),
            ("My salary slips", Page(conn, "SELECT * FROM my_salary_slip ORDER BY month_")),
            ("My leave", Page(conn, "SELECT * FROM my_leave ORDER BY start_date"))]


class Login(QWidget):
    def __init__(self):
        super().__init__()
        self.setWindowTitle("Payroll & Attendance - Login")
        self.setFixedWidth(360)
        form = QFormLayout(self)
        self.user, self.password = QLineEdit(), QLineEdit()
        self.password.setEchoMode(QLineEdit.Password)
        button = QPushButton("LOGIN")
        button.clicked.connect(self.login)
        self.password.returnPressed.connect(self.login)
        form.addRow("Username", self.user)
        form.addRow("Password", self.password)
        form.addRow(button)

    def login(self):
        try:
            conn = db.connect(self.user.text().strip(), self.password.text())
            role = str(db.query(conn, "SELECT CURRENT_ROLE()")[1][0][0])
        except mysql.connector.Error as err:
            QMessageBox.critical(self, "Login failed", err.msg)
            return
        if "payroll_hr" in role:
            title, tabs = "HR / Admin", hr_tabs(conn)
        elif "payroll_employee" in role:
            title, tabs = "Employee (read only)", employee_tabs(conn)
        else:
            QMessageBox.critical(self, "Login failed", "This account has no payroll role")
            return
        self.main = QTabWidget()
        self.main.setWindowTitle("Payroll & Attendance - " + title)
        for name, page in tabs:
            self.main.addTab(page, name)
        self.main.resize(1000, 600)
        self.main.show()
        self.close()


if __name__ == "__main__":
    app = QApplication(sys.argv)
    app.setStyleSheet(STYLE)
    window = Login()
    window.show()
    sys.exit(app.exec_())
