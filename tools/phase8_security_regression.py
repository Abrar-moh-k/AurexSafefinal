#!/usr/bin/env python3
"""Static, non-network security regression checks for AurexSafe."""
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
errors: list[str] = []

def check(condition: bool, message: str) -> None:
    if not condition:
        errors.append(message)

tracked = subprocess.check_output(["git", "ls-files"], cwd=ROOT, text=True).splitlines()
check(not any(Path(p).name == ".env" for p in tracked), "tracked .env file found")
check(not any(Path(p).suffix in {".pem", ".key"} for p in tracked), "tracked private-key file found")
check((ROOT / "backend" / "phpunit.xml").exists(), "phpunit.xml missing")
check(":memory:" in (ROOT / "backend" / "phpunit.xml").read_text(), "PHPUnit is not configured for an isolated in-memory database")

for manifest in (ROOT / "flutter").glob("*/android/app/src/main/AndroidManifest.xml"):
    text = manifest.read_text()
    check('android:usesCleartextTraffic="false"' in text, f"Release cleartext guard missing: {manifest}")

for constants in (ROOT / "flutter").glob("*/lib/core/constants/app_constants.dart"):
    text = constants.read_text()
    check("kReleaseMode" in text and "scheme != 'https'" in text, f"HTTPS release guard missing: {constants}")
    check("192.168.43.58" not in text and "172.0.0.1" not in text, f"stale hardcoded LAN host: {constants}")

for resource in (ROOT / "backend/app/Http/Resources").glob("*Resource.php"):
    text = resource.read_text()
    if "Admin" not in resource.name:
        check(not re.search(r"['\"](?:cost_price|wholesale_price|purchase_price|vendor_cost)['\"]", text), f"cost field in public resource: {resource}")

check("approval_requirements_incomplete" in (ROOT / "backend/app/Http/Controllers/Api/Admin/AdminVendorController.php").read_text(), "vendor approval guard missing")
check("manage-delivery-documents" in (ROOT / "backend/app/Support/AdminPermissionRegistry.php").read_text(), "delivery document permission missing")
check("Too many chatbot requests" in (ROOT / "python/chatbot_ai/app.py").read_text(), "chatbot rate limit missing")

if errors:
    print("FAIL")
    print("\n".join(f"- {error}" for error in errors))
    sys.exit(1)
print("PASS")
print("Static security regression checks passed")
