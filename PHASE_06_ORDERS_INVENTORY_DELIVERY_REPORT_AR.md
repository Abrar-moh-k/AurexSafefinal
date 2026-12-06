# تقرير المرحلة السادسة: الطلبات والمخزون والتوصيل

- **تاريخ التنفيذ:** 2026-12-06
- **المستودع:** https://github.com/Abrar-moh-k/AurexSafefinal
- **الفرع الأب:** `phase/05-flutter-laravel-integration`
- **SHA الأب:** `0f09f766ce6f91bb73afb9d4d4e2ed3300a4cf30`
- **فرع الإصلاح:** `phase/06-orders-inventory-delivery`
- **Commit الإصلاح:** سيُثبت بعد commit هذه المرحلة
- **Pull Request:** لم يُنشأ
- **قرار المرحلة:** `PARTIAL`

## المشكلات والسبب الجذري

أظهر الفحص أن مسار Vendor كان يسمح بالانتقال من `processing` أو `ready_for_pickup` إلى `shipped` مباشرة، رغم أن إنشاء سجل Delivery يحدث عند الوصول إلى `ready_for_pickup`. كما كان مسار Admin يقبل `shipped` دون التحقق من وجود سجل توصيل، مما يترك الطلب في حالة شحن بلا مسار تسليم قابل للتتبع.

كما كان `OrderResource` يعرض مجموعة حالات ناقصة ولا يعطي تسميات واضحة لـ `ready_for_pickup` و`cancelled` و`failed` و`returned`. وفي الشكاوى، كان العميل يستطيع إرسال `vendor_id` مستقل عن البائع المرتبط بالطلب أو بطلب الخدمة؛ إذ كان الكود يستخدم قيمة العميل إذا كانت موجودة ولا يتحقق من العلاقة.

## الإصلاحات المنفذة

- منع انتقال Vendor المباشر إلى `shipped`; الشحن ينتج من مسار Delivery بعد إنشاء المهمة.
- إضافة حارس Admin يرفض الشحن عند غياب سجل Delivery.
- تحديث Fixture اختبار الإدارة بإنشاء Delivery اصطناعي قبل اختبار الانتقال إلى shipped، بدل إضعاف الحارس.
- توسيع `OrderResource` ليشمل `ready_for_pickup` في التسلسل والتسميات العربية للحالات النهائية والإلغاءات والفشل والإرجاع.
- التحقق من أن `vendor_id` المرسل في شكوى طلب أو طلب خدمة يطابق البائع المرتبط فعليًا، مع إرجاع 422 عند التعارض.

تم الإبقاء على منطق `OrderInventoryService` القائم على القفل والتخصيص والتراجع، ولم يتم تغيير assertions الخاصة بالمخزون لتجميل النتيجة.

## الملفات المعدلة

- `backend/app/Http/Controllers/Api/Vendor/OrderController.php`
- `backend/app/Http/Controllers/Api/Admin/AdminOrderController.php`
- `backend/app/Http/Controllers/Api/Customer/ComplaintController.php`
- `backend/app/Http/Resources/OrderResource.php`
- `backend/tests/Feature/AdminOperationsApiTest.php`
- `PHASE_06_ORDERS_INVENTORY_DELIVERY_REPORT_AR.md`

## نتائج الفحوصات

| الفحص | النتيجة |
|---|---|
| التحقق الساكن من عدم وجود انتقال Vendor إلى shipped | **PASS** |
| التحقق الساكن من حارس Admin لوجود Delivery | **PASS** |
| التحقق من حالات OrderResource المطلوبة | **PASS** |
| `git diff --check` | **PASS** |
| اختبارات دورة الطلب والمخزون والتوصيل PHPUnit | **BLOCKED** — PHP وComposer غير متوفرين |
| اختبار التزامن ومنع خصم المخزون مرتين | **BLOCKED** — لم يتم تشغيل PHPUnit |
| اختبار الشكاوى IDOR فعليًا | **BLOCKED** — لم يتم تشغيل PHPUnit |
| اختبار Flutter لعقد الحالات | **BLOCKED** — Flutter/Dart غير متوفرين |

## المخاطر المتبقية

يلزم تشغيل الاختبارات في بيئة Laravel للتأكد من أن migration Delivery تقبل الـ Fixture الجديد وأن جميع المسارات الإدارية/التاجرية تستخدم الحارس ذاته. كما يجب تنفيذ اختبار تكاملي حقيقي للطلبات متعددة التجار؛ الكود الحالي يرفض اختيار Pickup واحد لطلب متعدد التجار ويتطلب سياسة تقسيم أو تنسيقًا إداريًا مستقلًا.

## القرار

`PARTIAL` — تم منع تجاوز حالة الشحن، وإكمال حالات المورد، والتحقق من ملكية البائع في الشكاوى. تبقى اختبارات runtime والتزامن محجوبة بسبب غياب PHP/Composer وFlutter.
