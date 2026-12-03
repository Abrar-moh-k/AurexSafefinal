# تقرير المرحلة الخامسة — نظام الطلبات وإدارة العمليات

تم تنفيذ طبقة عمليات Vendor الديناميكية للطلبات وطلبات الخدمات، مع ربطها بنفس دورة الحالات المستخدمة في تطبيق العميل ولوحة الإدارة، وتطبيق عزل ملكية البيانات حسب التاجر.

## العمليات المنفذة

| المجال | المسارات | الوظائف |
|---|---|---|
| طلبات المنتجات | `GET /api/vendor/orders`، `GET /api/vendor/orders/{id}`، `PUT /api/vendor/orders/{id}/status` | قائمة الطلبات، التفاصيل، البحث والفلاتر، وتحديث الحالة |
| طلبات الخدمات | `GET /api/vendor/service-requests`، `GET /api/vendor/service-requests/{id}`، `PUT /api/vendor/service-requests/{id}/status` | قائمة الطلبات، التفاصيل، قبول وتنفيذ وإكمال وإلغاء الطلب |

## دورة طلبات المنتجات

تم اعتماد الانتقالات التالية:

```text
pending → accepted → processing → shipped → delivered
pending → cancelled
accepted → cancelled
processing → cancelled
```

يتم رفض أي انتقال غير مسموح، ولا يمكن إعادة تنفيذ الحالة نفسها. عند الإلغاء يُطلب سبب الإلغاء، ويتم إرجاع الكمية إلى مخزون المنتج، كما يُرسل إشعار للعميل.

## دورة طلبات الخدمات

تم اعتماد المسار التشغيلي:

```text
pending → accepted → in_progress → awaiting_confirmation → completed
pending → completed  (توافق مع العقد السابق)
pending / accepted / in_progress → cancelled
```

يستمر دعم المسار السابق الذي يسمح بإكمال طلب الخدمة مباشرة من `pending` حتى لا ينكسر عقد Customer API والاختبارات القائمة، بينما تمنع بقية القفزات غير المسموحة.

## ملكية البيانات والأمان

لا يستطيع التاجر الوصول إلى طلب لا يحتوي على عنصر تابع لمتجره. يتم تحديد الملكية من `order_items.vendor_id` وليس من قيمة يرسلها Flutter. وبالنسبة لطلبات الخدمات يتم التصفية عبر `service_requests.vendor_id`. جميع المسارات محمية بـSanctum و`role:vendor`.

## Flutter Vendor

تمت إضافة وحدة:

```text
lib/features/vendor_operations/vendor_operations.dart
```

وتتضمن نموذج العملية، خدمة API، Controller، وشاشة عمليات RTL تحتوي على تبويبين لطلبات المنتجات وطلبات الخدمات، مع تحميل حقيقي من API وقائمة حالات وإجراءات لتحديث الحالة. تم دعم حالات التحميل والخطأ والتحديث وإعادة تحميل القائمة بعد العملية.

## الإشعارات

عند تحديث طلب المنتج أو طلب الخدمة يتم إنشاء إشعار Customer داخل Backend مع رقم الطلب والحالة الجديدة. يبقى التنفيذ في Laravel لضمان أن الإشعار مرتبط بعملية موثوقة وليس بتغيير واجهة محلي.

## التحقق

| الفحص | النتيجة |
|---|---:|
| كامل Laravel Feature Tests | **50 اختبارًا ناجحًا** |
| Assertions | **424 assertion** |
| PHP lint | ناجح |
| migrations وseed | ناجح |
| Flutter Tree-sitter | **50 ملف Dart ناجح** ويشمل Vendor Operations |

## ملاحظة تشغيلية

تم تنفيذ طبقة الـAPI وشاشات العمليات، لكن لم تُضف بعد إلى Bottom Navigation الرئيسي للتاجر؛ سيتم ربطها مع Shell التنقل التشغيلي الكامل في مرحلة توحيد بقية شاشات الطلبات والإشعارات. يمكن فتحها حاليًا عبر `VendorOperationsScreen` بعد استيراد الوحدة.
