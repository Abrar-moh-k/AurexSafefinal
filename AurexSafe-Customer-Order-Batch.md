# AurexSafe — Customer Order Batch

تم تنفيذ دفعة **Checkout + Order Tracking** كتدفق ديناميكي كامل بين تطبيق Flutter وواجهة Laravel REST API الموحدة.

## ما تم تنفيذه

تبدأ العملية من سلة المنتجات، ثم تنتقل إلى شاشة إتمام الطلب التي تحمل السلة وملف العميل بالتوازي من Laravel API. تعرض الشاشة بيانات العميل، عنوان التوصيل القابل للتعديل، المنتجات والكميات، ملخص الأسعار القادم من API، الدفع عند الاستلام، والملاحظات. عند نجاح `POST /api/customer/orders` تنتقل تلقائيًا إلى شاشة تتبع الطلب باستخدام `orderId` الحقيقي.

تعرض شاشة التتبع رقم الطلب، الحالة العربية الحالية، الخط الزمني للحالات الخمس، معلومات الطلب، عنوان التوصيل، المنتجات وصورَها، اسم التاجر، وزري الدردشة وتقديم الشكوى. زر التحديث يستعمل عقد الحالة الخفيف `GET /api/customer/orders/{id}/status` ثم يدمج الحالة الجديدة مع تفاصيل الطلب المحمّلة دون فقدان المنتجات أو العنوان.

## ملفات Flutter الجديدة أو المعدلة

| المسار | الوظيفة |
|---|---|
| `flutter/lib/features/orders/models/order_model.dart` | نماذج الطلب والعناصر ومراحل الحالة |
| `flutter/lib/features/orders/services/order_service.dart` | جلب Checkout، إنشاء الطلب، تفاصيل التتبع، وتحديث الحالة |
| `flutter/lib/features/orders/controllers/checkout_controller.dart` | حالات Checkout، نموذج العنوان، الدفع، والإرسال |
| `flutter/lib/features/orders/controllers/order_tracking_controller.dart` | تحميل الطلب ودمج تحديث الحالة |
| `flutter/lib/features/orders/screens/checkout_screen.dart` | واجهة إتمام الطلب الديناميكية |
| `flutter/lib/features/orders/screens/order_tracking_screen.dart` | واجهة تتبع الطلب الديناميكية |
| `flutter/lib/core/routes/app_routes.dart` | إضافة `orderTracking` و`complaint` |
| `flutter/lib/aurexsafe_integration_example.dart` | ربط Checkout وTracking بالـrouter |

## عقود Laravel المستخدمة

| العملية | المسار | النتيجة |
|---|---|---|
| تحميل السلة | `GET /api/customer/cart` | المنتجات والمبالغ الحالية |
| تحميل الملف الشخصي | `GET /api/customer/profile` | بيانات العميل وعنوانه المحفوظ |
| إنشاء الطلب | `POST /api/customer/orders` | إنشاء ذري، خصم المخزون، تفريغ السلة، وإرجاع OrderResource |
| تفاصيل الطلب | `GET /api/customer/orders/{id}` | التفاصيل الكاملة وخمس مراحل الحالة |
| تحديث الحالة | `GET /api/customer/orders/{id}/status` | حالة خفيفة للتحديث الدوري |

## التشغيل

من مجلد `backend` نفّذ:

```bash
composer install
cp .env.example .env
php artisan key:generate
mkdir -p database
touch database/database.sqlite
php artisan migrate --seed
php artisan serve
```

ثم من مجلد `flutter` نفّذ:

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

للهاتف الحقيقي يجب تغيير `API_BASE_URL` إلى عنوان الجهاز المضيف المتاح على الشبكة. بيانات العميل المزروعة هي `customer@aurexsafe.test` وكلمة المرور `password`.

## التحقق المنفذ

نجحت اختبارات Laravel التالية: **7 اختبارات و48 assertion**. يغطي الاختبار الجديد إنشاء الطلب، حساب المجموع، حفظ عنوان التوصيل، تخفيض المخزون، تفريغ عناصر السلة، استرجاع تفاصيل التتبع، وجود المراحل الخمس، واستجابة تحديث الحالة. كما نجح فحص PHP lint لجميع ملفات `app` و`routes` و`database` و`tests`، ونجح تدقيق مصادر Flutter الخفيف للملفات الجديدة والـimports والرموز المطلوبة.

> ملاحظة: بيئة التنفيذ الحالية لا تحتوي على Flutter SDK، لذلك تعذر تشغيل `flutter pub get` و`flutter analyze` داخلها. تم إبقاء الحزمة نظيفة وقابلة للتشغيل على بيئة Flutter قياسية، مع تضمين تدقيق مصدر مستقل للتحقق من التوازن والـimports وعقود المسارات.

## التنقل

تم تحديث `NAVIGATION_CONTRACT_AR.md` ليوثق التدفق:

```text
Cart → Checkout → Order Tracking → Chat / Complaint
```

تظل Chat وComplaint وجهتين مؤقتتين حتى تنفيذ دفعاتهما، مع تمرير معرف الطلب للحفاظ على عقد التنقل المستقبلي.
