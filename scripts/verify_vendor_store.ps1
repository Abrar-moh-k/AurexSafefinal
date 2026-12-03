$ErrorActionPreference = "Continue"

Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host "   AurexSafe - Vendor Store ('عرض المتجر') Diagnostics" -ForegroundColor Cyan
Write-Host "=========================================================" -ForegroundColor Cyan

$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
Set-Location $RepoRoot
Write-Host "[INFO] Repo Root: $RepoRoot"

# 1. Check required files exist
$RequiredFiles = @(
  "backend\app\Http\Controllers\Api\Customer\VendorStoreController.php",
  "backend\routes\api.php",
  "flutter\Customer\lib\features\vendor_store\screens\vendor_store_screen.dart",
  "flutter\Customer\lib\features\product_details\screens\product_details_screen.dart",
  "flutter\Customer\lib\features\product_details\models\product_details.dart"
)

foreach ($File in $RequiredFiles) {
  if (Test-Path $File) {
    Write-Host "[PASS] Found: $File" -ForegroundColor Green
  } else {
    Write-Host "[FAIL] Missing: $File" -ForegroundColor Red
  }
}

# 2. Check if old empty callback onPressed: () {} still exists in product_details_screen.dart
$EmptyButton = Select-String -Path "flutter\Customer\lib\features\product_details\screens\product_details_screen.dart" -Pattern "onPressed:\s*\(\)\s*\{\s*\}"
if ($EmptyButton) {
  Write-Host "[FAIL] Old empty 'onPressed: () {}' is STILL present in product_details_screen.dart!" -ForegroundColor Red
} else {
  Write-Host "[PASS] 'View Store / عرض المتجر' button is wired in product_details_screen.dart" -ForegroundColor Green
}

# 3. Clear Laravel route cache & check route registration
if (Get-Command php -ErrorAction SilentlyContinue) {
  Push-Location "backend"
  php -l "app\Http\Controllers\Api\Customer\VendorStoreController.php"
  php artisan route:clear
  php artisan route:list --path=customer/vendors
  Pop-Location
} else {
  Write-Host "[WARN] php is not in PATH (if using XAMPP, use C:\xampp\php\php.exe)" -ForegroundColor Yellow
}

# 4. Live HTTP test against Laravel API (:8000)
try {
  $ProdResp = Invoke-RestMethod -Uri "http://127.0.0.1:8000/api/customer/products/1" -TimeoutSec 5
  $VendorId = $ProdResp.data.product.vendor.id
  $VendorName = $ProdResp.data.product.vendor.name
  Write-Host "[PASS] GET /api/customer/products/1 -> vendor.id=$VendorId, vendor.name=$VendorName" -ForegroundColor Green

  if ($VendorId) {
    $StoreResp = Invoke-RestMethod -Uri "http://127.0.0.1:8000/api/customer/vendors/$VendorId" -TimeoutSec 5
    Write-Host "[PASS] GET /api/customer/vendors/$VendorId -> store=$($StoreResp.data.vendor.name), products=$($StoreResp.data.vendor.products_count), services=$($StoreResp.data.vendor.services_count)" -ForegroundColor Green
  }
} catch {
  Write-Host "[FAIL] Live API check failed (make sure Laravel is running on port 8000 and route:clear was run): $($_.Exception.Message)" -ForegroundColor Red
}

# 5. Flutter static analysis on Customer app
if (Get-Command flutter -ErrorAction SilentlyContinue) {
  Push-Location "flutter\Customer"
  flutter analyze lib/features/vendor_store/screens/vendor_store_screen.dart lib/features/product_details/screens/product_details_screen.dart
  Pop-Location
}
