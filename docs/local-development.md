# Local Development on Windows and VS Code

## Requirements

Install PHP 8.3+, Composer, Node/npm if required by Laravel, Python 3.11+, Flutter 3.x with Dart 3.2+, Android Studio, and Visual Studio Code. For MySQL, use XAMPP or Docker. The Laravel test suite uses SQLite where configured.

## Backend

```powershell
cd backend
Copy-Item .env.example .env
composer install
php artisan key:generate
php artisan storage:link
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000
```

Configure `DB_*`, mail settings, and `PYTHON_CHATBOT_URL` in `.env`. Never commit `.env`.

## Python AI

```powershell
cd python/chatbot_ai
py -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
uvicorn app:app --host 0.0.0.0 --port 8010
```

Set `PYTHON_CHATBOT_URL=http://127.0.0.1:8010` for the backend. If the Android Emulator calls a backend running on the Windows host, use `http://10.0.2.2:8000/api` in the Flutter configuration instead of `localhost`. A physical device must use the Windows host LAN IP.

## Flutter

```powershell
cd flutter
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
flutter run -t lib/vendor_main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

The exact API base URL must be made configurable in the Flutter constants/configuration. Do not hard-code a host that is incorrect for the selected device.
