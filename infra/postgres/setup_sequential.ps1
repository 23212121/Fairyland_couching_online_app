# Run full Fairyland Postgres setup in order (bootstrap -> schema -> demo data).
# Usage from repo root:
#   .\infra\postgres\setup_sequential.ps1
# Or:
#   .\infra\postgres\setup_sequential.ps1 -Host localhost -Port 15432 -User fairyland -Password fairyland

param(
  [string]$PgHost = "localhost",
  [int]$Port = 15432,
  [string]$User = "fairyland",
  [string]$Password = "fairyland",
  [switch]$SkipDemo
)

$ErrorActionPreference = "Stop"
$Dir = Split-Path -Parent $MyInvocation.MyCommand.Path

$env:PGPASSWORD = $Password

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

Write-Host "==> Step 1/3 bootstrap..."
Invoke-PsqlFile -Database "postgres" -File (Join-Path $Dir "00_bootstrap.sql")
Write-Host "==> Step 2/3 schema..."
Invoke-PsqlFile -Database "fairylandb" -File (Join-Path $Dir "schema.sql")
if (-not $SkipDemo) {
  Write-Host "==> Step 3/3 demo and test data..."
  Invoke-PsqlFile -Database "fairylandb" -File (Join-Path $Dir "dataSchema.sql")
  Invoke-PsqlFile -Database "fairylandb" -File (Join-Path $Dir "seed_test_data.sql")
} else {
  Write-Host "==> Step 3/3 skipped (-SkipDemo). Tables only."
}

Write-Host "==> Done. Connect app to: jdbc:postgresql://${PgHost}:${Port}/fairylandb"