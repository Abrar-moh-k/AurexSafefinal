# AurexSafe — النسخة النهائية الكاملة

**اسم الحزمة:** `AurexSafe_Complete_Release_2026-11-22.zip`  
**التاريخ:** 22 نوفمبر 2026  
**Commit:** `1b5ac1a1c339c685b416d68a6812409b42390e86`  
**الإصدار:** 2026.11.22

هذه الحزمة تحتوي على المشروع كاملاً بعد التعديلات المنفذة: تطبيقات Flutter الأربعة، الباك اند Laravel، وخدمة الذكاء الاصطناعي FastAPI.

---

## محتويات الحزمة

```text
AurexSafe/
├── backend/                 Laravel API (PHP 8.3+, Laravel 11/12)
├── flutter/
│   ├── Customer/            تطبيق العميل
│   ├── Vendor/              تطبيق التاجر
│   ├── Admin/               لوحة الإدارة (ويب)
│   └── Delivery/            تطبيق المندوب
├── python/chatbot_ai/       خدمة FastAPI للذكاء الاصطناعي
├── docs/                    التقارير المعمارية والتشغيل
├── scripts/                 سكربتات التشغيل والاختبار
├── tools/                   بوابات التحقق الثابتة
├── design/                  إطارات التصميم
├── RELEASE_README.md        هذا الملف
├── CHANGELOG_RELEASE.md     ملخص التعديلات
└── README.md                دليل المشروع الأساسي
```

تم استبعاد: `build`، `.dart_tool`، `.gradle`، `node_modules`، `backend/vendor`، `__pycache__`، ملفات الكاش، والأرشيفات السابقة.

لم تُستبعد ملفات الإعدادات أو الاعتماديات (`composer.json`، `composer.lock`، `pubspec.yaml`، `requirements.txt`، `.env.example`).

---

## المتطلبات

- PHP 8.3+ و Composer
- MySQL 8 (أو SQLite للتطوير)
- Python 3.11+
- Flutter 3.x / Dart
- Android Studio أو Chrome للوحة الإدارة

---

## 1) تشغيل الباك اند (Laravel)

```bash
cd backend
cp .env.example .env
composer install
php artisan key:generate
php artisan migrate
php artisan db:seed
php artisan serve --host=0.0.0.0 --port=8000
```

اضبط قاعدة البيانات في `.env` قبل `migrate`.

---

## 2) تشغيل خدمة الذكاء الاصطناعي (FastAPI)

```bash
cd python/chatbot_ai
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app:app --host 0.0.0.0 --port 8010
```

أضف مفتاح الخدمة في `.env` وفي `backend/.env` (`CHATBOT_SERVICE_KEY` / `X-Chatbot-Service-Key`). لا تضع مفاتيح FastAPI داخل تطبيقات Flutter.

---

## 3) تشغيل تطبيق العميل (Customer)

```bash
cd flutter/Customer
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

على جهاز حقيقي استبدل `10.0.2.2` بعنوان IP لجهازك على الشبكة المحلية.

دليل إضافي: `RUN_CUSTOMER_PROJECT_AR.md`

---

## 4) تشغيل تطبيق التاجر (Vendor)

```bash
cd flutter/Vendor
flutter pub get
flutter run -t lib/vendor_main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

---

## 5) تشغيل لوحة الإدارة (Admin)

```bash
cd flutter/Admin
flutter pub get
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

---

## 6) تشغيل تطبيق المندوب (Delivery)

```bash
cd flutter/Delivery
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

---

## بناء نسخة Release للعميل

```bash
cd flutter/Customer
flutter pub get
flutter analyze
flutter test
flutter build apk --release --dart-define=API_BASE_URL=https://YOUR_PRODUCTION_API/api
```

للباك اند:

```bash
cd backend
composer validate
php artisan route:list
php artisan test
```

---

## ملاحظات أمنية

- انسخ `.env.example` فقط؛ لا ترفع ملفات `.env` الحقيقية.
- المصادقة عبر Laravel Sanctum مع أدوار (`customer` / `vendor` / `admin` / `delivery`).
- مفاتيح الذكاء الاصطناعي تبقى في الخادم فقط.
- رفع الملفات يُتحقق منه حسب النوع والحجم في الباك اند.

راجع `CHANGELOG_RELEASE.md` لملخص التعديلات، و`docs/` للتقارير الهندسية الكاملة.
