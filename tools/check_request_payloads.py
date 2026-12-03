"""Cross-check Flutter request bodies against Laravel validation rules.

A payload key that Laravel never validates is silently dropped, and a *required*
field that Flutter never sends produces a 422 at runtime.  Both happened in this
repository (Vendor chat sent ``message`` while Laravel required ``body``).

The check is heuristic and intentionally conservative:

* Laravel ``$request->validate([...])`` blocks under ``backend/app/Http/Controllers``
  are parsed into ``(controller key, validated keys)``.  The controller key is the
  namespace-qualified class name, because several apps have e.g. an
  ``AccountController`` of their own.
* Every ``.post/.put/.patch(<path>, body: {...})`` call in the Flutter apps is
  mapped to a controller through its URL path.
* Keys that Laravel never sees as body fields are ignored: route parameters,
  ``*_confirmation`` (consumed by the ``confirmed`` rule) and generic query flags.

Usage::

    python tools/check_request_payloads.py
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from flutter_apps import APPS, REPO_ROOT  # noqa: E402

CONTROLLERS = REPO_ROOT / "backend" / "app" / "Http" / "Controllers" / "Api"
FORM_REQUESTS = REPO_ROOT / "backend" / "app" / "Http" / "Requests"
ROUTES = REPO_ROOT / "backend" / "routes" / "api.php"

NAMESPACE_RE = re.compile(r"^namespace\s+([^;]+);", re.M)
CLASS_RE = re.compile(r"^class\s+(\w+)", re.M)
VALIDATE_CALL_RE = re.compile(r"\$\w+->validate\(\s*\[")
KEY_RE = re.compile(r"'([a-z0-9_]+(?:\.[a-z0-9_*]+)*)'\s*=>")


def validate_blocks(text: str) -> list[str]:
    """Return the body of every ``$x->validate([...])`` array in ``text``.

    Rule arrays nest (``['required', Rule::in(['a','b'])]``) so a regex cannot find
    the closing bracket reliably; scan with a bracket counter instead.
    """
    blocks: list[str] = []
    for call in VALIDATE_CALL_RE.finditer(text):
        start = call.end() - 1
        depth = 0
        for index in range(start, len(text)):
            char = text[index]
            if char == "[":
                depth += 1
            elif char == "]":
                depth -= 1
                if depth == 0:
                    blocks.append(text[start + 1 : index])
                    break
    return blocks

IGNORED_KEYS = {
    "id",
    "ids",
    "type",
    "status",
    "action",
    "per_page",
    "page",
    "sort",
    "order",
    "search",
    "q",
    "file",
}

# matches `_api.post(...)`, `_apiClient.put(...)` and `ApiClient().post(...)`
CALL_RE = re.compile(r"(?:ApiClient\(\)|\w*(?:api|Api)\w*)\.(?:post|put|patch)\(")
PAYLOAD_RE = re.compile(r"body:\s*\{")
PAYLOAD_KEY_RE = re.compile(r"(?:^|[{,\[])\s*(?:if\s*\([^)]*\)\s*)?'([a-z0-9_]+)'\s*:", re.M)
PATH_ARG_RE = re.compile(
    r"""^\s*(?:AppConstants\.(\w+)|'((?:\$\{AppConstants\.\w+\}|AppConstants\.\w+|[^'])*)')""",
    re.S,
)
PREFIX_RE = re.compile(r"""Route::prefix\('([^']*)'\)""")
RESOURCE_RE = re.compile(r"""Route::apiResource\('([^']+)',\s*([A-Za-z\\]+)::class""")
USE_ALIAS_RE = re.compile(r"""^use\s+([A-Za-z\\]+)\s+as\s+(\w+);""", re.M)
ROUTE_RE = re.compile(r"""Route::(get|post|put|patch|delete)\('([^']*)',\s*\[?([A-Za-z\\]+)::class""")


