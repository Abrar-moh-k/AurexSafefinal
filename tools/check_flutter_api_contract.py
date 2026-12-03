"""Check that every Dart API path used by a Flutter app exists in Laravel.

Each app keeps its endpoint strings in ``lib/core/constants/app_constants.dart``.
This tool extracts those ``'/...'`` literals plus any inline ``'/...'`` path passed
straight to the ApiClient, then verifies the path is reachable in
``backend/routes/api.php``.

Three subtleties are handled:

* Route groups use nested ``Route::prefix(...)`` blocks, so the tool tracks nesting
  depth and builds the full concrete path.
* ``Route::apiResource`` expands to its five RESTful routes.
* A constant such as ``customerChatPath = '/customer/chat'`` is often used as a
  *prefix* (``'${AppConstants.customerChatPath}/$threadId'``).  Prefix constants are
  matched against any route that starts with them; exact constants must match a
  full route including route-model parameters.

Usage::

    python tools/check_flutter_api_contract.py
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from flutter_apps import APPS, REPO_ROOT  # noqa: E402

ROUTES_FILE = REPO_ROOT / "backend" / "routes" / "api.php"

CONST_RE = re.compile(r"""static const String (\w+)\s*=\s*'(/[^']*)'""")
INLINE_RE = re.compile(r"""[._]apiClient\.[a-z]+\(\s*'(/[^']*)'""")
INLINE_MULTILINE_RE = re.compile(r"""[._]apiClient\.[a-z]+\(\s*\n\s*'(/[^']*)'""")
PREFIX_RE = re.compile(r"""Route::prefix\('([^']*)'\)""")
RESOURCE_RE = re.compile(r"""Route::apiResource\('([^']+)',""")
ROUTE_RE = re.compile(r"""Route::(get|post|put|patch|delete)\('([^']*)'""")

RESOURCE_VERBS = ("", "/{id}")


def laravel_paths() -> set[str]:
    """Expand ``api.php`` (including nested prefixes) into concrete path strings."""
    text = ROUTES_FILE.read_text(encoding="utf-8")
    paths: set[str] = set()
    prefixes: list[tuple[int, str]] = []
    depth = 0
    for line in text.splitlines():
        stripped = line.strip()
        prefix_match = PREFIX_RE.search(stripped)
        if prefix_match and "group(" in stripped:
            prefixes.append((depth, prefix_match.group(1)))
        resource_match = RESOURCE_RE.search(stripped)
        if resource_match:
            base = "/".join(p.strip("/") for p in [*[p for _, p in prefixes], resource_match.group(1)] if p.strip("/"))
            for suffix in RESOURCE_VERBS:
                paths.add("/" + base + suffix)
        for match in ROUTE_RE.finditer(stripped):
            full = "/".join(
                p.strip("/") for p in [*[p for _, p in prefixes], match.group(2)] if p.strip("/")
            )
            paths.add("/" + full)
        depth += stripped.count("{") - stripped.count("}")
        while prefixes and depth <= prefixes[-1][0]:
            prefixes.pop()
    return paths


def normalize(path: str) -> str:
    path = path.split("?")[0]
    path = re.sub(r"\$\{[^}]*\}", "*", path)
    # dynamic tail (f-string / interpolation) -> wildcard segment, not a literal suffix
    path = re.sub(r"/?\$\w+.*$", "", path) or "/"
    path = re.sub(r"\{[^}]*\}", "*", path)
    return path.rstrip("/")


def segments(path: str) -> list[str]:
    return [segment for segment in normalize(path).split("/") if segment]


def route_matches(candidate: str, route: str, prefix_constant: bool) -> bool:
    cand, rout = segments(candidate), segments(route)
    if prefix_constant:
        if len(cand) > len(rout):
            return False
    elif len(cand) != len(rout):
        return False
    return all(c == r or c == "*" or r == "*" for c, r in zip(cand, rout))


def collect_usage(app) -> tuple[dict[str, str], set[str], list[str]]:
    """Return (constants, inline literals, unused constant names)."""
    constants_file = app.lib / "core" / "constants" / "app_constants.dart"
    constants = dict(CONST_RE.findall(constants_file.read_text(encoding="utf-8")))
    sources = {path: path.read_text(encoding="utf-8") for path in app.lib.rglob("*.dart")}
    bodies = "\n".join(sources.values())
    used: set[str] = set()
    inline: set[str] = set()
    for name in constants:
        if f"AppConstants.{name}" in bodies.replace("static const String", ""):
            # ignore the declaration itself
            occurrences = len(re.findall(rf"AppConstants\.{re.escape(name)}\b", bodies))
            if occurrences > 1 or name not in bodies.split("static const String")[0]:
                used.add(name)
    for path in sources.values():
        inline |= set(INLINE_RE.findall(path))
        inline |= set(INLINE_MULTILINE_RE.findall(path))
    unused = sorted(set(constants) - used)
    return {name: constants[name] for name in used}, inline, unused


def main() -> int:
    routes = laravel_paths()
    if not routes:
        print("FAILED: no Laravel routes were extracted; check backend/routes/api.php.")
        return 1

    print(f"Laravel routes discovered: {len(routes)}")
    total_checked = 0
    failures: list[str] = []
    for app in APPS:
        constants_file = app.lib / "core" / "constants" / "app_constants.dart"
        if not constants_file.is_file():
            failures.append(f"{app.name}: {constants_file.relative_to(REPO_ROOT)} is missing")
            continue
        used, inline, unused = collect_usage(app)
        sources = {path: path.read_text(encoding="utf-8") for path in app.lib.rglob("*.dart")}
        checked = 0

        for name, path in sorted(used.items()):
            prefix_usage = any(
                re.search(rf"AppConstants\.{re.escape(name)}\}}/", source)
                or re.search(rf"AppConstants\.{re.escape(name)}\s*\+\s*'/", source)
                for source in sources.values()
            )
            if not any(route_matches(path, route, prefix_usage) for route in routes):
                kind = "prefix" if prefix_usage else "exact"
                failures.append(f"{app.name}: {name} = {path} ({kind}) has no matching Laravel route")
            checked += 1

        for path in sorted(inline):
            if not any(route_matches(path, route, True) for route in routes):
                failures.append(f"{app.name}: inline path {path} has no matching Laravel route")
            checked += 1

        total_checked += checked
        note = f" ({len(unused)} unused constant strings)" if unused else ""
        print(f"{app.name:<9} {checked:>3} API paths checked{note}")

    if failures:
        print()
        for failure in failures:
            print(f"  - {failure}")
        print(f"\nFAILED: {len(failures)} path(s) with no matching Laravel route.")
        return 1
    if total_checked == 0:
        print("FAILED: no API paths were checked; refusing to report success.")
        return 1
    print(f"\nPASSED: {total_checked} Flutter API paths resolve to a Laravel route.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
