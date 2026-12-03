# AurexSafe — حزمة التسليم النهائية (Customer)

**اسم الحزمة:** `AurexSafe-Customer-Final-2026-11-22.zip`
**الفرع المصدر:** `arena/56d33317-aurexsafe`
**الأساس (base):** `1b5ac1a1c339c685b416d68a6812409b42390e86` (main)
**تاريخ البناء:** 2026-11-22

---

## 1. ما تحتويه الحزمة

```
.
├── README_PACKAGE_AR.md                  ← هذا الملف
├── AurexSafe-Customer-Final-Delivery-Report-AR.md   ← تقرير التعديلات الكامل
├── AurexSafe-Communication-Support-Batch.md
├── FINAL_LOCAL_SETUP_AR.md               ← دليل التشغيل المحلي الكامل
├── README.md / README_AR.md
├── flutter/
│   ├── Customer/                         ← تطبيق العميل (المستهدف في هذه الجلسة)
│   ├── Admin/
│   ├── Vendor/
│   └── Delivery/
├── backend/                              ← Laravel API (routes, controllers, migrations, tests)
├── python/
│   └── chatbot_ai/                       ← خدمة FastAPI للشات بوت (app.py، منفذ 8010)
├── docs/                                 ← توثيق المعمارية والعقود
├── design/figma-frames/
├── scripts/ , tools/
└── audit_reports/ , AUDIT_REPORT/
```

كل ملفات المشروع الأصلي موجودة بنفس المسارات؛ لم يُحذف أي ملف أو وظيفة.

---

## 2. المتطلبات

| الجزء | الإصدار المطلوب |
|---|---|
| PHP | 8.3+ مع Composer 2 |
| قاعدة البيانات | MySQL 8 (أو SQLite للاختبارات) |
| Node/npm | فقط إن احتجت بناء أصول إضافية |
| Python | 3.11+ |
| Flutter | SDK متوافق مع Dart `>=3.4.0` (Flutter 3.22 أو أحدث) |
| Android Studio / Chrome | لتشغيل تطبيق Flutter |

---

## 3. تشغيل الـ Backend (Laravel)

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
# عدّل DB_* في .env ثم:
php artisan migrate
php artisan serve --host=0.0.0.0 --port=8000
```

فحص سريع:

```bash
php artisan route:list --path=customer
php artisan test --filter=Customer
```

---

## 4. تشغيل الشات بوت (FastAPI)

```bash
cd python/chatbot_ai
python -m venv .venv && source .venv/bin/activate   # ويندوز: .venv\Scripts\activate
pip install -r requirements.txt
uvicorn app:app --host 0.0.0.0 --port 8010
```

- الخدمة ملف واحد: `app.py` (المتغير `app`) — لذلك الأمر `app:app` وليس `app.main:app`.
- نقاط النهاية: `POST /v1/chatbot/respond` و `POST /v1/chat/respond`.
- يجب أن يتطابق `PYTHON_CHATBOT_URL` في `backend/.env` مع `http://127.0.0.1:8010`، وأن يتطابق `PYTHON_CHATBOT_KEY` مع `PYTHON_SERVICE_KEY` في Python.
- بدون مزوّد LLM: اترك `AI_MOCK_MODE=true`.
- تفاصيل إضافية: `python/chatbot_ai/README_AR.md`.

---

## 5. تشغيل تطبيق العميل (Flutter)

```bash
cd flutter/Customer
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

- محاكي Android → `10.0.2.2`، جهاز حقيقي → IP جهاز الكمبيوتر على نفس الشبكة.
- الإصدار (Release) يرفض `http` ويطلب HTTPS افتراضيًا (`AppConstants.validateApiBaseUrl`).

فحص:

```bash
flutter analyze
flutter test
```

تطبيقات Admin/Vendor/Delivery تُشغّل بنفس الطريقة من مجلداتها بعد ضبط `API_BASE_URL`.

---

## 6. ما استُثني من الحزمة (مخلفات لا لازمة للتشغيل)

| المستثنى | السبب |
|---|---|
| `.git/` | تاريخ الإصدارات (الحجم فقط) |
| `.dart_tool/`, `build/`, `.gradle/`, `Pods/`, `node_modules/` | مخرجات بناء قابلة لإعادة التوليد |
| `__pycache__/`, `*.pyc` | مخرجات Python |
| `*.log`, `.DS_Store`, `*.iml`, `.idea/` | مؤقتات/إعدادات محرر شخصية |
| `AurexSafe_Final_Release.zip` (قديم) | أرشيف سابق داخل المستودع |
| `deliverables/` | الحزمة نفسها (تفادي التضمين الذاتي) |

**لم يُستثنَ** أي من: `pubspec.yaml`, `pubspec.lock`, `composer.json`, `composer.lock`, `requirements.txt`, `.env.example`, `config/`, `database/`, `routes/`, `tests/`, `assets/`, `fonts/`, `android/`, `ios/`, ملفات `README` والتقارير.

---

## 7. أين أجد ماذا

- **تقرير التعديلات:** `AurexSafe-Customer-Final-Delivery-Report-AR.md` (أعلى المجلد).
- **دليل تشغيل مفصّل:** `FINAL_LOCAL_SETUP_AR.md` و `AurexSafe-Complete-Local-Guide-AR.md`.
- **عقود التنقّل:** `NAVIGATION_CONTRACT_AR.md`.
- **تقرير الأمان:** `AurexSafe-Security-Audit-Final-AR.md`.
- **اختبارات العميل:** `flutter/Customer/test/` (6 ملفات).
- **اختبارات الـBackend الجديدة:** `backend/tests/Feature/CustomerComplaintFlowApiTest.php` و `CustomerContactVerificationApiTest.php`.

---

## 8. ملاحظة صدق

هذه الحزمة بُنيت من الملفات الفعلية للمستودع بعد كل التعديلات. لم يُشغَّل `flutter analyze`/`flutter test`/`php artisan test` داخل بيئة البناء لعدم توفر Flutter/PHP فيها؛ لذلك النتائج المذكورة في التقرير موسومة كتحقق ساكن، وأوامر التحقق أعلاه جاهزة للتشغيل عندك.
