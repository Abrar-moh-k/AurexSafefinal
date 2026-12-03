from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "flutter"
IMPORT_RE = re.compile(r"^\s*import\s+['\"]([^'\"]+)['\"]")
errors: list[str] = []
checked = 0

for dart_file in sorted(ROOT.glob("*/lib/**/*.dart")):
    for line_number, line in enumerate(dart_file.read_text(encoding="utf-8").splitlines(), 1):
        match = IMPORT_RE.match(line)
        if not match:
            continue
        import_path = match.group(1)
        if not import_path.startswith("."):
            continue
        checked += 1
        target = (dart_file.parent / import_path).resolve()
        if not target.exists():
            errors.append(f"{dart_file}:{line_number}: missing {import_path}")

print(f"Checked relative imports: {checked}")
if errors:
    print("Missing imports:")
    print("\n".join(errors))
    raise SystemExit(1)
print("Relative imports: PASS")
