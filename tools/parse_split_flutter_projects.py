"""Verify the four AurexSafe Flutter projects.

The tool fails loudly instead of reporting success over an empty file set.  It
checks, for every app under ``flutter/``:

* the project directory, ``pubspec.yaml`` and declared entrypoint exist;
* every Dart file parses (Tree-sitter when available, brace/quote balance
  otherwise);
* every relative import points at a real file;
* every ``package:<self>/...`` import resolves inside the app's own ``lib``;
* every asset and font family referenced from Dart is declared in
  ``pubspec.yaml`` and the font file actually exists on disk.

Usage::

    python tools/parse_split_flutter_projects.py
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from flutter_apps import APPS, dart_files  # noqa: E402

IMPORT_RE = re.compile(r"""import\s+['"]([^'"]+)['"]\s*;""")
ASSET_RE = re.compile(r"""['"](assets/[^'"]+)['"]""")
FONT_FAMILY_RE = re.compile(r"""fontFamily:\s*['"]([^'"]+)['"]""")
PUBSPEC_ASSET_RE = re.compile(r"^\s*-\s+(assets/[^\s#]+)\s*$", re.M)
PUBSPEC_FAMILY_RE = re.compile(r"^\s*-\s+family:\s*([A-Za-z0-9_]+)\s*$", re.M)
PUBSPEC_FONT_FILE_RE = re.compile(r"^\s*-\s+asset:\s*(\S+)\s*$", re.M)

try:  # pragma: no cover - exercised only where the wheels are installed
    from tree_sitter import Language, Parser

    import tree_sitter_dart

    _dart_parser = Parser(Language(tree_sitter_dart.language()))
except Exception:  # pragma: no cover
    _dart_parser = None


def _balanced(source: str) -> bool:
    """Fallback syntax smoke-test: brackets and quotes must balance."""
    stack: list[str] = []
    pairs = {")": "(", "]": "[", "}": "{"}
    quote: str | None = None
    escaped = False
    for char in source:
        if quote:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == quote:
                quote = None
            continue
        if char in "\"'":
            quote = char
        elif char in "([{":
            stack.append(char)
        elif char in ")]}":
            if not stack or stack.pop() != pairs[char]:
                return False
    return not stack and quote is None


def _syntax_error(path: Path) -> str | None:
    raw = path.read_bytes()
    source = raw.decode("utf-8", errors="replace")
    if _dart_parser is not None:
        if _dart_parser.parse(raw).root_node.has_error:
            return "Dart syntax error"
        return None
    return None if _balanced(source) else "unbalanced brackets/quotes"


def check_app(app) -> tuple[list[str], int]:
    errors: list[str] = []
    if not app.root.is_dir():
        return [f"{app.name}: project directory is missing at {app.root}"], 0
    if not app.pubspec.is_file():
        return [f"{app.name}: pubspec.yaml is missing"], 0
    if not (app.root / app.entrypoint).is_file():
        errors.append(f"{app.name}: entrypoint {app.entrypoint} is missing")

    files = dart_files(app)
    if not files:
        return errors + [f"{app.name}: no Dart files found under {app.lib}"], 0

    pubspec = app.pubspec.read_text(encoding="utf-8")
    declared_assets = set(PUBSPEC_ASSET_RE.findall(pubspec))
    declared_families = set(PUBSPEC_FAMILY_RE.findall(pubspec))
    declared_font_files = set(PUBSPEC_FONT_FILE_RE.findall(pubspec))

    for font in sorted(declared_font_files):
        if not (app.root / font).is_file():
            errors.append(f"{app.name}: pubspec declares missing font file {font}")

    used_assets: set[str] = set()
    used_families: set[str] = set()

    for path in files:
        problem = _syntax_error(path)
        if problem:
            errors.append(f"{app.name}: {path.relative_to(app.root)}: {problem}")
            continue
        source = path.read_text(encoding="utf-8")
        used_assets |= set(ASSET_RE.findall(source))
        used_families |= set(FONT_FAMILY_RE.findall(source))

        for target in IMPORT_RE.findall(source):
            if target.startswith("dart:") or target.startswith("package:flutter"):
                continue
            if target.startswith(f"package:{app.package}/"):
                relative = target.split("/", 1)[1]
                resolved = app.lib / relative
                if not resolved.is_file():
                    errors.append(f"{app.name}: {path.relative_to(app.root)}: unresolved {target}")
                continue
            if target.startswith("package:"):
                continue  # third-party package, resolved by `flutter pub get`
            if not target.startswith("."):
                continue
            resolved = (path.parent / target).resolve()
            if resolved.suffix != ".dart":
                resolved = resolved.with_suffix(".dart")
            if not resolved.is_file():
                errors.append(f"{app.name}: {path.relative_to(app.root)}: missing local import {target}")

    for asset in sorted(used_assets):
        if not (app.root / asset).is_file():
            errors.append(f"{app.name}: referenced asset does not exist: {asset}")
        elif asset not in declared_assets:
            errors.append(f"{app.name}: asset referenced in Dart but not declared in pubspec.yaml: {asset}")

    for family in sorted(used_families):
        if family not in declared_families:
            errors.append(
                f"{app.name}: fontFamily '{family}' is used in Dart but no font family "
                "with that name is bundled in pubspec.yaml (Flutter falls back to Roboto)"
            )

    return errors, len(files)


def main() -> int:
    total_files = 0
    all_errors: list[str] = []
    for app in APPS:
        errors, count = check_app(app)
        total_files += count
        all_errors.extend(errors)
        status = "OK" if not errors else f"{len(errors)} problem(s)"
        print(f"{app.name:<9} {count:>3} Dart files  {status}")

    parser_label = "Tree-sitter" if _dart_parser is not None else "bracket-balance fallback"
    print(f"Parser: {parser_label}")
    if all_errors:
        print()
        for error in all_errors:
            print(f"  - {error}")
        print(f"\nFAILED: {len(all_errors)} problem(s) across {total_files} Dart files.")
        return 1
    if total_files == 0:
        print("FAILED: no Dart files were inspected; refusing to report success.")
        return 1
    print(f"\nPASSED: {total_files} Dart files parsed, imports resolved, assets and fonts declared.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
