# AurexSafe Vendor — دليل التشغيل والتكامل النهائي

**الإصدار:** Vendor Phase 9 Final

**اللغة والواجهة:** العربية، RTL، Poppins

**الهوية:** الأزرق الداكن `#0F4C81` والبرتقالي `#F39C12`

## نظرة عامة

تطبيق AurexSafe Vendor هو واجهة مستقلة للتاجر تعمل فوق نفس Laravel REST API وقاعدة البيانات المستخدمة من تطبيق العميل ولوحة الإدارة. لا يتصل Flutter بقاعدة البيانات مباشرة، ولا يتصل Flutter بخدمة الذكاء الاصطناعي مباشرة؛ يمر الاتصال عبر Laravel للتحقق من التوكن والملكية والصلاحيات وتجهيز السياق الآمن.

> المسار المعتمد هو: Flutter Vendor → Laravel API → Database / Storage، مع اتصال داخلي من Laravel إلى Python Chatbot AI.

## مكونات المشروع

| المجلد | الوظيفة |
|---|---|
| `backend/` | Laravel 12 REST API، Sanctum، RBAC، قاعدة البيانات، عمليات العميل والتاجر والإدارة |
| `flutter/` | مشروع Flutter المشترك، ويحتوي entrypoint للعميل والإدارة والتاجر |
| `python/chatbot_ai/` | خدمة FastAPI للذكاء الاصطناعي والـfallback المحلي |
| `tools/` | فحوص Tree-sitter وعمليات التدقيق المساعدة |
| `AurexSafe-Vendor-Phase*-AR.md` | تقارير المراحل والتدقيق والتصميم والاختبارات |

## متطلبات التشغيل

يحتاج Backend إلى PHP 8.3 أو أحدث، Composer، SQLite أو MySQL، وامتداد PHP الخاص بقاعدة البيانات المستخدمة. يحتاج Flutter إلى Flutter SDK متوافق مع Dart المحدد في `flutter/pubspec.yaml`. تحتاج خدمة الذكاء الاصطناعي إلى Python 3.11 أو أحدث وبيئة افتراضية مستقلة.

بيئة الفحص الحالية لا تحتوي على Flutter SDK، ولذلك تم التحقق من ملفات Dart عبر Tree-sitter. يجب تنفيذ أوامر Flutter الفعلية على جهاز مطور يحتوي على Flutter SDK.

## تشغيل Laravel API

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000
```

في بيئة MySQL، عدّل قيم `DB_CONNECTION` و`DB_HOST` و`DB_PORT` و`DB_DATABASE` و`DB_USERNAME` و`DB_PASSWORD` في `.env` قبل تشغيل migrations. لا تضع ملف `.env` داخل الأرشيف أو Git.

يستخدم Laravel المسار الأساسي التالي:

```text
http://127.0.0.1:8000/api
```

وعلى Android Emulator يمكن استخدام:

```text
http://10.0.2.2:8000/api
```

وعلى جهاز فعلي يجب استخدام عنوان LAN للحاسوب أو HTTPS في بيئة الاختبار المناسبة.

## تشغيل تطبيق Vendor

```bash
cd flutter
flutter pub get
flutter run -t lib/vendor_main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

على iOS Simulator استبدل العنوان عادةً بـ`http://127.0.0.1:8000/api`. التطبيق يستخدم التوكن الخاص بالتاجر:

```text
aurexsafe_vendor_access_token
```

ولا يخلطه مع توكن العميل أو الإدارة.

## تشغيل العميل والإدارة

