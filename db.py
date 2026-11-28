"""MySQL connection helpers. Each user signs in with their own MySQL account."""
import mysql.connector

HOST, PORT, DATABASE = "localhost", 3306, "payroll_db"


def connect(user, password):
    return mysql.connector.connect(host=HOST, port=PORT, user=user, password=password,
                                   database=DATABASE, autocommit=True)


def query(conn, sql, params=()):
    """Returns (column_names, rows)."""
    cur = conn.cursor()
    try:
        cur.execute(sql, params)
        return [c[0] for c in cur.description], cur.fetchall()
    finally:
        cur.close()


def execute(conn, sql, params=()):
    cur = conn.cursor()
    try:
        cur.execute(sql, params)
        return cur.rowcount
    finally:
        cur.close()
