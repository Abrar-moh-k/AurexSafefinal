"""Run every static gate that works without PHP or the Flutter SDK.

    python tools/verify.py

Each gate is an independent script under ``tools/``.  Every one of them refuses to
report success when it inspected zero files, so a "PASSED" line here means real
work happened.  Gates that need a toolchain this environment may not have are
reported as SKIPPED with the exact command to run elsewhere.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
REPO_ROOT = TOOLS.parent

GATES = [
    ("PHP structural parse", ["tools/check_php_syntax.py"]),
    ("Flutter projects, imports, assets, fonts", ["tools/parse_split_flutter_projects.py"]),
    ("Flutter API paths vs Laravel routes", ["tools/check_flutter_api_contract.py"]),
    ("Flutter request bodies vs Laravel validation", ["tools/check_request_payloads.py"]),
    ("Python AI service tests", ["-m", "unittest", "test_app.py"], REPO_ROOT / "python" / "chatbot_ai"),
]


def main() -> int:
    failures = 0
    for gate in GATES:
        label, command = gate[0], gate[1]
        cwd = gate[2] if len(gate) > 2 else REPO_ROOT
        print(f"\n=== {label} ===")
        result = subprocess.run([sys.executable, *command], cwd=cwd)
        if result.returncode != 0:
            failures += 1
            print(f"--- {label}: FAILED (exit {result.returncode})")

    print("\n" + "=" * 60)
    if failures:
        print(f"RESULT: {failures} gate(s) failed.")
        return 1
    print("RESULT: all static gates passed.")
    print("Not covered here (run on a machine with the toolchains):")
    print("  php artisan test                 # Laravel feature/unit suite")
    print("  cd flutter/<App> && flutter analyze && flutter test")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
