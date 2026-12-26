# Import Fairyland PostgreSQL schema (and optional demo data).
# Works with local psql or the Docker Postgres container.
#
# Schema only:
#   .\infra\postgres\import_postgres.ps1
# Schema + demo data:
#   .\infra\postgres\import_postgres.ps1 -WithDemo
# Full single file:
#   .\infra\postgres\import_postgres.ps1 -FullFile

param(
  [string]$PgHost = "localhost",
  [int]$Port = 15432,
  [string]$User = "fairyland",
  [string]$Password = "fairyland",
  [switch]$WithDemo,
  [switch]$FullFile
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

Write-Host "==> Creating database fairylandb if needed..."
Invoke-PsqlFile -Database "postgres" -File (Join-Path $Dir "00_bootstrap.sql")

if ($FullFile) {
  Write-Host "==> Importing schema and demo data from fairyland_full_import.sql..."
  Invoke-PsqlFile -Database "fairylandb" -File (Join-Path $Dir "fairyland_full_import.sql")
} else {
  Write-Host "==> Importing schema from fairyland_import.sql..."
  Invoke-PsqlFile -Database "fairylandb" -File (Join-Path $Dir "fairyland_import.sql")
  if ($WithDemo) {
    Write-Host "==> Importing demo and test data..."
    Invoke-PsqlFile -Database "fairylandb" -File (Join-Path $Dir "fairyland_demo_import.sql")
  }
}

Write-Host "==> Done. JDBC: jdbc:postgresql://${PgHost}:${Port}/fairylandb"
