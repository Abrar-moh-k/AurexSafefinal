# AurexSafe — بنية Flutter المنفصلة والمتكاملة

هذه النسخة تفصل واجهات AurexSafe إلى ثلاثة مشاريع Flutter مستقلة، مع إبقاء Laravel REST API وPython AI مشتركين:

```text
AurexSafe/
├── flutter/
│   ├── Customer/   مشروع Flutter مستقل للعميل
│   ├── Vendor/     مشروع Flutter مستقل للتاجر
│   ├── Admin/      مشروع Flutter مستقل للوحة الإدارة
│   └── Delivery/   مشروع Flutter مستقل للمندوب
├── backend/        Laravel 12 API وقاعدة البيانات الموحدة
├── python/
│   └── chatbot_ai/ خدمة Python FastAPI المشتركة
├── docs/           توثيق architecture وAPI وdatabase وauth وAI
├── tools/          فحوصات Dart والاستيرادات وعقود API وطلب التحقق الموحد
└── .vscode/        إعدادات Run and Debug محدثة للمسارات الجديدة
```

## ما الذي أصبح مستقلًا؟

لكل تطبيق مجلد مستقل، و`pubspec.yaml` مستقل، و`lib/` مستقل، و`assets/` مستقلة، وملفات إعداد VS Code محلية. تم نسخ Core وModels وAssets المطلوبة داخل كل تطبيق حتى يستطيع فتحه وتشغيله منفردًا دون import إلى مجلد Flutter موحد أو إلى مشروع Flutter شقيق.

| التطبيق | المسار | اسم الحزمة | Entry point |
|---|---|---|---|
| Customer | `flutter/Customer` | `aurexsafe_customer` | `lib/main.dart` |
| Vendor | `flutter/Vendor` | `aurexsafe_vendor` | `lib/vendor_main.dart` |
| Admin | `flutter/Admin` | `aurexsafe_admin` | `lib/admin_main.dart` |
| Delivery | `flutter/Delivery` | `aurexsafe_delivery` | `lib/main.dart` |

## تشغيل Backend المشترك

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
mkdir -p database
touch database/database.sqlite
php artisan storage:link
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000
```

## تشغيل Python AI المشترك

```bash
cd python/chatbot_ai
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
export PYTHON_SERVICE_KEY='dev-aurexsafe-service-key'
export AI_MOCK_MODE=true
uvicorn app:app --host 0.0.0.0 --port 8010 --reload
```

## تشغيل المشاريع المنفصلة

### Customer

```bash
cd flutter/Customer
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

### Vendor

```bash
cd flutter/Vendor
flutter pub get
flutter run -t lib/vendor_main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

### Admin

```bash
cd flutter/Admin
flutter pub get
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

استخدم `127.0.0.1` مع Chrome وiOS Simulator، واستخدم `10.0.2.2` مع Android Emulator. الهاتف الفعلي يحتاج إلى عنوان LAN لجهاز التطوير.

## الفحص

من كل مشروع Flutter مستقل نفّذ:

```bash
flutter analyze
flutter test
```

ومن جذر مساحة العمل نفّذ فحص imports وDart المحلي:

```bash
python3 tools/verify.py
```

في بيئة لا تحتوي Flutter SDK، يفحص Tree-sitter البنية النحوية، لكنه لا يغني عن `flutter analyze` و`flutter test` على جهاز Flutter فعلي.

## VS Code

افتح جذر مستودع `AurexSafe` في VS Code. ستظهر إعدادات Run and Debug التالية:

- Laravel API.
- Python AI.
- Customer Flutter.
- Vendor Flutter.
- Admin Flutter Web.
- Delivery Flutter.

يمكن فتح مشروع Flutter وحده أيضًا، مثل `flutter/Customer`، ثم تنفيذ `flutter pub get` وتشغيل entrypoint الخاص به.

## حدود هذه البنية

التطبيقات مستقلة من ناحية مشروع Flutter وملفات البناء، لكنها تستخدم Backend وقاعدة بيانات وAI service مشتركة كما هو مطلوب معماريًا. لا يتم نسخ `.env` الفعلي أو `vendor` أو SQLite أو build artifacts إلى النسخة النهائية.
