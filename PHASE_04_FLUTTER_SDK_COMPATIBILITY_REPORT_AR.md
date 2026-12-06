# تقرير المرحلة الرابعة: توافق Flutter وSDK

- **تاريخ التنفيذ:** 2026-12-06
- **المستودع:** https://github.com/Abrar-moh-k/AurexSafefinal
- **الفرع الأب:** `phase/03-admin-approvals-permissions`
- **SHA الأب:** `18ec3ac13298bdeeb3e90b9afce25bdf1eec1547`
- **فرع الإصلاح:** `phase/04-flutter-sdk-compatibility`
- **Commit الإصلاح:** سيُثبت بعد commit هذه المرحلة
- **Pull Request:** لم يُنشأ
- **قرار المرحلة:** `PARTIAL`؛ الإصلاح ساكن، وتشغيل Flutter محجوب لعدم وجود Flutter/Dart

## المشكلة والسبب الجذري

كانت ثيمات التطبيقات الأربعة تستخدم constructors قديمة أو غير متوافقة مع SDK الحديث المستهدف (`CardTheme` و`DialogTheme` و`TabBarTheme`). هذا النوع من التعارض يظهر أثناء التحليل أو البناء حسب نسخة Flutter، وقد يمنع بناء التطبيق حتى لو كان التصميم نفسه صحيحًا.

## الإصلاح المنفذ

تم تحديث constructors في ملفات الثيمات الأربعة إلى صيغ بيانات الثيم الحالية: `CardThemeData` و`DialogThemeData` و`TabBarThemeData`، من دون تغيير الألوان أو RTL أو الخطوط أو سلوك الشاشة. جرى التحقق من عدم بقاء الصيغ القديمة في كود التطبيقات.

لم يتم رفع إصدار Flutter عشوائيًا ولم تتم إضافة اعتماد جديد. بقيت قيود `pubspec.yaml` كما هي إلى حين تشغيل SDK الفعلي والتحقق من توافقها في البيئة المستهدفة.

## الملفات المعدلة

- `flutter/Admin/lib/core/theme/app_theme.dart`
- `flutter/Customer/lib/core/theme/app_theme.dart`
- `flutter/Delivery/lib/core/theme/app_theme.dart`
- `flutter/Vendor/lib/core/theme/app_theme.dart`
- `PHASE_04_FLUTTER_SDK_COMPATIBILITY_REPORT_AR.md`

## نتائج الاختبارات والفحوصات

| الفحص | النتيجة |
|---|---|
| البحث عن constructors القديمة في التطبيقات الأربعة | **PASS** — لم تُوجد صيغ `CardTheme(` أو `DialogTheme(` أو `TabBarTheme(` في الثيمات |
| `git diff --check` | **PASS** |
| `flutter --version` | **BLOCKED** — Flutter غير مثبت |
| `flutter pub get` للتطبيقات الأربعة | **BLOCKED** — Flutter/Dart غير متوفرين |
| `flutter analyze` للتطبيقات الأربعة | **BLOCKED** — لم يتم تشغيله |
| `flutter test` للتطبيقات الأربعة | **BLOCKED** — لم يتم تشغيله |
| بناء Android APK | **NOT RUN** — لا توجد أداة Flutter/Android SDK صالحة في البيئة |

## المخاطر المتبقية

قد تكون بعض APIs متأثرة بإصدار Flutter أدق من القيد المعلن في المشروع؛ لذلك يلزم تشغيل `flutter pub get`, `flutter analyze`, والاختبارات على نسخة SDK المعتمدة قبل الدمج. لا يمكن اعتبار المرحلة `PASS` اعتمادًا على الاستبدال النصي وحده.

## القرار

`PARTIAL` — تم تطبيق الإصلاح المحدد في التطبيقات الأربعة وأثبت الفحص الساكن إزالة constructors القديمة، لكن التحقق التشغيلي والبناء محجوبان حتى توفير Flutter/Dart وAndroid SDK.
