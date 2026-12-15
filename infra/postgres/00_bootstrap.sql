-- 00_bootstrap.sql
-- Run FIRST against the maintenance database (usually `postgres`), as a superuser or the app DB user.
--
--   psql -h HOST -p PORT -U fairyland -d postgres -v ON_ERROR_STOP=1 -f 00_bootstrap.sql
--
-- Creates database fairylandb if missing. Default Docker credentials: user/password fairyland.

\set ON_ERROR_STOP on

\echo '>>> Creating database fairylandb (if not exists)...'

SELECT format(
  'CREATE DATABASE %I OWNER %I',
  'fairylandb',
  current_user
)
WHERE NOT EXISTS (
  SELECT 1 FROM pg_database WHERE datname = 'fairylandb'
)\gexec

\echo '>>> Bootstrap complete. Next: run schema.sql against fairylandb.'