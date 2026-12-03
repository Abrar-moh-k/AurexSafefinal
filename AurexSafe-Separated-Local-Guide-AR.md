# دليل تشغيل AurexSafe بالبنية المنفصلة

## البنية

```text
AurexSafe/
├── flutter/Customer/
├── flutter/Vendor/
├── flutter/Admin/
├── backend/
└── python/chatbot_ai/
```

كل مجلد Flutter من الثلاثة مشروع مستقل وله `pubspec.yaml` و`lib` و`assets` خاص به. الـBackend وقاعدة البيانات وخدمة Python AI مشتركة بين المشاريع الثلاثة.

## التشغيل على Windows PowerShell

من جذر المشروع:

```powershell
.\scripts\setup.ps1
```

افتح نوافذ Terminal مستقلة وشغّل:

```powershell
.\scripts\start-backend.ps1
.\scripts\start-ai.ps1
.\scripts\start-customer.ps1
.\scripts\start-vendor.ps1
.\scripts\start-admin.ps1
```

لا تشغّل Customer وVendor وAdmin في نفس الجهاز إلا إذا كان الجهاز قادرًا على تشغيل عدة عمليات Flutter. يمكن تشغيل كل تطبيق منفردًا.

## التشغيل اليدوي

### Laravel

```powershell
cd backend
composer install
Copy-Item .env.example .env
php artisan key:generate
New-Item -ItemType Directory -Force database | Out-Null
New-Item -ItemType File -Force database/database.sqlite | Out-Null
php artisan storage:link
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000
```

### Python AI

```powershell
cd python/chatbot_ai
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
$env:PYTHON_SERVICE_KEY = 'dev-aurexsafe-service-key'
$env:AI_MOCK_MODE = 'true'
python -m uvicorn app:app --host 0.0.0.0 --port 8010 --reload
```

اجعل `PYTHON_CHATBOT_KEY=dev-aurexsafe-service-key` في `backend/.env` مساويًا لقيمة `PYTHON_SERVICE_KEY`.

### Customer

```powershell
cd flutter/Customer
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

### Vendor

```powershell
cd flutter/Vendor
flutter pub get
flutter run -t lib/vendor_main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

### Admin

```powershell
cd flutter/Admin
flutter pub get
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

استخدم `127.0.0.1` مع Chrome وiOS Simulator، و`10.0.2.2` مع Android Emulator. الهاتف الفعلي يحتاج إلى عنوان LAN لجهاز التطوير.

## الفحص

من جذر المشروع:

```powershell
python tools/verify.py
```

ومن كل تطبيق Flutter مستقل:

```powershell
flutter analyze
flutter test
```

ومن Backend:

```powershell
cd backend
php artisan test
find app routes database tests -name '*.php' -print0 | xargs -0 -n1 php -l
composer audit --no-interaction
```

في PowerShell استخدم سكربت الاختبار:

```powershell
.\scripts\test-all.ps1
```

## VS Code

افتح جذر مستودع `AurexSafe` في VS Code. من **Run and Debug** ستجد إعدادات Laravel API وPython AI وCustomer وVendor وAdmin وDelivery. يمكن فتح أي مشروع Flutter منفردًا، مثل `flutter/Customer`، والعمل عليه كمشروع مستقل.

## قواعد مهمة

لا تُنشئ `.env` داخل الأرشيف ولا ترفعه إلى Git. لا تستخدم `migrate:fresh` على قاعدة إنتاجية. لا تستخدم HTTP في Release. لا تتصل تطبيقات Flutter بقاعدة البيانات مباشرة. جميع الصلاحيات والملكية تُفرض في Laravel Backend.
