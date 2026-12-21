$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$SchemaPath = Join-Path $Root 'schema.sql'
$OutPath = Join-Path $Root 'fairyland_complete_schema.sql'

$Header = @'
-- =============================================================================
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
-- REQUIREMENTS: PostgreSQL 14+, psql (for \connect and \gexec)
--
-- Quick run:
--   psql -h localhost -p 15432 -U fairyland -d postgres -v ON_ERROR_STOP=1 -f infra/postgres/fairyland_complete_schema.sql
--
-- Demo data (optional, after this file):
--   psql -h localhost -p 15432 -U fairyland -d fairylandb -v ON_ERROR_STOP=1 -f infra/postgres/dataSchema.sql
-- =============================================================================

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

\connect fairylandb

SET client_min_messages TO WARNING;

'@

$lines = Get-Content -LiteralPath $SchemaPath -Encoding UTF8
$tables = [System.Collections.Generic.List[string]]::new()
$alters = [System.Collections.Generic.List[string]]::new()
$sequences = [System.Collections.Generic.List[string]]::new()
$indexes = [System.Collections.Generic.List[string]]::new()
$functions = [System.Collections.Generic.List[string]]::new()
$triggers = [System.Collections.Generic.List[string]]::new()
$finalize = [System.Collections.Generic.List[string]]::new()
$other = [System.Collections.Generic.List[string]]::new()

$i = 0
while ($i -lt $lines.Count) {
    $line = $lines[$i]
    if ($line -match '^\s*\\connect') { $i++; continue }
    if ($line -match '^\s*--' -and $line -match 'Optional demo INSERT') { break }

    if ($line -match '^\s*CREATE OR REPLACE FUNCTION') {
        $buf = [System.Collections.Generic.List[string]]::new()
        while ($i -lt $lines.Count) {
            $buf.Add($lines[$i])
            if ($lines[$i] -match '\$\$;\s*$') { $i++; break }
            $i++
        }
        $functions.Add(($buf -join "`n").Trim())
        continue
    }

    if ($line -match '^\s*CREATE TABLE') {
        $buf = [System.Collections.Generic.List[string]]::new()
        while ($i -lt $lines.Count) {
            $buf.Add($lines[$i])
            if ($lines[$i] -match '\);\s*$') { $i++; break }
            $i++
        }
        $tables.Add(($buf -join "`n").Trim())
        continue
    }

    if ($line -match '^\s*ALTER TABLE') {
        $buf = [System.Collections.Generic.List[string]]::new()
        while ($i -lt $lines.Count) {
            $buf.Add($lines[$i])
            if ($lines[$i] -match ';\s*$') { $i++; break }
            $i++
        }
        $alters.Add(($buf -join "`n").Trim())
        continue
    }

    if ($line -match '^\s*CREATE SEQUENCE') {
        $sequences.Add($line.Trim())
        $i++
        continue
    }

    if ($line -match '^\s*CREATE (UNIQUE )?INDEX') {
        $indexes.Add($line.Trim())
        $i++
        continue
    }

    if ($line -match '^\s*(CREATE|DROP) EVENT TRIGGER') {
        $buf = [System.Collections.Generic.List[string]]::new()
        while ($i -lt $lines.Count) {
            $buf.Add($lines[$i])
            if ($lines[$i] -match ';\s*$') { $i++; break }
            $i++
        }
        $triggers.Add(($buf -join "`n").Trim())
        continue
    }

    if ($line -match '^\s*SELECT refresh_schema_columns') {
        $finalize.Add($line.Trim())
        $i++
        continue
    }

    if ($line -match '^\s*--' -or [string]::IsNullOrWhiteSpace($line)) {
        $i++
        continue
    }

    $i++
}

function Write-Section($title, $items) {
    if ($items.Count -eq 0) { return '' }
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("-- ========== $title ==========")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine(($items -join "`n`n"))
    [void]$sb.AppendLine("")
    return $sb.ToString()
}

$body = $Header
$body += Write-Section '3. CREATE TABLE' $tables
$body += Write-Section '4. ALTER TABLE (columns & constraints)' $alters
$body += Write-Section '5. CREATE SEQUENCE' $sequences
$body += Write-Section '6. CREATE INDEX' $indexes
$body += Write-Section '7. Functions' $functions
$body += Write-Section '8. Event triggers' $triggers
$body += Write-Section '9. Other' $other
$body += Write-Section '10. Refresh schema column catalog' $finalize
$body += @"

\echo '========== fairyland_complete_schema.sql finished =========='
SELECT current_database() AS database, now() AS completed_at;

"@

[System.IO.File]::WriteAllText($OutPath, $body, [System.Text.UTF8Encoding]::new($false))
Write-Host "Wrote $OutPath ($((Get-Item $OutPath).Length) bytes)"
Write-Host "tables=$($tables.Count) alters=$($alters.Count) seq=$($sequences.Count) idx=$($indexes.Count) fn=$($functions.Count)"