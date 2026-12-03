#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLATFORMS="android,ios,web,windows,macos,linux"

for app in Customer Vendor Admin; do
  echo "Creating Flutter platform folders for ${app}..."
  cd "$ROOT/flutter/${app}"
  flutter create --platforms="$PLATFORMS" .
  flutter pub get
done

echo "All Flutter platform folders were generated."
echo "Build iOS/macOS on macOS with Xcode, Android with Android SDK, Windows with Visual Studio, and Linux with GTK development packages."
