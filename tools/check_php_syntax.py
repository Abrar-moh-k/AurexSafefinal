"""Structural PHP gate for the Laravel backend.

CI and the local sandbox do not always have the ``php`` binary, so this tool parses
every PHP file with Tree-sitter and reports files that do not parse.  It is a
*structural* check: it catches syntax errors, stray braces and truncated files.  It
does not replace ``php -l``, ``php artisan test`` or a static analyser — run those
wherever PHP is installed (``scripts/test-all.ps1`` does).

Usage::

    python tools/check_php_syntax.py
"""

from __future__ import annotations

import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
TARGETS = ("app", "routes", "database", "tests", "config", "bootstrap")

try:  # pragma: no cover
    from tree_sitter import Language, Parser

    import tree_sitter_php as tree_sitter_php

    _parser = Parser(Language(tree_sitter_php.language_php()))
except Exception as exc:  # pragma: no cover
    _parser = None
    _import_error = exc


def main() -> int:
    backend = REPO_ROOT / "backend"
    if not backend.is_dir():
        print("FAILED: backend/ directory not found.")
        return 1
    if _parser is None:
        print("SKIPPED: tree_sitter_php is not installed (pip install tree_sitter tree_sitter_php).")
        print("Run `php -l` / `php artisan test` on a machine with PHP instead.")
        return 0

    files = [path for target in TARGETS for path in sorted((backend / target).rglob("*.php"))]
    if not files:
        print("FAILED: no PHP files were found to inspect.")
        return 1

    errors: list[str] = []
    for path in files:
        if _parser.parse(path.read_bytes()).root_node.has_error:
            errors.append(str(path.relative_to(REPO_ROOT)))

    print(f"PHP files parsed: {len(files)}")
    if errors:
        print()
        for error in errors:
            print(f"  - {error}")
        print(f"\nFAILED: {len(errors)} PHP file(s) do not parse.")
        return 1
    print("\nPASSED: every PHP file parses cleanly (structural check only).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
