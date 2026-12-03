param([string]$ApiBaseUrl = 'http://127.0.0.1:8000/api')
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location (Join-Path $root 'flutter/Admin')
flutter pub get
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=$ApiBaseUrl
