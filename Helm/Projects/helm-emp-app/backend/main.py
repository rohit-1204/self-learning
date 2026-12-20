
import os
import time
from contextlib import asynccontextmanager
from typing import Generator

import psycopg2
from psycopg2.extras import RealDictCursor
from fastapi import FastAPI, Depends, HTTPException, status
from pydantic import BaseModel, Field


# 1. Database configuration from environment variables

DB_HOST = os.getenv("DB_HOST", "postgres")
DB_PORT = int(os.getenv("DB_PORT", "5432"))
DB_NAME = os.getenv("DB_NAME", "employee_db")
DB_USER = os.getenv("DB_USER", "employee_user")
DB_PASSWORD = os.getenv("DB_PASSWORD", "")


# 2. Database connection

def connect_db():
    return psycopg2.connect(
        host=DB_HOST,
        port=DB_PORT,
        dbname=DB_NAME,
        user=DB_USER,
        password=DB_PASSWORD,
        connect_timeout=5,
    )


# 3. Database dependency for API requests

def get_db() -> Generator:
    conn = connect_db()
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


# 4. Create employee table automatically

def initialize_database():
    last_error = None

    for attempt in range(1, 31):
        try:
            conn = connect_db()

            try:
                with conn:
                    with conn.cursor() as cur:
                        cur.execute("""
                            CREATE TABLE IF NOT EXISTS employees (
                                id SERIAL PRIMARY KEY,
                                name VARCHAR(100) NOT NULL,
                                department VARCHAR(100) NOT NULL
                            )
                        """)
            finally:
                conn.close()

            print("Database connected successfully")
            print("Employees table is ready")
            return

        except psycopg2.Error as exc:
            last_error = exc
            print(f"Waiting for PostgreSQL: {exc}")
            time.sleep(2)

    raise RuntimeError(
        f"Could not connect to PostgreSQL: {last_error}"
    )


# 5. FastAPI startup lifecycle

@asynccontextmanager
async def lifespan(app: FastAPI):
    initialize_database()
    yield


app = FastAPI(
    title="Employee Management API",
    version="1.0.0",
    lifespan=lifespan,
)


# 6. Request models

class EmployeeCreate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    department: str = Field(min_length=1, max_length=100)


class EmployeeUpdate(BaseModel):
    name: str = Field(min_length=1, max_length=100)
    department: str = Field(min_length=1, max_length=100)


# 7. Health APIs

@app.get("/health/live")
def health_live():
    return {"status": "alive"}


@app.get("/health/ready")
def health_ready():
    try:
        conn = connect_db()
        try:
            with conn.cursor() as cur:
                cur.execute("SELECT 1")
                cur.fetchone()
        finally:
            conn.close()

        return {
            "status": "ready",
            "database": "connected"
        }

    except psycopg2.Error:
        raise HTTPException(
            status_code=503,
            detail="Database is not ready"
        )


# 8. CREATE employee

@app.post("/employees", status_code=status.HTTP_201_CREATED)
def create_employee(
    employee: EmployeeCreate,
    conn=Depends(get_db)
):
    with conn.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(
            """
            INSERT INTO employees (name, department)
            VALUES (%s, %s)
            RETURNING id, name, department
            """,
            (employee.name, employee.department)
        )

        return cur.fetchone()


# 9. GET all employees

@app.get("/employees")
def get_employees(conn=Depends(get_db)):
    with conn.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(
            "SELECT id, name, department FROM employees ORDER BY id"
        )

        return cur.fetchall()


# 10. GET employee by ID

@app.get("/employees/{employee_id}")
def get_employee(
    employee_id: int,
    conn=Depends(get_db)
):
    with conn.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(
            """
            SELECT id, name, department
            FROM employees
            WHERE id = %s
            """,
            (employee_id,)
        )

        employee = cur.fetchone()

        if employee is None:
            raise HTTPException(
                status_code=404,
                detail="Employee not found"
            )

        return employee


# 11. UPDATE employee

@app.put("/employees/{employee_id}")
def update_employee(
    employee_id: int,
    employee: EmployeeUpdate,
    conn=Depends(get_db)
):
    with conn.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(
            """
            UPDATE employees
            SET name = %s, department = %s
            WHERE id = %s
            RETURNING id, name, department
            """,
            (employee.name, employee.department, employee_id)
        )

        updated = cur.fetchone()

        if updated is None:
            raise HTTPException(
                status_code=404,
                detail="Employee not found"
            )

        return updated


# 12. DELETE employee

@app.delete("/employees/{employee_id}")
def delete_employee(
    employee_id: int,
    conn=Depends(get_db)
):
    with conn.cursor(cursor_factory=RealDictCursor) as cur:
        cur.execute(
            """
            DELETE FROM employees
            WHERE id = %s
            RETURNING id
            """,
            (employee_id,)
        )

        deleted = cur.fetchone()

        if deleted is None:
            raise HTTPException(
                status_code=404,
                detail="Employee not found"
            )

        return {
            "message": "Employee deleted",
            "id": deleted["id"]
        }
