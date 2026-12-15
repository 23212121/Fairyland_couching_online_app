# Apply MinIO CORS for Flutter web multipart uploads (run from repo root or infra/minio).
$ErrorActionPreference = "Stop"
$corsPath = Join-Path $PSScriptRoot "cors.json"
$container = $env:FAIRYLAND_PG_CONTAINER
if (-not $container) {
  $container = (docker ps --format "{{.Names}}" | Where-Object { $_ -match "minio" } | Select-Object -First 1)
}
if (-not $container) { throw "MinIO container not found" }
docker cp $corsPath "${container}:/tmp/fairyland-cors.json"
docker exec $container mc cors set local/fairyland /tmp/fairyland-cors.json
docker exec $container mc cors get local/fairyland