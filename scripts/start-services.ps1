$javaHome = "C:\Program Files\Microsoft\jdk-17.0.19.10-hotspot"
if (-not (Test-Path $javaHome)) {
  Write-Error "Install a JDK 17 or newer and update JAVA_HOME in this script."
  exit 1
}

$services = Join-Path (Split-Path $PSScriptRoot -Parent) "services"
$modules = @(
  "identity-service",
  "academic-service",
  "billing-service",
  "classroom-service",
  "assessment-service",
  "communication-service",
  "api-gateway"
)

foreach ($module in $modules) {
  $command = "`$env:JAVA_HOME = '$javaHome'; `$env:Path = '$javaHome\bin;' + `$env:Path; Set-Location '$services'; mvn -pl $module spring-boot:run"
  Start-Process powershell -ArgumentList "-NoExit", "-Command", $command
  Start-Sleep -Seconds 2
}

Write-Host "Started the gateway and six services. The gateway listens on http://localhost:8080"
