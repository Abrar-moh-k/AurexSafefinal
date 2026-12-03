#!/usr/bin/env python3
"""Structural PHP checks without a PHP binary.

Catches the failure modes a linter would catch first:
  * truncated files (no trailing `}`/`;`/`?>`),
  * unbalanced braces/brackets/parens (strings, comments and heredocs stripped),
  * `<?php` opening tag missing,
  * declared `namespace` not matching the PSR-4 path.

Usage:  python3 tools/verify_php.py [dirs...]   (default: backend/app backend/routes ...)
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_DIRS = ["backend/app", "backend/routes", "backend/database", "backend/tests", "backend/config"]


def strip_php(text: str) -> str:
    out, i, n = [], 0, len(text)
    while i < n:
        ch, nxt = text[i], text[i + 1] if i + 1 < n else ""
        if ch == "/" and nxt == "/":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == "#" and nxt != "[":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == "/" and nxt == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                i += 1
            i += 2
            continue
        if ch in "\"'":
            quote = ch
            i += 1
            while i < n:
                if text[i] == "\\":
                    i += 2
                    continue
                if text[i] == quote:
                    i += 1
                    break
                i += 1
            out.append('""')
            continue
        if text.startswith("<<<", i):  # heredoc / nowdoc
            m = re.match(r"<<<\s*'?([A-Za-z_]\w*)'?\r?\n", text[i:])
            if m:
                label = m.group(1)
                end = re.search(rf"^\s*{label}\s*;?\s*$", text[i:], re.M)
                if end:
                    i += end.end()
                    out.append('""')
                    continue
        out.append(ch)
        i += 1
    return "".join(out)


def balance(code: str) -> str | None:
    pairs = {"{": "}", "(": ")", "[": "]"}
    stack: list[tuple[str, int]] = []
    for idx, ch in enumerate(code):
        if ch in pairs:
            stack.append((pairs[ch], idx))
        elif ch in "})]":
            if not stack:
                return f"unexpected {ch!r} at line {code[:idx].count(chr(10)) + 1}"
            expected, pos = stack.pop()
            if expected != ch:
                return f"mismatched {ch!r} at line {code[:idx].count(chr(10)) + 1} (opened {expected!r} line {code[:pos].count(chr(10)) + 1})"
    if stack:
        expected, pos = stack[-1]
        return f"unclosed {expected!r} opened at line {code[:pos].count(chr(10)) + 1}"
    return None


def main(argv: list[str]) -> int:
    dirs = argv or DEFAULT_DIRS
    files: list[Path] = []
    for d in dirs:
        p = ROOT / d
        if p.is_dir():
            files.extend(sorted(p.rglob("*.php")))
        elif p.exists():
            files.append(p)

    fatal = 0
    for path in files:
        text = path.read_text(encoding="utf-8", errors="replace")
        rel = path.relative_to(ROOT)

        if not text.lstrip().startswith("<?php"):
            print(f"TAG   {rel}: does not start with <?php")
            fatal += 1

        stripped = text.rstrip()
        if not stripped.endswith(("}", ";", "?>")):
            print(f"TAIL  {rel}: file ends with {stripped[-30:]!r}")
            fatal += 1

        problem = balance(strip_php(text))
        if problem:
            print(f"BRACE {rel}: {problem}")
            fatal += 1

        ns = re.search(r"^namespace\s+([A-Za-z0-9_\\]+);", text, re.M)
        if ns and "backend/app/" in str(rel).replace("\\", "/"):
            parts = str(rel).split("backend/app/", 1)[1][:-4].split("/")[:-1]
            expected = "\\".join(["App"] + parts)
            if ns.group(1) != expected:
                print(f"NS    {rel}: namespace {ns.group(1)} != path {expected}")
                fatal += 1

    print(f"\nchecked {len(files)} php files | fatal={fatal}")
    return 1 if fatal else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
