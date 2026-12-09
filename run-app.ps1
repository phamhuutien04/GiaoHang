# Start the ShipMatch Flutter Web client and Node.js API, then open Chrome.
$ErrorActionPreference = 'Stop'
$rootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$backendDir = Join-Path $rootDir 'backend'
$frontendDir = Join-Path $rootDir 'frontend'
$frontendTempDir = Join-Path $frontendDir '.flutter-temp'
New-Item -ItemType Directory -Force -Path $frontendTempDir | Out-Null

Write-Host 'Starting ShipMatch API and Flutter Web...' -ForegroundColor Green

try {
    Invoke-RestMethod -Uri 'http://localhost:3000/api/health' -TimeoutSec 2 | Out-Null
} catch {
    $apiReady = $false
    $backendCommand = "Set-Location -LiteralPath '$backendDir'; npm run dev"
    Start-Process -FilePath 'powershell.exe' `
        -ArgumentList @('-NoExit', '-NoProfile', '-Command', $backendCommand)
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        try {
            Invoke-RestMethod -Uri 'http://localhost:3000/api/health' -TimeoutSec 2 | Out-Null
            $apiReady = $true
            break
        } catch {
            Start-Sleep -Seconds 1
        }
    }
    if (-not $apiReady) {
        throw 'Node API did not start on port 3000. Check the backend terminal for errors.'
    }
}

try {
    Invoke-WebRequest -Uri 'http://localhost:5000/' -UseBasicParsing -TimeoutSec 2 | Out-Null
} catch {
    $frontendCommand = "`$env:TEMP='$frontendTempDir'; `$env:TMP='$frontendTempDir'; Set-Location -LiteralPath '$frontendDir'; flutter run --no-pub -d web-server --web-hostname 127.0.0.1 --web-port 5000 --dart-define=API_BASE_URL=http://127.0.0.1:3000/api"
    Start-Process -FilePath 'powershell.exe' `
        -ArgumentList @('-NoExit', '-NoProfile', '-Command', $frontendCommand)
}

$webReady = $false
for ($attempt = 0; $attempt -lt 90; $attempt++) {
    try {
        $response = Invoke-WebRequest -Uri 'http://localhost:5000/' -UseBasicParsing -TimeoutSec 2
        if ($response.StatusCode -eq 200) {
            $webReady = $true
            break
        }
    } catch {
        Start-Sleep -Seconds 1
    }
}

if (-not $webReady) {
    throw 'Flutter Web did not start on port 5000. Check the Flutter terminal for errors.'
}

Start-Process -FilePath 'chrome.exe' -ArgumentList 'http://localhost:5000/'
Write-Host 'ShipMatch is open in Chrome: http://localhost:5000/' -ForegroundColor Cyan
