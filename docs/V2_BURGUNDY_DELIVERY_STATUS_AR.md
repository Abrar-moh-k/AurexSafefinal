# حالة AurexSafe V2 — Burgundy Delivery

## نطاق الإصدار

تضم النسخة أربعة تطبيقات مستقلة مرتبطة بـ Laravel API موحد: Customer وVendor وAdmin وDelivery. تمت المحافظة على الهوية العنابية والذهبية والخلفية البيضاء ونمط البطاقات والمساحات المستخدم في V1.

## دورة الطلب والتوصيل

يبدأ العميل بإنشاء طلب منتجات. يظهر الطلب للتاجر بحالة `pending`، ثم ينتقل إلى `accepted` و`processing`. عند تجهيز الطلب يرسل التاجر الحالة `ready_for_pickup`، وينشئ Backend مهمة Delivery غير مسندة. تسند الإدارة المهمة إلى مندوب نشط، فتنتقل إلى `assigned`. يستخدم المندوب التسلسل التالي:

```text
assigned → accepted → picking_up → picked_up → out_for_delivery → arrived
```

بعد وصول المندوب، يدخل OTP الذي ترسله الإدارة إلى إشعارات العميل. يتحقق Backend من الرمز وصلاحيته، ثم يغيّر مهمة Delivery إلى `delivered`، ويغيّر Order إلى `delivered`، ويسجل proof ويضيف earning للمندوب ويرسل إشعارًا للعميل.

## ما تم دمجه

تمت إعادة ملفات Delivery Backend، وmigration جداول المندوبين والتوصيلات والسجلات والإثباتات والأرباح، ومصادقة Delivery، وتطبيق Delivery، وشاشة Admin Delivery Management. أضيفت شاشة إنشاء حساب مندوب إلى تطبيق Delivery وربطت بالـendpoint الموجود `POST /api/delivery/register`.

تم توسيع DeliveryResource ليشمل `order_status` و`driver` و`accepted_at` وبيانات العميل، وصححت نماذج Admin لقراءة العميل من الاستجابة المسطحة. كما أضيفت مزامنة Order عند نجاح OTP.

## المسارات الرئيسية

| الدور | المسار | الوظيفة |
|---|---|---|
| Delivery | `POST /api/delivery/register` | إنشاء طلب حساب مندوب |
| Delivery | `POST /api/delivery/login` | دخول مندوب معتمد |
| Delivery | `GET /api/delivery/dashboard` | إحصاءات المندوب |
| Delivery | `GET /api/delivery/deliveries` | مهام المندوب المسندة |
| Delivery | `POST /api/delivery/deliveries/{id}/status` | تحديث حالة المهمة |
| Delivery | `POST /api/delivery/deliveries/{id}/confirm` | تأكيد التسليم عبر OTP |
| Admin | `GET /api/admin/deliveries` | عرض مهام التوصيل |
| Admin | `GET /api/admin/delivery-drivers` | عرض المندوبين |
| Admin | `POST /api/admin/orders/{order}/delivery/assign` | إسناد طلب إلى مندوب |

## الفحوص المنفذة في بيئة البناء

| الفحص | النتيجة |
|---|---|
| PHP lint | نجح، 202 ملفًا |
| Python compileall | نجح |
| Python unittest | نجح، 9/9 |
| Dart delimiter scan | نجح: Customer 130، Vendor 45، Admin 84، Delivery 20 |
| وجود التطبيقات الأربعة | نجح |
| وجود مسارات Delivery وAdmin Delivery | نجح بالفحص النصي |
| Flutter analyzer/test/build | يحتاج Windows لأن Flutter SDK غير متوفر هنا |
| Laravel route:list وmigrations على MySQL | يحتاج Windows/XAMPP وComposer وMySQL فعليًا |

## حدود الضمان

نجاح PHP lint وفحص الأقواس لا يعادل نجاح Flutter analyzer أو اختبارات Laravel التكاملية. قبل اعتماد النسخة نهائيًا، يجب تنفيذ `composer install` و`php artisan migrate:fresh --seed`، ثم اختبارات route/auth/ownership/OTP، وتشغيل `flutter pub get` و`flutter analyze` و`flutter test` و`flutter build` للتطبيقات الأربعة.
