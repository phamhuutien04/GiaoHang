$ErrorActionPreference = 'Stop'

$projectDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$flutterTemp = Join-Path $projectDir '.flutter-temp'

New-Item -ItemType Directory -Force -Path $flutterTemp | Out-Null
$env:TEMP = $flutterTemp
$env:TMP = $flutterTemp

Write-Host "Flutter TEMP: $flutterTemp" -ForegroundColor Cyan
Write-Host 'Ứng dụng sẽ chạy tại http://127.0.0.1:5000' -ForegroundColor Green

Set-Location -LiteralPath $projectDir

if (-not (Test-Path -LiteralPath (Join-Path $projectDir '.dart_tool\package_config.json'))) {
    flutter pub get
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

flutter run `
    -d web-server `
    --web-hostname 127.0.0.1 `
    --web-port 5000 `
    --dart-define=API_BASE_URL=http://127.0.0.1:3000/api

exit $LASTEXITCODE
