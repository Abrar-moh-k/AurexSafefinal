# AurexSafe Windows + XAMPP Auto-Launcher
# Detects real Wi-Fi LAN IPv4 (automatically ignoring VMware VMnet1/VMnet8 adapters),
# prepares backend/.env if missing, launches Laravel API (0.0.0.0:8000) & Python Chatbot (0.0.0.0:8010),
# and prints exact Flutter run commands for Android Emulator and physical Wi-Fi phones.

param(
    [switch]$MigrateAndSeed
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$BackendDir = Join-Path $RepoRoot "backend"
$PythonDir = Join-Path $RepoRoot "python\chatbot_ai"

# Detect real physical Wi-Fi / Ethernet IPv4 (exclude VMware, VirtualBox, WSL, Loopback, APIPA)
$WifiIp = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object {
    $_.IPAddress -notlike "127.*" -and
    $_.IPAddress -notlike "169.254.*" -and
    $_.InterfaceAlias -notmatch "VMware|VMnet|vEthernet|VirtualBox|Loopback|WSL"
} | Sort-Object -Property @{Expression = { if ($_.InterfaceAlias -match "Wi-Fi|Wireless") { 0 } else { 1 } }} | Select-Object -First 1 -ExpandProperty IPAddress)

if (-not $WifiIp) {
    $WifiIp = "192.168.8.192"
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  AurexSafe Unified Backend & AI Stack Launcher (Windows)" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "Detected Active Wi-Fi LAN IPv4 : $WifiIp  (VMware VMnet adapters ignored)" -ForegroundColor Green
Write-Host "Android Emulator API URL       : http://10.0.2.2:8000/api" -ForegroundColor Green
Write-Host "Physical Phone (Wi-Fi) API URL : http://${WifiIp}:8000/api" -ForegroundColor Green
Write-Host "Desktop / Chrome API URL       : http://127.0.0.1:8000/api" -ForegroundColor Green
Write-Host ""

# Ensure backend/.env exists
$BackendEnv = Join-Path $BackendDir ".env"
if (-not (Test-Path $BackendEnv)) {
    Copy-Item (Join-Path $BackendDir ".env.example") $BackendEnv
    Push-Location $BackendDir
    php artisan key:generate
    Pop-Location
    Write-Host "[OK] Created backend/.env and generated APP_KEY." -ForegroundColor Yellow
}

# Ensure python/chatbot_ai/.env exists
$PythonEnv = Join-Path $PythonDir ".env"
if (-not (Test-Path $PythonEnv)) {
    Copy-Item (Join-Path $PythonDir ".env.example") $PythonEnv
    Write-Host "[OK] Created python/chatbot_ai/.env." -ForegroundColor Yellow
}

Push-Location $BackendDir
php artisan config:clear | Out-Null
php artisan route:clear | Out-Null
if ($MigrateAndSeed) {
    Write-Host "Running database migrations and seeders..." -ForegroundColor Yellow
    php artisan migrate --seed
}
Pop-Location

Write-Host "Starting Laravel Backend on 0.0.0.0:8000 ..." -ForegroundColor Cyan
Start-Process powershell -ArgumentList "-NoExit", "-Command", "Set-Location '$BackendDir'; php artisan serve --host=0.0.0.0 --port=8000"

if (Test-Path (Join-Path $PythonDir ".venv\Scripts\uvicorn.exe")) {
    $UvicornCmd = ".\.venv\Scripts\uvicorn.exe app:app --host 0.0.0.0 --port 8010"
} else {
    $UvicornCmd = "python -m uvicorn app:app --host 0.0.0.0 --port 8010"
}

Write-Host "Starting Python Chatbot AI on 0.0.0.0:8010 ..." -ForegroundColor Cyan
Start-Process powershell -ArgumentList "-NoExit", "-Command", "Set-Location '$PythonDir'; $UvicornCmd"

Write-Host ""
Write-Host "Ready! Run any Flutter app using:" -ForegroundColor Green
Write-Host "  1) Android Emulator (emulator-5554) -> works automatically with zero flags:" -ForegroundColor White
Write-Host "     cd flutter\Customer ; flutter run -d emulator-5554" -ForegroundColor Yellow
Write-Host "  2) Physical Phone on Wi-Fi ($WifiIp):" -ForegroundColor White
Write-Host "     cd flutter\Customer ; flutter run --dart-define=API_BASE_URL=http://${WifiIp}:8000/api" -ForegroundColor Yellow
