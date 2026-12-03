# حالة الربط الموحد في AurexSafe

## التطبيقات

المشروع يحتوي على Backend Laravel موحد وتطبيقات Flutter مستقلة للعميل والتاجر والإدارة والمندوب. جميع التطبيقات تستخدم قاعدة البيانات نفسها وعقود API نفسها، بينما يملك كل تطبيق مفتاح جلسة وصلاحيات مختلفة.

## إضافة إدارة التوصيل في Admin

تمت إضافة الشاشة في:

```text
flutter/Admin/lib/features/admin_delivery/screens/admin_delivery_screen.dart
```

والخدمة في:

```text
flutter/Admin/lib/features/admin_delivery/services/admin_delivery_service.dart
```

والنماذج في:

```text
flutter/Admin/lib/features/admin_delivery/models/admin_delivery_models.dart
```

تمت إضافة عنصر `إدارة التوصيل` داخل `AdminShellScreen` بصلاحية `manage-orders`.

## المسارات المستخدمة

```text
GET  /api/admin/deliveries
GET  /api/admin/delivery-drivers
POST /api/admin/orders/{order}/delivery/assign
GET  /api/delivery/dashboard
GET  /api/delivery/deliveries
POST /api/delivery/deliveries/{delivery}/status
POST /api/delivery/deliveries/{delivery}/confirm
```

## دورة العمل

يجهز Vendor الطلب بالحالة `ready_for_pickup`، فينشئ Laravel مهمة Delivery غير مسندة. يفتح Admin شاشة إدارة التوصيل، يختار التوصيلة ومندوبًا نشطًا، ثم يسند الطلب. بعد ذلك تظهر المهمة في تطبيق Delivery، ويستطيع المندوب تحديث الحالات وإتمام التسليم عبر OTP.

## حدود الاختبار

تم فحص PHP syntax وفحص بنية الأقواس والاستيرادات الأساسية في ملفات Admin وDelivery. يجب تشغيل `flutter analyze` و`flutter test` محليًا لكل تطبيق، ثم اختبار API على قاعدة بيانات اختبار قبل الاستخدام الإنتاجي.
