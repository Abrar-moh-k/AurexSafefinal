# AurexSafe — النسخة المحدثة للاختبار

## نطاق هذه النسخة

هذه النسخة تجمع Backend Laravel موحدًا، وتطبيقات Flutter مستقلة باسم `Customer` و`Vendor` و`Admin`، وخدمة Python/FastAPI للذكاء الاصطناعي. تم استبعاد تطبيق التوصيل والخرائط وحساب المسافة عمدًا من هذه المرحلة.

تم تنفيذ الربط التالي:

| الجزء | ما تم تثبيته |
|---|---|
| Customer → Laravel → Python | Chatbot بنطاق العميل، تاريخ المحادثة، سياق المنتجات والخدمات والطلبات وFAQ، والرد الاحتياطي عند توقف AI. |
| Vendor → Laravel → Python | Chatbot بنطاق التاجر، سياق منتجات وخدمات وطلبات وطلبات خدمات التاجر فقط، مع منع خلط بيانات متجر آخر. |
| Admin → Laravel → Python | مسارا Chatbot للإدارة، شاشة Flutter للمساعد الإداري، وسياق مؤشرات المنصة والكتالوج والطلبات. |
| الأمان | مفتاح خدمة داخلي بين Laravel وPython، Sanctum وRole/Permission، وRate Limit للمحادثات. |
| الدفع | الدفع عند الاستلام، والتحويل البنكي بحالة معلقة، واعتماد أو رفض التحويل من Admin مع سجل تدقيق. |
| التصفح | مسارات قراءة عامة للصفحة الرئيسية والتصنيفات والبحث وتفاصيل المنتج والخدمة، مع بقاء السلة والطلبات وطلبات الخدمات محمية. |
| الهوية | Burgundy `#6B1E3A` وDark Burgundy `#421225` وWine `#8B2E4E` وGold `#D6A756` مع الخلفيات الجديدة. |

## بنية المجلدات

```text
AurexSafe-Updated/
├── backend/
├── flutter/
│   ├── Customer/
│   ├── Vendor/
│   └── Admin/
├── python/chatbot_ai/
├── docs/
├── scripts/
├── tools/
└── README_AR.md
```

## المتطلبات المحلية

يحتاج Backend إلى PHP 8.2 أو أحدث متوافق مع `composer.json`، وComposer، وMySQL أو MariaDB في XAMPP. تحتاج تطبيقات Flutter إلى Flutter SDK متوافق مع Dart 3.2 أو أحدث، لأن كل `pubspec.yaml` يستخدم المجال `>=3.2.0 <4.0.0`. تحتاج خدمة AI إلى Python 3.10 أو أحدث.

## تشغيل Backend على Windows PowerShell

افتح PowerShell داخل:

```powershell
cd C:\xampp\htdocs\AurexSafe\backend
```

انسخ ملف الإعداد:

```powershell
Copy-Item .env.example .env
```

افتح `.env` وتأكد من إعداد قاعدة البيانات:

```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=aurexsafe
DB_USERNAME=root
DB_PASSWORD=
PYTHON_CHATBOT_URL=http://127.0.0.1:8010
PYTHON_CHATBOT_KEY=change-this-in-private-env
PYTHON_CHATBOT_TIMEOUT=12
```

ثم شغّل:

```powershell
composer install
php artisan key:generate
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000
```

إذا كان PHP الذي يظهر في `php -v` هو 8.2، استخدم نسخة Pint متوافقة أو شغّل Composer بعد التأكد من أن `composer.lock` لا يثبت إصدارًا يحتاج PHP 8.3. لا تستخدم `composer update` عشوائيًا على مشروع التسليم إلا بعد أخذ نسخة احتياطية من lock file.

## تشغيل Chatbot AI

افتح نافذة PowerShell ثانية داخل:

