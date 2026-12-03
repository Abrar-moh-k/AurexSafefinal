# AurexSafe V1 — الإصدار الأول بدون Delivery

هذه النسخة تضم ثلاثة تطبيقات فقط: Customer وVendor وAdmin، مع Laravel API موحد وخدمة Python AI. تم استبعاد تطبيق Delivery والمندوب ومسارات التوصيل من هذا الإصدار، مع إبقاء دورة التجارة الأساسية: التصفح، المنتجات، الخدمات، السلة، checkout، الطلبات، طلبات الخدمات، المحادثة، الإشعارات، التقارير، وإدارة الإدارة.

## الهوية

- Burgundy: `#6B1E3A`
- Dark Burgundy: `#421225`
- Wine: `#8B2E4E`
- Gold: `#D6A756`
- الخلفية: أبيض

## التطبيقات

```text
backend/
flutter/Customer/
flutter/Vendor/
flutter/Admin/
python/chatbot_ai/
```

## دورة الطلب في V1

```text
Customer → إنشاء طلب → Vendor: pending
Vendor → accepted → processing → shipped → delivered
Admin → متابعة الطلبات والمستخدمين والتجار والمنتجات والخدمات والتقارير
```

لا توجد في هذه النسخة مسارات delivery أو تطبيق مندوب أو إسناد مهام توصيل.

## ملاحظة الاختبار

تم الحفاظ على منطق الخدمات وواجهات API قدر الإمكان، لكن يجب تنفيذ `flutter pub get` و`flutter analyze` و`flutter test` و`flutter build` على Windows قبل وصف النسخة بأنها خالية من التحذيرات.

## تنبيه حول الملفات

أي ملفات أو وثائق تخص Delivery ليست جزءًا من V1. سيُعاد إدخالها في إصدار مستقل لاحق بعد اعتماد دورة التوصيل واختبارها.
