$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location (Join-Path $root 'backend')
composer install
if (-not (Test-Path '.env')) { Copy-Item .env.example .env }
php artisan key:generate
New-Item -ItemType Directory -Force database | Out-Null
if (-not (Test-Path 'database/database.sqlite')) { New-Item -ItemType File database/database.sqlite | Out-Null }
php artisan storage:link
php artisan migrate:fresh --seed
Write-Host 'AurexSafe backend setup completed.'
