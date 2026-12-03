$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$platforms = 'android,ios,web,windows,macos,linux'

foreach ($app in @('Customer', 'Vendor', 'Admin')) {
    $appRoot = Join-Path $root "flutter/$app"
    Write-Host "Creating Flutter platform folders for $app..."
    Set-Location $appRoot
    flutter create --platforms=$platforms .
    flutter pub get
}

Write-Host 'All Flutter platform folders were generated.'
Write-Host 'Build iOS/macOS on macOS with Xcode, Android on a machine with Android SDK, Windows with Visual Studio, and Linux with GTK development packages.'
