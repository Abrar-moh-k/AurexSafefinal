# AurexSafe — Service Batch

تم تنفيذ دفعة الخدمات الثلاث للمستخدم في تطبيق AurexSafe مع Laravel API ديناميكي، وبنفس طبقات المشروع الحالية: **Service Details → Request Service → Service Request Tracking**.

## الشاشات المنفذة

تعرض شاشة **Service Details** الخدمة من API مع معرض الصور، السعر ووحدته، التقييم، التاجر، حالة التوافر، الوصف، المكونات، مدة التنفيذ، الضمان، مناطق التغطية، المواعيد المتاحة، والخدمات المشابهة. لا تستخدم الشاشة بيانات ثابتة؛ كل هذه القيم تأتي من `ServiceResource`.

تسمح شاشة **Request Service** للعميل بكتابة وصف الطلب، اختيار تاريخ التنفيذ والفترة المتاحة، ثم إرسال الطلب إلى Laravel. عند نجاح الإنشاء تنتقل الشاشة تلقائيًا إلى التتبع باستخدام `requestId` الحقيقي.

تعرض شاشة **Service Request Tracking** رقم الطلب، الحالة العربية الحالية، timeline من خمس مراحل، تفاصيل الخدمة، وصف العميل، الموعد، زمن الوصول المتوقع، الفني المكلف، بيانات التاجر، زر الدردشة، زر الشكوى، وزر **تأكيد استلام الخدمة** الذي يظهر فقط عند اكتمال الخدمة.

> الخدمات منفصلة تمامًا عن Shopping Cart. المنتج يدخل السلة، أما الخدمة فتنشئ `ServiceRequest` مستقلًا يحتوي على الوصف والموعد وحالة التنفيذ والتأكيد النهائي.

## Laravel API

| العملية | المسار | الوظيفة |
|---|---|---|
| تفاصيل الخدمة | `GET /api/customer/services/{id}` | الخدمة، التاجر، التصنيف، والخدمات المشابهة |
| إنشاء طلب | `POST /api/customer/service-requests` | إنشاء الطلب وإرسال إشعارات للعميل والتاجر |
| تفاصيل التتبع | `GET /api/customer/service-requests/{id}` | التفاصيل الكاملة والـtimeline |
| تحديث خفيف | `GET /api/customer/service-requests/{id}/status` | تحديث الحالة دون إعادة تحميل كل التفاصيل |
| تأكيد الاستلام | `PUT /api/customer/service-requests/{id}/confirm` | تسجيل `received_confirmation` ووقت التأكيد |
| تحديث التاجر | `PUT /api/vendor/service-requests/{id}/status` | قبول، تنفيذ، انتظار التأكيد، اكتمال، أو إلغاء الطلب |

أضيفت Migration رقم `2026_08_14_000007_create_service_requests_and_details.php` لتوسيع الخدمات بالصور والمكونات والتغطية والمواعيد والمدة والضمان والتوافر، وإنشاء جدول `service_requests` وربطه بإشعارات العميل والتاجر.

## ملفات Flutter الرئيسية

| المسار | الوظيفة |
|---|---|
| `flutter/lib/features/services/models/service_model.dart` | نموذج تفاصيل الخدمة |
| `flutter/lib/features/services/models/service_request_model.dart` | نموذج طلب الخدمة والتتبع |
| `flutter/lib/features/services/services/service_service.dart` | طبقة API لكل عمليات الخدمات |
| `flutter/lib/features/services/controllers/service_details_controller.dart` | تحميل تفاصيل الخدمة |
| `flutter/lib/features/services/controllers/request_service_controller.dart` | نموذج إنشاء الطلب |
| `flutter/lib/features/services/controllers/service_request_tracking_controller.dart` | التتبع والتحديث والتأكيد |
| `flutter/lib/features/services/screens/service_details_screen.dart` | شاشة تفاصيل الخدمة |
| `flutter/lib/features/services/screens/request_service_screen.dart` | شاشة طلب الخدمة |
| `flutter/lib/features/services/screens/service_request_tracking_screen.dart` | شاشة تتبع طلب الخدمة |
| `flutter/lib/aurexsafe_integration_example.dart` | ربط المسارات وتمرير المعرفات |

## التشغيل

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
mkdir -p database
touch database/database.sqlite
php artisan migrate --seed
php artisan serve
```

ثم:

```bash
cd flutter
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

بيانات الاختبار: العميل `customer@aurexsafe.test`، التاجر `vendor@aurexsafe.test`، وكلمة المرور للحسابين `password`.

## التحقق

نجحت اختبارات Laravel بعدد **8 اختبارات و74 assertion**. يغطي اختبار الخدمات تفاصيل الخدمة الديناميكية، إنشاء الطلب، إشعارات العميل والتاجر، التتبع الكامل، تحديث الحالة من حساب التاجر، التحديث الخفيف، وتأكيد الاستلام. كما نجح PHP lint لجميع ملفات Laravel الجديدة والحالية، ونجح Tree-sitter Dart parse وتدقيق imports والرموز والمسارات لجميع ملفات Flutter الخاصة بدفعة الخدمات.

بيئة التنفيذ الحالية لا تحتوي على Flutter SDK نفسه، لذلك لم يتم تشغيل `flutter pub get` أو `flutter analyze` هنا. تم تعويض ذلك بتحليل Dart مستقل فعلي للـsyntax وتدقيق العقود، مع إبقاء المشروع جاهزًا للتشغيل على بيئة Flutter القياسية.

## الهوية والتنقل

جميع الشاشات تستخدم هوية AurexSafe: الأزرق الداكن `#0F4C81`، البرتقالي `#F39C12`، وخط Poppins الموجود في Theme المشروع. تم تحديث `NAVIGATION_CONTRACT_AR.md` لتوثيق المسار الكامل وربط الخدمات بالـChat والـComplaint كوجهات مؤقتة إلى أن يتم تنفيذ دفعاتهما.
