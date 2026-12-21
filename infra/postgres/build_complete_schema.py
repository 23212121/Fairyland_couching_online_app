#!/usr/bin/env python3
"""Merge bootstrap + schema.sql into one ordered fairyland_complete_schema.sql."""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SCHEMA = ROOT / "schema.sql"
OUT = ROOT / "fairyland_complete_schema.sql"

HEADER = """-- =============================================================================
-- Fairyland — complete database schema (single file)
-- =============================================================================
--
-- Execution order inside this file:
--   1. Create database fairylandb (run while connected to postgres)
--   2. Connect to fairylandb
--   3. CREATE TABLE (all tables, idempotent IF NOT EXISTS)
--   4. ALTER TABLE (columns, check constraints, column tweaks)
--   5. CREATE SEQUENCE
--   6. CREATE INDEX / CREATE UNIQUE INDEX
--   7. Functions, triggers, schema column catalog refresh
--
-- REQUIREMENTS: PostgreSQL 14+, psql (for \\connect and \\gexec)
--
-- Quick run (from repo root or infra/postgres):
--
--   psql -h localhost -p 15432 -U fairyland -d postgres -v ON_ERROR_STOP=1 -f infra/postgres/fairyland_complete_schema.sql
--
-- Schema only (no demo data). For seed data run dataSchema.sql afterward:
--
--   psql -h localhost -p 15432 -U fairyland -d fairylandb -v ON_ERROR_STOP=1 -f infra/postgres/dataSchema.sql
--
-- Default Docker credentials: user/password fairyland, DB fairylandb, host port 15432
-- =============================================================================

\\set ON_ERROR_STOP on

-- ---------- 1. Bootstrap database ----------
\\echo '>>> Creating database fairylandb (if not exists)...'

SELECT format(
  'CREATE DATABASE %I OWNER %I',
  'fairylandb',
  current_user
)
WHERE NOT EXISTS (
  SELECT 1 FROM pg_database WHERE datname = 'fairylandb'
)\\gexec

-- ---------- 2. Connect to application database ----------
\\connect fairylandb

SET client_min_messages TO WARNING;

"""


def split_statements(text: str) -> list[str]:
    """Rough split on semicolon-terminated statements; keeps CREATE FUNCTION bodies."""
    stmts: list[str] = []
    buf: list[str] = []
    in_function = False
    dollar: str | None = None

    for line in text.splitlines():
        stripped = line.strip()
        if not in_function and re.match(r"^CREATE OR REPLACE FUNCTION\b", stripped, re.I):
            in_function = True
            buf.append(line)
            m = re.search(r"\$(\w*)\$", line)
            if m:
                dollar = f"${m.group(1)}$"
            continue

        if in_function:
            buf.append(line)
            if dollar and dollar in line and stripped.endswith(";") and line.count(dollar) >= 2:
                in_function = False
                stmts.append("\n".join(buf).strip())
                buf = []
                dollar = None
            elif not dollar and stripped == "$$;" or (stripped.endswith("$$;") and "FUNCTION" not in stripped.upper()):
                in_function = False
                stmts.append("\n".join(buf).strip())
                buf = []
            continue

        if stripped.startswith("--") or not stripped:
            if buf and not re.match(r"^CREATE TABLE", "\n".join(buf), re.I):
                pass
            continue

        if re.match(r"^\\", stripped):
            continue

        buf.append(line)
        if stripped.endswith(";"):
            chunk = "\n".join(buf).strip()
            if chunk:
                stmts.append(chunk)
            buf = []

    if buf:
        chunk = "\n".join(buf).strip()
        if chunk:
            stmts.append(chunk)
    return stmts


def classify(stmt: str) -> str:
    s = stmt.lstrip()
    if re.match(r"CREATE TABLE\b", s, re.I):
        return "table"
    if re.match(r"ALTER TABLE\b", s, re.I):
        return "alter"
    if re.match(r"CREATE SEQUENCE\b", s, re.I):
        return "sequence"
    if re.match(r"CREATE (UNIQUE )?INDEX\b", s, re.I):
        return "index"
    if re.match(r"CREATE OR REPLACE FUNCTION\b", s, re.I):
        return "function"
    if re.match(r"CREATE EVENT TRIGGER\b", s, re.I):
        return "trigger"
    if re.match(r"DROP EVENT TRIGGER\b", s, re.I):
        return "trigger"
    if re.match(r"SELECT refresh_schema_columns\(\)", s, re.I):
        return "finalize"
    if re.match(r"CREATE TABLE IF NOT EXISTS schema_columns", s, re.I):
        return "table"
    return "other"


def main() -> None:
    raw = SCHEMA.read_text(encoding="utf-8")
    # Drop schema.sql connect/meta preamble
    lines = raw.splitlines()
    body_lines: list[str] = []
    for line in lines:
        if line.strip().startswith("\\connect"):
            continue
        body_lines.append(line)
    body = "\n".join(body_lines)

    buckets: dict[str, list[str]] = {
        "table": [],
        "alter": [],
        "sequence": [],
        "index": [],
        "function": [],
        "trigger": [],
        "finalize": [],
        "other": [],
    }

    for stmt in split_statements(body):
        if stmt.startswith("--") and "Optional demo" in stmt:
            break
        kind = classify(stmt)
        buckets[kind].append(stmt)

    parts = [HEADER]
    sections = [
        ("3. CREATE TABLE", "table"),
        ("4. ALTER TABLE (columns & constraints)", "alter"),
        ("5. CREATE SEQUENCE", "sequence"),
        ("6. CREATE INDEX", "index"),
        ("7. Functions & event triggers", "function"),
        ("7b. Event triggers (continued)", "trigger"),
        ("8. Other DDL", "other"),
        ("9. Refresh schema column catalog", "finalize"),
    ]

    for title, key in sections:
        items = buckets[key]
        if not items:
            continue
        parts.append(f"\n-- ========== {title} ==========\n\n")
        parts.append("\n\n".join(items))
        parts.append("\n")

    parts.append(
        "\n\\echo '========== fairyland_complete_schema.sql finished =========='\n"
        "SELECT current_database() AS database, now() AS completed_at;\n"
    )

    OUT.write_text("".join(parts), encoding="utf-8")
    print(f"Wrote {OUT} ({OUT.stat().st_size} bytes)")
    for k, v in buckets.items():
        if v:
            print(f"  {k}: {len(v)}")


if __name__ == "__main__":
    main()