```powershell
cd C:\xampp\htdocs\AurexSafe\python\chatbot_ai
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

اضبط متغيرات البيئة لهذه النافذة:

```powershell
$env:PYTHON_SERVICE_KEY="change-this-in-private-env"
$env:AI_MOCK_MODE="true"
$env:AI_BASE_URL=""
$env:AI_API_KEY=""
$env:AI_MODEL="gpt-5-mini"
$env:AI_TIMEOUT_SECONDS="12"
```

شغّل الخدمة:

```powershell
uvicorn app:app --host 127.0.0.1 --port 8010
```

في الوضع `AI_MOCK_MODE=true` تعمل إجابات AurexSafe الاحتياطية من السياق الحقيقي الذي يرسله Laravel، ولا تحتاج إلى مفتاح نموذج خارجي. عند استخدام مزود نموذج فعلي، ضع مفتاحه في بيئة Python فقط، ولا تضعه في Flutter أو في Git.

## تشغيل Flutter

أنشئ كل مشروع في نافذة مستقلة. بعد وضع المجلدات تحت `C:\xampp\htdocs\AurexSafe\flutter` شغّل لكل تطبيق:

```powershell
cd C:\xampp\htdocs\AurexSafe\flutter\Customer
flutter create .
flutter pub get
flutter run -d emulator-5554 -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

للتاجر:

```powershell
cd C:\xampp\htdocs\AurexSafe\flutter\Vendor
flutter create .
flutter pub get
flutter run -d emulator-5554 -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

للإدارة:

```powershell
cd C:\xampp\htdocs\AurexSafe\flutter\Admin
flutter create .
flutter pub get
flutter run -d emulator-5554 -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

عند التشغيل على Chrome أو Windows استبدل العنوان بـ:

```text
http://127.0.0.1:8000/api
```

ولا تستخدم `10.0.2.2` من Chrome؛ هذا العنوان مخصص للمحاكي Android للوصول إلى جهاز التطوير.[1] [2]

## بيانات الاختبار المحلية

بعد `migrate:fresh --seed` تستخدم بيانات Seeder الحالية:

| الدور | البريد | كلمة المرور |
|---|---|---|
| Customer | `customer@aurexsafe.test` | `password` |
| Vendor | `vendor@aurexsafe.test` | `password` |
| Admin | `admin@aurexsafe.test` | `password` |

غيّر هذه البيانات قبل أي بيئة حقيقية.

## اختبار الربط بالترتيب

أولًا اختبر خدمة AI:

```powershell
Invoke-RestMethod http://127.0.0.1:8010/health
```

ثم اختبر مصادقة Backend من Thunder Client أو Postman. استخدم مسار Login المناسب، وخذ Bearer Token، ثم اختبر `/api/customer/home` بدون Token للتأكد من التصفح العام، وبعدها اختبر `/api/customer/cart` أو `/api/customer/chatbot` بالـToken.

لاختبار AI عبر Laravel، سجّل دخول Customer ثم أرسل:

```http
POST http://127.0.0.1:8000/api/customer/chatbot
Authorization: Bearer TOKEN
Content-Type: application/json

{"message":"أريد كاميرا مراقبة"}
```

وللتاجر:

```http
POST http://127.0.0.1:8000/api/vendor/chatbot
Authorization: Bearer TOKEN
Content-Type: application/json

{"message":"ما حالة طلباتي؟"}
```

وللإدارة:

```http
POST http://127.0.0.1:8000/api/admin/chatbot
Authorization: Bearer TOKEN
Content-Type: application/json

{"message":"ما عدد التجار؟"}
```

يجب أن تحتوي الاستجابة على `data.reply` و`data.bot_message` و`data.intent` و`data.confidence`. لا تصل Flutter إلى Python مباشرة؛ الاتصال يكون Flutter → Laravel → Python، وهذا يحمي مفتاح خدمة AI ويجعل الصلاحيات في Backend.

## الاختبارات المتاحة

داخل `python/chatbot_ai`:

```powershell
python -m py_compile app.py test_app.py
python -m unittest -v
```

يجب أن تنجح اختبارات مخطط الرد، مفتاح الخدمة، حماية Prompt Injection، نطاق Vendor، ونطاق Admin ومؤشرات المنصة.

للتأكد من المسارات:

```powershell
cd C:\xampp\htdocs\AurexSafe\backend
php artisan route:list
```

ولفحص Laravel:

```powershell
php artisan test
```

## ما لم يُنفذ في هذه المرحلة

