# AurexSafe Complete Integrated System

AurexSafe is a unified multi-vendor marketplace for technical products, cybersecurity, and technical services. It contains a Customer app, a Vendor app, an Admin web panel, a Delivery driver app, one Laravel API/database, and one Python AI service.

## Repository map

```text
backend/                 Laravel 12 API, migrations, feature tests
flutter/Customer/        Customer app            (lib/main.dart)
flutter/Vendor/          Vendor app              (lib/vendor_main.dart)
flutter/Admin/           Admin web panel         (lib/admin_main.dart)
flutter/Delivery/        Delivery driver app     (lib/main.dart)
python/chatbot_ai/       FastAPI AI service
docs/                    Architecture, API, database, auth, AI, testing, troubleshooting
scripts/                 PowerShell setup/start/test scripts
tools/                   Verification gates (see "Verification" below)
.vscode/                 Launch and task configuration
```

## Quick start on Windows

Install PHP 8.3+, Composer, Python 3.11+, Flutter/Dart, Android Studio, and VS Code. Start MySQL through XAMPP if using MySQL, or use the configured SQLite development database.

```powershell
.\scripts\setup.ps1
.\scripts\start-ai.ps1
.\scripts\start-backend.ps1
```

In separate VS Code terminals, run:

```powershell
.\scripts\start-customer.ps1
.\scripts\start-vendor.ps1
.\scripts\start-admin.ps1      # also: .\scripts\start-delivery.ps1
```

The Android Emulator uses `10.0.2.2` to reach the Windows host. Chrome Admin uses `127.0.0.1`. A physical device must use the Windows host LAN IP.

## Environment

Copy `backend/.env.example` to `backend/.env`, then run `php artisan key:generate`. Configure database, mail, storage, and the internal Python AI URL. Copy `python/chatbot_ai/.env.example` to a local `.env` inside that service if provider configuration is required. Never commit either `.env` file or production secrets.

## Entry points

```powershell
cd flutter/Customer
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

```powershell
cd flutter/Vendor   ; flutter run -t lib/vendor_main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
cd flutter/Admin    ; flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
cd flutter/Delivery ; flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

Every app bundles its own `Cairo` and `Poppins` font files and declares them in
its `pubspec.yaml`, so the Arabic-first visual identity is identical on every
platform without relying on system fonts.

## Verification

`tools/verify.py` runs the static gates that work without PHP or the Flutter SDK.
Each gate fails when it inspects zero files, so a green run means real work happened:

```bash
python3 tools/verify.py
```

| Gate | What it proves |
|---|---|
| `tools/check_php_syntax.py` | Every PHP file under `backend/{app,routes,database,tests,config,bootstrap}` parses (Tree-sitter; structural, not a replacement for `php -l`). |
| `tools/parse_split_flutter_projects.py` | Every Dart file in all four apps parses; relative and self-package imports resolve; every asset and font family used from Dart exists and is declared. |
| `tools/check_flutter_api_contract.py` | Every API path a Flutter app uses resolves to a real route in `backend/routes/api.php` (prefixes and `apiResource` expanded). |
| `tools/check_request_payloads.py` | Every Flutter JSON request body only sends keys its Laravel controller actually validates. |
| Python unittest | `python/chatbot_ai/test_app.py` passes. |

Commands that need the real toolchains (run these before any release):

```powershell
.\scripts\test-all.ps1
```

That script runs `php artisan test`, `php -l` on every PHP file, `composer audit`,
the Python suite, all static gates above, and `flutter pub get` / `flutter analyze` /
`flutter test` in each of the four apps.

## Key security properties

Laravel enforces authentication, role, permission, and ownership. Vendor data is scoped from the authenticated vendor relationship. AI keys remain server-side. AI receives restricted context and cannot directly mutate wallets, commissions, orders, or private data. Reports are read-only and do not move money. Uploads are validated by MIME and size and stored through Laravel's filesystem abstraction.

See [`docs/architecture.md`](docs/architecture.md), [`docs/api.md`](docs/api.md), [`docs/local-development.md`](docs/local-development.md), and [`docs/troubleshooting.md`](docs/troubleshooting.md) for the complete operating guide.
