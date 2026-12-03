param([string]$ApiBaseUrl = 'http://10.0.2.2:8000/api')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location (Join-Path $root 'flutter/Customer')
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=$ApiBaseUrl
