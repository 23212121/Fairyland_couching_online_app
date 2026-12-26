# Insert Fairyland test data from SQL files. Safe to re-run.
# Usage from repo root:
#   .\infra\postgres\process_test_data.ps1

param(
  [string]$PgHost = "localhost",
  [int]$Port = 15432,
  [string]$User = "fairyland",
  [string]$Password = "fairyland"
)

$ErrorActionPreference = "Stop"
$Dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$env:PGPASSWORD = $Password

$files = @(
  "dataSchema.sql",
  "seed_defaults.sql",
  "seed_test_users.sql",
  "seed_catalog.sql",
  "seed_school_student.sql",
  "seed_coaching_assessments.sql"
)

function Invoke-PsqlFile {
  param([string]$Database, [string]$File)
  $psql = Get-Command psql -ErrorAction SilentlyContinue
  if ($psql) {
    & psql -h $PgHost -p $Port -U $User -d $Database -v ON_ERROR_STOP=1 -f $File
    if ($LASTEXITCODE -ne 0) { throw "psql failed on $File" }
    return
  }
  $container = $env:FAIRYLAND_PG_CONTAINER
  if (-not $container) {
    $container = (docker ps --format "{{.Names}}" | Where-Object { $_ -match "postgres" } | Select-Object -First 1)
  }
  if (-not $container) {
    throw "psql not on PATH and no Postgres Docker container found. Install psql or set FAIRYLAND_PG_CONTAINER."
  }
  Write-Host "    (docker: $container) $([IO.Path]::GetFileName($File))"
  Get-Content $File -Raw | docker exec -i $container psql -U $User -d $Database -v ON_ERROR_STOP=1
  if ($LASTEXITCODE -ne 0) { throw "psql failed on $File via docker" }
}

foreach ($name in $files) {
  $path = Join-Path $Dir $name
  if (-not (Test-Path $path)) { throw "Missing $path" }
  Write-Host "==> $name"
  Invoke-PsqlFile -Database "fairylandb" -File $path
}

Write-Host "==> Test data processed."