```bash
cd flutter
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
flutter run -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

يتطلب تشغيل Flutter الفعلي تنفيذ `flutter analyze` و`flutter test` بعد `flutter pub get`. في بيئة هذه الحزمة تم إجراء فحص Tree-sitter على جميع ملفات Admin وVendor التي شملها التطوير.

## تشغيل Python Chatbot AI

```bash
cd python/chatbot_ai
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
export PYTHON_SERVICE_KEY=change-this-in-private-env
export AI_MOCK_MODE=true
uvicorn app:app --host 127.0.0.1 --port 8010
```

في Laravel اضبط عنوان الخدمة ومفتاحها الداخلي في بيئة التشغيل، ولا تضع مفتاح مزود النموذج في Flutter. في الإنتاج يجب ضبط `AI_BASE_URL` و`AI_API_KEY` و`AI_MODEL` داخل بيئة Python أو مزود الأسرار، مع إبقاء `PYTHON_SERVICE_KEY` سريًا.

فحص الخدمة:

```bash
curl http://127.0.0.1:8010/health
```

## مسارات Vendor الرئيسية

| المجال | المسارات |
|---|---|
| المصادقة | `/api/vendor/register`، `/api/vendor/login`، `/api/vendor/me`، `/api/vendor/logout` |
| الاستعادة | `/api/vendor/forgot-password`، `/api/vendor/verify-reset-code`، `/api/vendor/reset-password` |
| لوحة التحكم | `/api/vendor/dashboard` |
| المنتجات | `/api/vendor/products` وعمليات التعديل والحذف والظهور |
| الخدمات | `/api/vendor/services` وعمليات التعديل والحذف والتوفر |
| الطلبات | `/api/vendor/orders` و`/api/vendor/orders/{id}/status` |
| طلبات الخدمات | `/api/vendor/service-requests` و`/api/vendor/service-requests/{id}/status` |
| الذكاء الاصطناعي | `/api/vendor/chatbot` و`/api/vendor/chatbot/history` |
| الحساب | `/api/vendor/profile` و`/api/vendor/change-password` |
| المالية | `/api/vendor/wallet` و`/api/vendor/wallet/withdrawals` |
| التقارير | `/api/vendor/reports/summary`، `/api/vendor/reports`، `/api/vendor/reports/export` |

## استخدام تقارير Vendor

لجلب تقرير ديناميكي للفترة المطلوبة استخدم مثلًا:

```http
GET /api/vendor/reports?period=30d
GET /api/vendor/reports?period=custom&from=2026-08-01&to=2026-08-15
GET /api/vendor/reports/export?format=csv&period=30d
```

يعرض التقرير المبيعات والطلبات والخدمات والعمولات ومستحقات التاجر والتوزيع اليومي وأفضل المنتجات والخدمات. جميع البيانات محصورة بالتاجر المصادق عليه، ولا يغيّر التقرير الرصيد أو ينفذ عمليات مالية.

## قواعد التشغيل والأمان

يبدأ حساب التاجر بحالة `pending` ولا يستطيع الدخول التشغيلي قبل موافقة الإدارة. كل منتج أو خدمة جديدة يبدأ بحالة `pending` ولا يظهر للعميل قبل الاعتماد. تعديل البيانات الأساسية يعيد العنصر إلى المراجعة.

تُحدد ملكية المنتجات والخدمات من علاقة التاجر المصادق عليه، وتُحدد ملكية طلب المنتج من `order_items.vendor_id`، وتُحدد ملكية طلب الخدمة من `service_requests.vendor_id`. لا تعتمد API على `vendor_id` يرسله العميل لتحديد الصلاحية.

استعادة كلمة المرور تستخدم رمزًا مؤقتًا مخزنًا كـhash، بمدة صلاحية ومحاولات محدودة وصرف لمرة واحدة. بعد تغيير كلمة المرور تُلغى الجلسات السابقة. طلب السحب المالي ينشئ Workflow للمراجعة فقط، ولا ينقل الرصيد قبل تأكيد مزود دفع فعلي.

المساعد الذكي يقرأ سياقًا محدودًا ومجهزًا من Laravel، ولا يملك صلاحية تنفيذ تعديل أو تغيير حالة أو عملية مالية. العمليات الحساسة تمر دائمًا عبر Laravel وRBAC.

## الفحوص المعتمدة

```bash
cd backend
php artisan migrate:fresh --seed --force
php artisan test
find app routes database tests -name '*.php' -print0 | xargs -0 -n1 php -l

cd ..
python3 tools/parse_flutter_admin_batch.py
python3 -m py_compile python/chatbot_ai/app.py
python3 -m unittest -v python/chatbot_ai/test_app.py
```

آخر نتيجة موثقة قبل الأرشفة هي **52 اختبار Laravel ناجحًا و435 assertion**، ونجاح PHP lint، ونجاح Python syntax، ونجاح فحص Tree-sitter على **52 ملف Dart**.

## حسابات الاختبار

يتم إنشاء حساب الإدارة التجريبي بواسطة Seeder:

```text
البريد: admin@aurexsafe.test
كلمة المرور: password
```

هذا الحساب مخصص للتطوير المحلي فقط ويجب تغييره أو تعطيله قبل أي نشر حقيقي. يمكن إنشاء تاجر من شاشة التسجيل، ثم يحتاج إلى موافقة الإدارة قبل الدخول التشغيلي.

## محتويات الحزمة النهائية

تتضمن الحزمة Backend وFlutter وPython AI وملفات الاختبار والتوثيق والأصول المطلوبة. لا تتضمن الحزمة ملف `.env` أو `vendor/` أو `.dart_tool/` أو `build/` أو `node_modules/` أو `__pycache__/` أو ملفات SQLite أو قواعد بيانات محلية أو سجلات تشغيل.
