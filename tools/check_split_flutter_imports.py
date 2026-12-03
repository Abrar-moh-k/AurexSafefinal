from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'AurexSafe-Flutter'
IMPORT_RE = re.compile(r"import\s+'([^']+)'\s*;")


def resolve_import(file: Path, value: str) -> Path | None:
    if value.startswith('package:flutter/') or value.startswith('dart:'):
        return None
    if value.startswith('package:'):
        return None
    if not value.startswith('.'):
        return None
    candidate = (file.parent / value).resolve()
    if candidate.suffix:
        return candidate if candidate.is_file() else None
    dart = candidate.with_suffix('.dart')
    return dart if dart.is_file() else None


def main() -> None:
    failures: list[str] = []
    for app in ('Customer', 'Vendor', 'Admin'):
        app_root = ROOT / app
        for dart_file in app_root.rglob('*.dart'):
            text = dart_file.read_text(encoding='utf-8')
            for import_value in IMPORT_RE.findall(text):
                if import_value.startswith('.') and resolve_import(dart_file, import_value) is None:
                    failures.append(f'{app}: {dart_file}: {import_value}')
    if failures:
        print('BROKEN_RELATIVE_IMPORTS')
        print('\n'.join(failures))
        raise SystemExit(1)
    for app in ('Customer', 'Vendor', 'Admin'):
        files = list((ROOT / app).rglob('*.dart'))
        print(f'{app}: {len(files)} Dart files; relative imports resolved')


if __name__ == '__main__':
    main()
