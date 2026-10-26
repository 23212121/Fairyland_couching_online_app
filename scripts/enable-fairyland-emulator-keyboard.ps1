# Enables laptop/physical keyboard on the Fairyland Android emulator (AVD).
# Close the emulator, run this script, then launch again: flutter emulators --launch Fairyland

$avdRoot = Join-Path $env:USERPROFILE ".android\avd"
$config = Join-Path $avdRoot "Fairyland.avd\config.ini"

if (-not (Test-Path $config)) {
  Write-Error "Fairyland AVD not found at $config. Create it with: flutter emulators --create --name Fairyland"
  exit 1
}

$content = Get-Content $config -Raw
$content = $content -replace '(?m)^hw\.keyboard=.*$', 'hw.keyboard=yes'
$content = $content -replace '(?m)^hw\.keyboard\.lid=.*$', 'hw.keyboard.lid=no'
Set-Content -Path $config -Value $content -NoNewline

Write-Host "Updated $config"
Write-Host "  hw.keyboard=yes"
Write-Host "  hw.keyboard.lid=no"
Write-Host ""
Write-Host "Restart the emulator (cold boot if it was already open):"
Write-Host "  flutter emulators --launch Fairyland"
Write-Host ""
Write-Host "In the emulator window: click inside the app, then type. If keys still go to Cursor, click the emulator title bar first."
