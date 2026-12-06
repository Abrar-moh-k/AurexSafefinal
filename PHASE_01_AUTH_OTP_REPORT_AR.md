# تقرير المرحلة الأولى: التسجيل والمصادقة وOTP

- **تاريخ التنفيذ:** 2026-12-06
- **المستودع:** https://github.com/Abrar-moh-k/AurexSafefinal
- **الفرع الأساسي:** `main`
- **SHA الأساسي:** `ffab2ebf6af5fc76194923fb2d303dfd01dfeda4`
- **فرع الإصلاح:** `phase/01-auth-otp`
- **Commit SHA الناتج:** 2fcbc0a8ad48068c6ea2de39b7f301e0fed0d83f
- **الحالة:** `PARTIAL` مع اختبارات تشغيلية `BLOCKED`

## نطاق الفحص

تمت مراجعة عقد تسجيل Customer وVendor وDelivery، وطلبات Laravel المرتبطة بها، وخدمات وشاشات Flutter، ومسارات OTP الخاصة بتوثيق جهات الاتصال، وتغيير بيانات الاتصال، وسياسة `remember_me`.

## المشكلات المثبتة والإصلاحات

### F-01 — عدم تطابق تسجيل Vendor

- **المشكلة:** شاشة تسجيل Vendor كانت ترسل `name` بينما Laravel يتطلب `owner_name`، كما كانت لا ترسل `terms_accepted` رغم أن Laravel يفرض قاعدة `accepted`.
- **السبب الجذري:** انفصال أسماء الحقول بين شاشة Flutter و`VendorRegisterRequest`.
- **الإصلاح:** تعديل الشاشة لإرسال `owner_name` وإضافة مربع موافقة غير محدد افتراضيًا وإرسال `terms_accepted`.
- **الملفات المعدلة:**
  - `flutter/Vendor/lib/features/vendor_auth/screens/vendor_auth_screens.dart`

### F-05 — نجاح وهمي عند إرسال OTP للهاتف لدى Vendor

- **المشكلة:** Backend كان ينشئ OTP ويسجل hash ثم يعيد `success=true` للهاتف دون استدعاء SMS Gateway.
- **السبب الجذري:** مسار الإرسال كان ينفذ البريد فقط، ولا يحتوي فرعًا فعليًا للهاتف.
- **الإصلاح:** حقن `SmsGateway` واستدعاء `send()` للهاتف. عند فشل البريد أو SMS يُحذف سجل التحقق ويُعاد HTTP 503 مع `delivery_failed` بدل نجاح وهمي.
- **الملفات المعدلة:**
  - `backend/app/Http/Controllers/Api/Vendor/VendorOnboardingController.php`
  - `backend/tests/Feature/VendorAuthApiTest.php`

## قرارات السياسة

- تسجيل Customer الحالي ينشئ الحساب نشطًا ويُصدر Token عند تسجيل الدخول؛ تأكيد البريد مطلوب لتغيير بيانات الاتصال، وليس شرطًا موثقًا قبل أول دخول في الكود الحالي. لم أغيّر هذه السياسة دون قرار عمل صريح.
- Vendor يحصل على onboarding token قبل اكتمال التوثيق حتى يستطيع استكمال KYB؛ هذا token محدود بنطاق `vendor:onboarding`، بينما token التشغيل الكامل لا يصدر إلا للحساب النشط.
- OTP الموحد للتوثيق هو 6 أرقام مع صلاحية 10 دقائق و5 محاولات في Vendor وCustomer. OTP تسليم الطلب Delivery منفصل ومحدد حاليًا بـ4 أرقام وفق عقد التسليم، لذلك لم أخلط بين النوعين دون تغيير عقد دورة الطلب.
- `remember_me` ظاهر في Customer ويرسل إلى Backend، لكن Backend لا يغير مدة أو طبيعة جلسة Sanctum بناءً عليه. لم أترك ادعاءً بأنه يمدد الجلسة؛ يحتاج القرار التالي إما إزالة الخيار من Flutter أو تصميم سياسة جلسات حقيقية قبل تعديل إضافي.

## الاختبارات المنفذة فعليًا

| الاختبار | الأمر | النتيجة |
|---|---|---|
| فحص خط الأساس الساكن | `python3 tools/verify.py` قبل التعديل | `FAIL` — 21 مشكلة Dart و4 مشاكل عقود طلبات وPython غير قابل للاستيراد بسبب `httpx` مفقود |
| فحص diff | `git diff --check` | `PASS` |
| التحقق الساكن بعد إصلاح المرحلة | `python3 tools/verify.py` | `FAIL` بسبب مشكلات موجودة أخرى في المشروع؛ لا توجد أخطاء whitespace في التعديل |
| اختبار Vendor PHPUnit المضاف | `php artisan test --filter VendorAuthApiTest` | `BLOCKED` — PHP وComposer غير مثبتين في البيئة |
| تحليل Flutter | `flutter analyze` | `BLOCKED` — Flutter/Dart غير مثبتين |
| اختبار Flutter | `flutter test` | `BLOCKED` — Flutter/Dart غير مثبتين |

## الاختبار المضاف وغير المشغّل

أُضيف اختبار `test_vendor_contact_otp_fails_explicitly_when_sms_provider_is_not_configured`، ويتحقق من HTTP 503، و`delivery_failed`، وعدم بقاء سجل تحقق قابل للاستخدام. لم يُشغّل بسبب غياب PHP وComposer.

## المشكلات المتبقية والمخاطر

1. لا يمكن اعتماد المرحلة PASS قبل تشغيل PHPUnit وFlutter على بيئة تحتوي PHP/Composer وFlutter/Dart وقاعدة اختبار معزولة.
2. توجد 21 إشارة فشل في بوابة Dart الساكنة، وبعضها في ملفات مصادقة أو ملفات مشتركة، ويجب فصل أخطاء parser fallback عن أخطاء Dart الحقيقية عبر Flutter analyzer.
3. سياسة `remember_me` غير محسومة وظيفيًا؛ الخيار الحالي لا يثبت اختلافًا في مدة الجلسة.
4. إرسال OTP للبريد يعتمد على إعداد Mailer؛ الاختبار التشغيلي الحقيقي يحتاج Mail fake أو مزود اختبار، دون إرسال إنتاجي.

## قرار المرحلة

`PARTIAL` — تم تنفيذ إصلاحات عقد Vendor وصدق إرسال OTP وإضافة اختبار، لكن التحقق التشغيلي الكامل `BLOCKED` لغياب toolchains. لا تُعتبر المرحلة مكتملة ولا ينتقل العمل إلى المرحلة التالية قبل توفير بيئة تشغيل مناسبة أو توثيق اعتماد استمرار المراجعة الساكنة فقط.
