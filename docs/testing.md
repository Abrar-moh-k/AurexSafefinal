# Testing

## Laravel

```powershell
cd backend
php artisan migrate:fresh --seed --force
php artisan test
find app routes database tests -name '*.php' -print0 | xargs -0 -n1 php -l
```

On Windows PowerShell, use the project-provided scripts or run `Get-ChildItem -Recurse app,routes,database,tests -Filter *.php | ForEach-Object { php -l $_.FullName }`.

Feature coverage includes customer authentication and marketplace flows, vendor onboarding, catalog ownership, order and service-request workflows, finance hardening, reports, human chat, notifications, complaint isolation, and upload validation.

## Python

```powershell
cd python/chatbot_ai
python -m unittest -v test_app.py
python -m py_compile app.py
```

The AI tests cover structured product fallback, explicit human handoff, confidence bounds, and scoped order-tracking context.

## Flutter

When Flutter SDK is available:

```powershell
cd flutter
flutter analyze
flutter test
```

The repository also includes a Tree-sitter Dart syntax audit used when Flutter SDK is unavailable. It checks all Admin and Vendor modules, imports, and required symbols. Syntax validation is not a substitute for a real Flutter build; release APK/Web testing must run on a machine with Flutter SDK and platform tooling.

## Security acceptance tests

A customer must not access Vendor APIs, a vendor must not access Admin APIs, Vendor A must not read Vendor B resources, and a customer must not read another customer's order. AI context must be scoped by the authenticated principal and must not include secrets or mutation tools.
