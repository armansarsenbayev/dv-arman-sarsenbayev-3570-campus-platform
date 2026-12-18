"""sql/schema.postgresql.sql (run by the role admin) must match the ORM model in app/db.py.

The app connects as app_rw, which has no CREATE right: if a column is missing
in the SQL file, the app would fail in production, so we check it here.
"""

import re
from pathlib import Path

from app.db import Item

SQL = (Path(__file__).resolve().parents[1] / "sql/schema.postgresql.sql").read_text()


def sql_columns() -> set[str]:
    body = re.search(r"CREATE TABLE IF NOT EXISTS items \((.*?)\n\);", SQL, re.S).group(1)
    return {line.split()[0] for line in body.splitlines() if line.strip() and not line.strip().startswith("--")}


def test_schema_matches_orm():
    assert sql_columns() == {c.name for c in Item.__table__.columns}


def test_roles_file_keeps_ddl_with_admin():
    roles = (Path(__file__).resolve().parents[1] / "sql/roles.postgresql.sql").read_text()
    assert "SET ROLE admin;" in roles
    assert "GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_rw;" in roles
    assert "GRANT SELECT ON ALL TABLES IN SCHEMA public TO app_ro;" in roles
    # app_rw must never get CREATE (it could then own and DROP tables)
    assert not re.search(r"GRANT[^;]*CREATE[^;]*TO[^;]*app_rw", roles)
