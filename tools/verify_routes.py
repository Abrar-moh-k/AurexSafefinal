#!/usr/bin/env python3
"""Route/controller/model cross-reference for the AurexSafe Laravel backend.

No PHP binary is required. Checks that:
  * every `[X::class, 'method']` route resolves to a real controller file and
    a real method on it (including apiResource), and every `XController::class`
    from a fully-qualified import line;
  * every class imported via `use App\\...` exists on disk where referenced;
  * every `App\\Models\\Foo` resolves to app/Models/Foo.php;
  * `$var->relation` accesses inside controllers resolve to a declared method.

Usage:  python3 tools/verify_routes.py            (from repo root)
Exit code 1 if any finding, 0 otherwise.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BACKEND = ROOT / "backend"

# Relationship/proxy methods that Eloquent or the framework provides.
ELOQUENT = {
    "fresh", "tokens", "currentAccessToken", "save", "increment", "decrement",
    "forceFill", "load", "when", "where", "findOrNew", "whereKey", "updateOrCreate",
    "firstOrNew", "firstOrCreate", "loadMissing", "refresh", "replicate", "push",
    "getKey", "getAttribute", "setAttribute", "toArray", "toJson", "delete",
    "associate", "dissociate", "attach", "detach", "sync", "syncWithoutDetaching",
    "createToken", "revoke", "can", "cannot", "hasRole", "hasPermission",
    "update", "relationLoaded", "getRelation", "setRelation", "is", "isNot",
    "fill", "only", "except", "value", "pluck", "count", "exists", "sum", "avg",
    "incrementEach", "decrementEach", "touch", "restore", "forceDelete", "trashed",
    "withCount", "withSum", "staticQuery", "newQuery", "lockForUpdate",
    "loadCount", "filled", "integer", "string", "validate", "input", "boolean",
}

RESOURCE_METHODS = {"index", "store", "show", "update", "destroy"}


def psr_path(fqcn: str) -> Path:
    return BACKEND / (fqcn.replace("App\\", "app/").replace("\\", "/") + ".php")


def route_lines(routes: str):
    """Yield (line, prefix_stack) so prefixed groups resolve to real paths."""
    stack: list[str] = []
    for line in routes.splitlines():
        for prefix in re.findall(r"Route::prefix\('([^']+)'\)", line):
            stack.append(prefix)
        yield line, list(stack)
        if line.strip().startswith("});"):
            if stack:
                stack.pop()


def check_routes():
    routes = (BACKEND / "routes/api.php").read_text(encoding="utf-8")
    aliases: dict[str, str] = {}
    for fqcn, alias in re.findall(r"^use\s+(App\\[A-Za-z0-9_\\]+)(?:\s+as\s+(\w+))?;", routes, re.M):
        aliases.setdefault(fqcn.split("\\")[-1], fqcn)
        if alias:
            aliases[alias] = fqcn

    problems: list[str] = []
    used: set[str] = set()
    cache: dict[Path, str] = {}

    def read(path: Path) -> str:
        if path not in cache:
            cache[path] = path.read_text(encoding="utf-8")
        return cache[path]

    for line, _prefix in route_lines(routes):
        for cls, method in re.findall(r"\[\s*(\w+)::class\s*,\s*'([A-Za-z0-9_]+)'\s*\]", line):
            used.add(cls)
            fqcn = aliases.get(cls, cls if cls.startswith("App\\") else None)
            if fqcn is None:
                problems.append(f"route uses unknown controller alias: {cls}")
                continue
            path = psr_path(fqcn)
            if not path.exists():
                problems.append(f"route controller file missing: {fqcn}")
                continue
            if not re.search(rf"function\s+{method}\s*\(", read(path)):
                problems.append(f"{fqcn}::{method} not found")

        # apiResource('x', Controller::class)
        for resource in re.findall(r"Route::apiResource\('([^']+)'\s*,\s*(\w+)::class", line):
            used.add(resource)
            fqcn = aliases.get(resource)
            if fqcn is None:
                continue
            path = psr_path(fqcn)
            if not path.exists():
                problems.append(f"apiResource controller file missing: {fqcn}")
                continue
            for method in RESOURCE_METHODS:
                if not re.search(rf"function\s+{method}\s*\(", read(path)):
                    problems.append(f"{fqcn}::{method} missing (needed by apiResource '{resource}')")

        # fully-qualified \App\...\XController::class inside the route definition
        for quoted in re.findall(r"\[\\?(App\\[A-Za-z0-9_\\]+)::class", line):
            if not psr_path("\\" + quoted).exists() and not psr_path(quoted).exists():
                problems.append(f"fully-qualified controller file missing: {quoted}")
            used.add(quoted.split("\\")[-1])

    return problems, used


def check_imports(used: set[str]):
    problems: list[str] = []
    for file in (BACKEND / "routes").rglob("*.php"):
        text = file.read_text(encoding="utf-8")
        for fqcn in re.findall(r"^use\s+(App\\[A-Za-z0-9_\\]+);", text, re.M):
            if not psr_path(fqcn).exists():
                problems.append(f"{file.name}: use {fqcn} -> file missing")
    return problems


def check_models():
    problems: list[str] = []
    for file in BACKEND.rglob("*.php"):
        if "vendor" in file.parts:
            continue
        text = file.read_text(encoding="utf-8", errors="replace")
        for fqcn in set(re.findall(r"\bApp\\Models\\([A-Za-z0-9_]+)", text)):
            if not (BACKEND / "app" / "Models" / f"{fqcn}.php").exists():
                problems.append(f"{file.relative_to(ROOT)}: App\\Models\\{fqcn} missing")
    return problems


def check_relations():
    """`$var->name(` where the class of $var is inferable from a local import."""
    problems: list[str] = []
    for file in list((BACKEND / "app/Http/Controllers").rglob("*.php")) + list((BACKEND / "app/Services").rglob("*.php")):
        text = file.read_text(encoding="utf-8", errors="replace")
        models = {m.split("\\")[-1]: m for m in re.findall(r"^use\s+(App\\Models\\[A-Za-z0-9_]+);", text, re.M)}
        if not models:
            continue
        bodies = {name: (psr_path(fqcn).read_text(encoding="utf-8", errors="replace") if psr_path(fqcn).exists() else "")
                  for name, fqcn in models.items()}
        # $delivery = Delivery::...  /  Delivery $delivery
        for model, var in re.findall(r"\b([A-Z][A-Za-z0-9_]*)\s+\$(\w+)", text):
            if model not in models:
                continue
            if var == "request":
                continue
            body = bodies[model]
            for rel in set(re.findall(rf"\${var}->([a-zA-Z_][\w]*)\s*\(", text)):
                if rel in ELOQUENT:
                    continue
                if not re.search(rf"function\s+{rel}\s*\(", body):
                    problems.append(f"{file.name}: ${var}->{rel}() not on {model}")
    return problems


def main() -> int:
    problems: list[str] = []
    route_problems, used = check_routes()
    problems += route_problems
    problems += check_imports(used)
    problems += check_models()
    problems += check_relations()

    for item in sorted(set(problems)):
        print(item)
    print(f"\n{len(set(problems))} findings | {len(used)} controllers referenced")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
