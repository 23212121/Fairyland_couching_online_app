# Build PostgreSQL files that GUI tools can import (no psql \commands).
# Usage from repo root:
#   .\infra\postgres\build_import_files.ps1

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$SchemaPath = Join-Path $Root 'schema.sql'
$DemoPath = Join-Path $Root 'dataSchema.sql'
$SeedPath = Join-Path $Root 'seed_test_data.sql'
$ImportPath = Join-Path $Root 'fairyland_import.sql'
$DemoImportPath = Join-Path $Root 'fairyland_demo_import.sql'
$FullImportPath = Join-Path $Root 'fairyland_full_import.sql'

function Convert-ToPlainSql([string]$Text) {
  $lines = $Text -split "`r?`n"
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($line in $lines) {
    if ($line -match '^\s*\\') { continue }
    $converted = $line -replace ":'demo_pwd_hash'", "'`$2a`$10`$VgoSpoIAesmmkPsW.cudROeLLYH7X/EDD4REso8tKR8X2sBgtC0yi'"
    $out.Add($converted)
  }
  return ($out -join "`n").Trim() + "`n"
}

$schemaBody = Convert-ToPlainSql (Get-Content -LiteralPath $SchemaPath -Raw -Encoding UTF8)
$demoBody = Convert-ToPlainSql (Get-Content -LiteralPath $DemoPath -Raw -Encoding UTF8)
$seedBody = Convert-ToPlainSql (Get-Content -LiteralPath $SeedPath -Raw -Encoding UTF8)

$importHeader = @'
-- =============================================================================
-- Fairyland PostgreSQL import file (schema only)
-- =============================================================================
-- Compatible with PostgreSQL 14+.
-- This file uses plain SQL only, so it can be:
--   1. Run in psql
--   2. Pasted into pgAdmin / DBeaver Query Tool
--   3. Imported with a SQL file import
--
-- Create the database first if needed:
--   CREATE DATABASE fairylandb;
-- Then connect to fairylandb and run this file.
--
-- psql:
--   psql -h localhost -p 15432 -U fairyland -d fairylandb -v ON_ERROR_STOP=1 -f infra/postgres/fairyland_import.sql
--
-- Windows Docker (no local psql):
--   Get-Content infra\postgres\fairyland_import.sql | docker exec -i fairyland-postgres-1 psql -U fairyland -d fairylandb
-- =============================================================================

SET client_min_messages TO WARNING;

'@

$demoHeader = @'
-- =============================================================================
-- Fairyland PostgreSQL demo data import
-- =============================================================================
-- Run AFTER fairyland_import.sql, while connected to fairylandb.
-- Includes demo school data plus local test accounts, catalog, and portal rows.
-- Demo password for demo.*@fairyland.local accounts: Admin@12345
--
-- psql:
--   psql -h localhost -p 15432 -U fairyland -d fairylandb -v ON_ERROR_STOP=1 -f infra/postgres/fairyland_demo_import.sql
-- =============================================================================

'@

$importSql = $importHeader + $schemaBody + "`nSELECT current_database() AS database, now() AS imported_at;`n"
$demoSql = $demoHeader + $demoBody + "`n" + $seedBody
$fullSql = $importHeader + $schemaBody + "`n" + $demoHeader + $demoBody + "`n" + $seedBody + "`nSELECT current_database() AS database, now() AS imported_at;`n"

$utf8 = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText($ImportPath, $importSql, $utf8)
[System.IO.File]::WriteAllText($DemoImportPath, $demoSql, $utf8)
[System.IO.File]::WriteAllText($FullImportPath, $fullSql, $utf8)

Write-Host "Wrote $ImportPath"
Write-Host "Wrote $DemoImportPath"
Write-Host "Wrote $FullImportPath"
