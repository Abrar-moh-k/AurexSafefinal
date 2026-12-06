# تقرير المرحلة الثانية: استعادة كلمة المرور وإدارة الجلسات والتوكنات

- **تاريخ التنفيذ:** 2026-12-06
- **المستودع:** https://github.com/Abrar-moh-k/AurexSafefinal
- **الفرع الأب:** `phase/01-auth-otp`
- **SHA الأب:** `583b2afb7c4caeb9a35ee89e36ca4cb19e3f550f`
- **فرع الإصلاح:** `phase/02-password-reset-sessions`
- **Commit SHA الناتج:** c1ac2f16439b2d638a99c5d9b850a9d52c672f33
- **الحالة:** `PARTIAL` مع اختبارات تشغيلية `BLOCKED`

## نطاق المراجعة

تم فحص مسارات Customer وVendor وDelivery لاستعادة كلمة المرور، وطلبات التحقق، وإبطال الجلسات بعد تغيير كلمة المرور، وتخزين Sanctum Token، ومعالجة 401، وتبديل الحساب، ومسار Vendor `/vendor/me`، وإشعار Customer الذي ينشئ الرابط `aurexsafe://reset-password`.

## النتائج

### Deep Link — F-02

- **المشكلة المثبتة:** رابط `aurexsafe://reset-password` كان مذكورًا في إشعار البريد ومسارات Flutter، لكن Customer Android لم يكن يحتوي Intent Filter، ولم يكن التطبيق يستقبل الرابط أو يستخرج `token` و`email` تلقائيًا. كما لم يوجد إعداد URL scheme في iOS.
- **الإصلاح:**
  - إضافة `app_links`.
  - إضافة `CustomerDeepLinkService` لمعالجة initial link والروابط اللاحقة.
  - قبول scheme `aurexsafe` والهدف `reset-password` فقط.
  - رفض الرابط المختلف أو الناقص دون تنقل.
  - تمرير البريد والرمز إلى شاشة إعادة التعيين دون تسجيلهما أو تخزينهما في الخدمة.
  - إضافة Android Intent Filter وiOS URL scheme.
  - إضافة اختبارين لتحليل الروابط الصحيحة وغير الصحيحة.

### استعادة كلمة المرور والجلسات

المراجعة الساكنة أثبتت أن Backend Customer يستخدم Laravel Password Broker، لا يكشف وجود البريد في رد Forgot Password، يبطل الرمز بعد نجاح reset، ويبطل Sanctum tokens بعد تغيير كلمة المرور. كما أن Vendor وDelivery يستخدمان سجلات OTP أحادية الاستخدام مع انتهاء ومحاولات محدودة ويبطلان الجلسات بعد النجاح.

المراجعة أثبتت كذلك وجود حارس على Flutter Customer وVendor وDelivery لتنظيف Secure Storage عند 401، مع مقارنة التوكن قبل التنظيف حتى لا يمسح توكنًا أحدث بعد تبديل الحساب. مسار Vendor `/vendor/me` مستثنى من الإبطال التلقائي لأن Vendor يستخدمه لاستعادة onboarding session من رد 403؛ يحتاج هذا السلوك اختبار Flutter تشغيليًا.

أُضيفت اختبارات Backend Customer للتأكد من:

- تطابق رد Forgot Password للبريد المعروف وغير المعروف.
- تغيير كلمة المرور بالرمز الصحيح.
- إبطال الجلسات القديمة.
- عدم إعادة استخدام رمز reset.
- رفض الرمز غير الصحيح وعدم تغيير كلمة المرور.

## الملفات المعدلة

- `flutter/Customer/pubspec.yaml`
- `flutter/Customer/android/app/src/main/AndroidManifest.xml`
- `flutter/Customer/ios/Runner/Info.plist`
- `flutter/Customer/lib/core/deep_links/customer_deep_link_service.dart`
- `flutter/Customer/lib/aurexsafe_integration_example.dart`
- `flutter/Customer/test/customer_deep_link_test.dart`
- `backend/tests/Feature/CustomerPasswordResetApiTest.php`

## الاختبارات

| الاختبار | الأمر | النتيجة |
|---|---|---|
| فحص صياغة التعديلات | `git diff --check` | سيتم تشغيله قبل الـ commit |
| XML Android/iOS | `python3` XML parser | قابل للتشغيل محليًا |
| Customer Flutter pub/analyze/test | `flutter pub get`, `flutter analyze`, `flutter test` | `BLOCKED` — Flutter/Dart غير مثبتين |
| Customer PHPUnit | `php artisan test --filter CustomerPasswordResetApiTest` | `BLOCKED` — PHP وComposer غير مثبتين |
| اختبار فتح الرابط من خارج التطبيق | جهاز Android/iOS فعلي أو Emulator | `NOT RUN` — لا توجد بيئة Flutter/جهاز |

## المخاطر والمتبقي

1. لم يُثبت التشغيل الفعلي للرابط من خارج التطبيق بسبب غياب Flutter وAndroid/iOS runtime.
2. يجب تشغيل `flutter pub get` والتحقق من توافق نسخة `app_links` مع Flutter SDK المعتمد قبل الدمج.
3. يجب اختبار الرابط المنتهي أو الرمز غير الصحيح عبر التطبيق، وليس Backend فقط.
4. لا توجد App Links/Universal Links HTTPS؛ الموجود هو custom scheme، وهو أقل مقاومة للاختطاف من HTTPS verified links.
5. لا تزال سياسة `remember_me` غير منفذة كاختلاف حقيقي في مدة الجلسة؛ لم أغيّرها في هذه المرحلة لأنها تحتاج قرار سياسة جلسات.

## قرار المرحلة

`PARTIAL` — تم إصلاح فجوة Deep Link وإضافة اختبارات Backend وFlutter، لكن لا يمكن اعتماد PASS حتى تُشغّل اختبارات PHP وFlutter واختبار فتح الرابط على Emulator/جهاز فعلي.