def controller_validations() -> dict[str, set[str]]:
    """Map ``App\\Http\\Controllers\\Api\\Vendor\\ChatController`` -> validated keys.

    Validation rules live either inline (``$request->validate([...])``) or in a
    ``App\\Http\\Requests\\*`` FormRequest.  FormRequest rules are merged into every
    controller whose type-hinted parameter references them.
    """
    form_rules: dict[str, set[str]] = {}
    for path in FORM_REQUESTS.rglob("*.php"):
        text = path.read_text(encoding="utf-8")
        namespace = NAMESPACE_RE.search(text)
        klass = CLASS_RE.search(text)
        if not namespace or not klass:
            continue
        keys = set(KEY_RE.findall(text))
        form_rules[f"{namespace.group(1).strip()}\\{klass.group(1)}"] = keys

    result: dict[str, set[str]] = {}
    for path in CONTROLLERS.rglob("*.php"):
        text = path.read_text(encoding="utf-8")
        namespace = NAMESPACE_RE.search(text)
        klass = CLASS_RE.search(text)
        if not namespace or not klass:
            continue
        key = f"{namespace.group(1).strip()}\\{klass.group(1)}"
        keys: set[str] = set()
        for block in validate_blocks(text):
            keys |= set(KEY_RE.findall(block))
        for form, rules in form_rules.items():
            short = form.rsplit("\\", 1)[-1]
            if re.search(rf"\b{re.escape(short)}\s+\$\w+", text):
                keys |= rules
                result.setdefault(f"__form__{short}", set()).update(rules)
        result[key] = keys
    return result


def scope_of(controller: str) -> str | None:
    """``...\\Api\\Vendor\\AuthController`` -> ``Vendor``; ``...\\Api\\AuthController`` -> None."""
    parts = controller.split("\\")
    if len(parts) >= 2 and parts[-2] in {"Admin", "Customer", "Vendor", "Delivery"}:
        return parts[-2]
    return None


def qualify(controller: str, scope: str | None) -> str:
    if "\\" in controller:
        return controller
    base = "App\\Http\\Controllers\\Api"
    return f"{base}\\{scope}\\{controller}" if scope else f"{base}\\{controller}"


def _qualify(controller: str, segments: list[str], known: set[str]) -> str:
    """Resolve an unqualified controller using the path's own scope prefix."""
    if "\\" in controller:
        return controller
    scope = next((s.capitalize() for s in segments if s in SCOPES), None)
    base = "App\\Http\\Controllers\\Api"
    if scope:
        scoped = f"{base}\\{scope}\\{controller}"
        if scoped in known:
            return scoped
    # controllers used across every role (Auth, Account) live one level up
    return f"{base}\\{controller}"


def route_table(known: set[str] | None = None) -> list[tuple[list[str], str]]:
    """[(path segments, fully-qualified controller)] expanded through prefixes."""
    known = known or set()
    text = ROUTES.read_text(encoding="utf-8")
    aliases = {alias: fqn for fqn, alias in USE_ALIAS_RE.findall(text)}
    table: list[tuple[list[str], str]] = []
    prefixes: list[tuple[int, str]] = []
    depth = 0
    for line in text.splitlines():
        stripped = line.strip()
        match = PREFIX_RE.search(stripped)
        if match and "group(" in stripped:
            prefixes.append((depth, match.group(1)))
        for _, route_path, controller in ROUTE_RE.findall(stripped):
            full = "/".join(p.strip("/") for p in [*[p for _, p in prefixes], route_path] if p.strip("/"))
            path_segments = [s for s in full.split("/") if s]
            table.append((path_segments, _qualify(aliases.get(controller, controller), path_segments, known)))
        for resource, controller in RESOURCE_RE.findall(stripped):
            base = "/".join(p.strip("/") for p in [*[p for _, p in prefixes], resource] if p.strip("/"))
            path_segments = [s for s in base.split("/") if s]
            table.append((path_segments, _qualify(aliases.get(controller, controller), path_segments, known)))
        depth += stripped.count("{") - stripped.count("}")
        while prefixes and depth <= prefixes[-1][0]:
            prefixes.pop()
    return table


SCOPES = ("customer", "vendor", "admin", "delivery")


def resolve_controller(path: str, table: list[tuple[list[str], str]]) -> str | None:
    """Find the controller for ``path``.

    Controllers declared in the same namespace as routes/api.php (e.g.
    ``AuthController``) are referenced unqualified in the route file.  The owning
    namespace is derived from the path segment (``/customer/...`` -> ``Customer``).
    """
    candidate = [s for s in re.sub(r"\$\{[^}]*\}", "*", path).split("/") if s]
    candidate = ["*" if seg.startswith("$") or "$" in seg else seg for seg in candidate]
    found: str | None = None
    for segments, controller in table:
        if len(segments) != len(candidate):
            continue
        if all(re.sub(r"\{[^}]*\}", "*", a) == b or b == "*" for a, b in zip(segments, candidate)):
            found = controller
    return found


