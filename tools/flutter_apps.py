"""Shared helpers for the AurexSafe Flutter verification tools.

The four Flutter applications live side by side at the repository root:

    flutter/Customer   package aurexsafe_customer
    flutter/Vendor     package aurexsafe_vendor
    flutter/Admin      package aurexsafe_admin
    flutter/Delivery   package aurexsafe_delivery

Earlier revisions of these tools pointed at an ``AurexSafe-Flutter/`` folder and a
``backend`` package name that never existed in this repository.  Because those
paths were missing, every scan silently walked zero files and still printed
"passed".  This module is the single source of truth for locating the apps so
that mistake cannot come back.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
FLUTTER_ROOT = REPO_ROOT / "flutter"


@dataclass(frozen=True)
class FlutterApp:
    name: str
    package: str
    entrypoint: str

    @property
    def root(self) -> Path:
        return FLUTTER_ROOT / self.name

    @property
    def lib(self) -> Path:
        return self.root / "lib"

    @property
    def pubspec(self) -> Path:
        return self.root / "pubspec.yaml"


APPS: tuple[FlutterApp, ...] = (
    FlutterApp("Customer", "aurexsafe_customer", "lib/main.dart"),
    FlutterApp("Vendor", "aurexsafe_vendor", "lib/vendor_main.dart"),
    FlutterApp("Admin", "aurexsafe_admin", "lib/admin_main.dart"),
    FlutterApp("Delivery", "aurexsafe_delivery", "lib/main.dart"),
)


def dart_files(app: FlutterApp) -> list[Path]:
    """Every Dart file that is compiled into ``app``."""
    if not app.lib.is_dir():
        return []
    return sorted(app.lib.rglob("*.dart"))