لم تتم إضافة تطبيق التوصيل، أو خرائط Google، أو احتساب رسوم المسافة. كما لم تتم إضافة Firebase/SMS للتحقق من ملكية رقم الهاتف؛ لأن ذلك يحتاج اختيار مزود وبيانات اعتماد حقيقية. الموجود حاليًا هو اعتماد التاجر من الإدارة، وإعادة تعيين كلمة المرور، وحماية Sanctum والصلاحيات. يجب عدم وصف تحقق Firebase بأنه منفذ قبل تزويد المشروع بإعداد المزود واختبار SMS أو البريد فعليًا.

## مراجع التشغيل

[1]: https://docs.flutter.dev/cookbook/networking/send-data "Flutter Networking Documentation"
[2]: https://laravel.com/docs/12.x "Laravel 12 Documentation"


## تحديثات التجارة والعارض ثلاثي الأبعاد

أضيفت بنية اختيارية للعروض وخيارات المنتجات في الترحيلين `2026_08_26_000027_add_product_commerce_enhancements.php` و`2026_08_26_000028_add_variant_to_cart_items.php`. المنتجات الحالية تبقى صالحة؛ الحقول الجديدة اختيارية.

بعد تحديث المصدر شغّل:

```powershell
cd C:\xampp\htdocs\AurexSafe\backend
php artisan migrate
```

يستخدم `price` كسعر البيع الحالي، ويظهر `compare_at_price` كسعر سابق فقط عندما يكون أكبر من السعر الحالي. كما تتحقق السلة من القسائم الموجودة في جدول `coupons` بدل الاعتماد على قيمة ثابتة، وتتحقق من الفترة والحد الأدنى وحد الاستخدام ونطاق المنتجات أو التصنيفات.

يدعم تطبيق Customer الآن `variant_id` اختياريًا، ويدعم عارض GLB/GLTF عبر `model_viewer_plus`. يجب أن يكون الرابط عامًا ويعيد ملفًا صحيحًا مع CORS مناسب عند تشغيل Web. إذا لم يوجد رابط صالح، تستمر صور المنتج العادية كبديل. لا ينشئ النظام ملف 3D تلقائيًا بالذكاء الاصطناعي؛ يلزم ملف GLB/GLTF حقيقي أو خدمة توليد خارجية مكوّنة ومختبرة.

بعد فك الضغط شغّل في Customer:

```powershell
cd C:\xampp\htdocs\AurexSafe\flutter\Customer
flutter pub get
flutter analyze
```

إذا ظهرت مشكلة Android بسبب عارض 3D، راجع إعدادات `model_viewer_plus` الخاصة بـ Android 9+ و`minSdkVersion 24`، ثم نفّذ `flutter clean` و`flutter pub get`. لا تُعلن النسخة خالية من كل تحذير قبل تشغيل فحوصات Flutter على جهاز Windows الفعلي.


## تطبيق AurexSafe Delivery

أضيف تطبيق مستقل باسم `flutter/Delivery` مرتبط بنفس Laravel API. تشمل النسخة تسجيل الدخول، لوحة المندوب، التوصيلات المسندة، تحديث الحالات، وتأكيد التسليم عبر OTP. كما أضيفت جداول `delivery_drivers` و`deliveries` و`delivery_status_logs` و`delivery_proofs` و`delivery_earnings`.

شغّل الترحيلات ثم اختبر الحساب التالي:

```text
البريد: delivery@aurexsafe.test
كلمة المرور: password
```

تشغيل التطبيق:

```powershell
cd C:\xampp\htdocs\AurexSafe\backend
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000

cd C:\xampp\htdocs\AurexSafe\flutter\Delivery
flutter create .
flutter pub get
flutter run -d emulator-5554 -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

للهاتف الفعلي استخدم عنوان LAN الصحيح للجهاز بدل `10.0.2.2`. يبدأ إنشاء مهمة التوصيل عندما يغيّر التاجر حالة الطلب إلى `ready_for_pickup`، ثم يستطيع Admin إسنادها عبر `POST /api/admin/orders/{order}/delivery/assign`. لا يُستخدم Auto Assignment أو تتبع خلفي دائم في هذه النسخة. الخريطة الكاملة والتتبع الفوري يحتاجان صلاحيات موقع وخادم tiles أو مفتاح Google وإعدادات المنصة المناسبة.
