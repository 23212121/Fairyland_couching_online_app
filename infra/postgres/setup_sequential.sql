-- =============================================================================
-- Fairyland — sequential database setup (tables + optional demo data)
-- =============================================================================
--
-- REQUIREMENTS
--   PostgreSQL 14+ (tested on 16)
--   psql client (meta-commands below need psql, not all GUI “run script” tools)
--
-- DEFAULT CREDENTIALS (Docker compose)
--   User: fairyland   Password: fairyland   Database: fairylandb   Port: 5432 (host: 15432)
--
-- QUICK RUN (from this directory: infra/postgres)
--
--   psql -h localhost -p 15432 -U fairyland -d postgres -v ON_ERROR_STOP=1 -f setup_sequential.sql
--
-- SINGLE FILE (bootstrap + all DDL in order: tables → alters → sequences → indexes → functions):
--
--   psql -h localhost -p 15432 -U fairyland -d postgres -v ON_ERROR_STOP=1 -f fairyland_complete_schema.sql
--
-- Windows without psql (Docker DB only) — run files in order via PowerShell:
--   .\infra\postgres\setup_sequential.ps1
--
-- Linux/macOS:
--   ./infra/postgres/setup_sequential.sh
--
-- Manual order if your tool cannot use \\ir:
--   1) 00_bootstrap.sql  on database `postgres`
--   2) schema.sql        on database `fairylandb`
--   3) dataSchema.sql    on database `fairylandb`  (optional)
--
-- ORDER EXECUTED
--   1. 00_bootstrap.sql     — create fairylandb
--   2. schema.sql           — all tables, indexes, sequences (idempotent)
--   3. dataSchema.sql       — optional demo school/users/batches (skip if you only need empty tables)
--
-- SCHEMA ONLY (no demo data):
--   Run steps 1–2 only (bootstrap + schema.sql), or: setup_sequential.ps1 -SkipDemo
--
-- NOT INCLUDED (run manually after app first start if needed)
--   seed_coaching_assessments.sql — sample courses/tests (needs existing course rows)
--   schema_query_demo_data.sql    — extra DEMO-10 catalog (needs teachers/students in users)
--
-- SUPER ADMIN (production login) is created by identity-service on startup, NOT in SQL:
--   admin@fairyland.local / Admin@12345  (override via SUPER_ADMIN_EMAIL/PASSWORD env)
--
-- DEMO LOGINS (after dataSchema.sql)
--   *@demo.fairyland.local / password
-- =============================================================================

\set ON_ERROR_STOP on

\echo '========== Step 1/3: Bootstrap database =========='
\ir 00_bootstrap.sql

\echo '========== Step 2/3: Schema (all tables) =========='
\ir schema.sql

\echo '========== Step 3/3: Demo data (optional seed) =========='
\ir dataSchema.sql

\echo '========== Setup finished successfully =========='
\connect fairylandb
SELECT current_database() AS database, now() AS completed_at;