def _balanced_body(source: str, start: int) -> str | None:
    """Return the text of the ``{...}`` map that starts at ``start``."""
    depth = 0
    for index in range(start, len(source)):
        char = source[index]
        if char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                return source[start : index + 1]
    return None


def scan_app(app, table, validations) -> tuple[list[str], int]:
    problems: list[str] = []
    mapped = 0
    global_constants: dict[str, str] = {}
    for candidate in app.lib.rglob("app_constants.dart"):
        global_constants.update(
            re.findall(r"""static const String (\w+)\s*=\s*'(/[^']*)'""", candidate.read_text(encoding="utf-8"))
        )
    for path in sorted(app.lib.rglob("*.dart")):
        source = path.read_text(encoding="utf-8")
        constants = dict(
            re.findall(r"""static const String (\w+)\s*=\s*'(/[^']*)'""", source)
        )
        for call in CALL_RE.finditer(source):
            # the payload must belong to *this* call: stop at the closing `);`
            window = source[call.end() : call.end() + 900]
            close = window.find(");")
            if close != -1:
                window = window[:close]
            payload_open = PAYLOAD_RE.search(window)
            if not payload_open:
                continue
            # the path argument sits between the '(' and the 'body:' keyword
            arguments = window[: payload_open.start()]
            path_arg = PATH_ARG_RE.search(arguments)
            if not path_arg:
                continue
            const_name, literal = path_arg.groups()
            if const_name:
                url = constants.get(const_name) or global_constants.get(const_name)
                if url is None:
                    continue
            else:
                url = literal
                # '${AppConstants.vendorChatPath}/$id/messages' -> real constant value
                url = re.sub(
                    r"\$\{AppConstants\.(\w+)\}",
                    lambda m: constants.get(m.group(1)) or global_constants.get(m.group(1)) or "",
                    url,
                )

            body = _balanced_body(window, payload_open.end() - 1)
            if body is None:
                continue
            payload = set(PAYLOAD_KEY_RE.findall(body))
            if not payload:
                continue
            controller = resolve_controller(url, table)
            if controller is None:
                line = source[: call.start()].count("\n") + 1
                problems.append(
                    f"{app.name}: {path.relative_to(app.root)}:{line} {url} matches no Laravel route"
                )
                continue
            if controller not in validations:
                line = source[: call.start()].count("\n") + 1
                problems.append(
                    f"{app.name}: {path.relative_to(app.root)}:{line} {url} maps to {controller.rsplit(chr(92), 1)[-1]}, "
                    "which has no recognised validation rules"
                )
                continue
            mapped += 1
            allowed = (
                validations[controller]
                | IGNORED_KEYS
                | {rule.rsplit(".", 1)[-1] for rule in validations[controller] if "." in rule}
            )
            unknown = {
                key
                for key in payload
                if key not in allowed and not key.endswith("_confirmation")
            }
            if unknown:
                line = source[: call.start()].count("\n") + 1
                problems.append(
                    f"{app.name}: {path.relative_to(app.root)}:{line} "
                    f"{url} -> {controller.rsplit(chr(92), 1)[-1]} never validates {sorted(unknown)}"
                )
    return problems, mapped


_KNOWN: set[str] = set()


def main() -> int:
    validations = controller_validations()
    table = route_table(set(validations))
    if not validations or not table:
        print("FAILED: could not parse Laravel controllers or routes.")
        return 1

    problems: list[str] = []
    total_mapped = 0
    for app in APPS:
        app_problems, mapped = scan_app(app, table, validations)
        problems.extend(app_problems)
        total_mapped += mapped
        status = "OK" if not app_problems else f"{len(app_problems)} problem(s)"
        print(f"{app.name:<9} {mapped:>3} request bodies mapped  {status}")

    print(f"\nControllers with validation rules: {len(validations)}")
    if problems:
        print()
        for problem in problems:
            print(f"  - {problem}")
        print(f"\nFAILED: {len(problems)} request payload(s) use keys Laravel never validates.")
        return 1
    if total_mapped == 0:
        print("FAILED: no request bodies were mapped; refusing to report success.")
        return 1
    print(f"PASSED: {total_mapped} Flutter request bodies use only keys their Laravel controller validates.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
