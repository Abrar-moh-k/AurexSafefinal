$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location (Join-Path $root 'backend')
php artisan test
Get-ChildItem app,routes,database,tests -Recurse -Filter *.php | ForEach-Object { php -l $_.FullName }
composer audit --no-interaction
Set-Location (Join-Path $root 'python/chatbot_ai')
python -m unittest -v test_app.py
Set-Location $root
python tools/parse_split_flutter_projects.py
python tools/check_flutter_api_contract.py
foreach ($app in @('Customer', 'Vendor', 'Admin', 'Delivery')) {
  Set-Location (Join-Path $root "flutter/$app")
  flutter pub get
  flutter analyze
  flutter test
}
Set-Location $root
Write-Host 'AurexSafe full test suite completed.' -ForegroundColor Green
