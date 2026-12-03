# تقرير المرحلة الثالثة — Vendor Authentication

## النطاق المنفذ

تم تنفيذ مسار مصادقة وتسجيل التاجر بشكل ديناميكي ومترابط بين Flutter وLaravel، وليس كواجهات ثابتة. يشمل التنفيذ تسجيل التاجر، إنشاء سجل المستخدم والمتجر، الدخول، فحص الجلسة، الخروج، حالات الموافقة، طلب استعادة كلمة المرور، التحقق من OTP، وتغيير كلمة المرور.

## Backend Laravel

| الوظيفة | المسار | التنفيذ |
|---|---|---|
| إنشاء حساب تاجر | `POST /api/vendor/register` | ينشئ `users` و`vendors` داخل transaction واحدة بحالة `pending` |
| تسجيل دخول التاجر | `POST /api/vendor/login` | يتحقق من الدور والحالة وكلمة المرور ويصدر Sanctum token مستقلًا |
| فحص الجلسة | `GET /api/vendor/me` | يعيد بيانات المستخدم والمتجر والحالة الحالية |
| تسجيل الخروج | `POST /api/vendor/logout` | يحذف التوكن الحالي |
| طلب رمز الاستعادة | `POST /api/vendor/forgot-password` | ينشئ OTP hash صالحًا عشر دقائق ويرسله عبر Notification |
| التحقق من الرمز | `POST /api/vendor/verify-reset-code` | يتحقق من الرمز ويمنع الاستخدام بعد الانتهاء أو خمس محاولات فاشلة |
| تغيير كلمة المرور | `POST /api/vendor/reset-password` | يغير كلمة المرور، يصرف الرمز، ويلغي جلسات التاجر السابقة |

تمت إضافة migration لتوسيع `vendors` ببيانات وصف المتجر ونوع النشاط ووقت قبول الشروط، وmigration لجدول `vendor_password_reset_codes` مع `code_hash` و`expires_at` و`verified_at` و`used_at` و`attempts`.

## حالات الحساب

يمنع Backend الدخول التشغيلي قبل الموافقة. عند تسجيل الحساب يبدأ التاجر بحالة `pending`. الحساب النشط `active` ينتقل إلى التطبيق التشغيلي، بينما `rejected` و`suspended` و`blocked` تعيد استجابة حالة واضحة يستطيع Flutter توجيهها إلى شاشة الحالة المناسبة.

## واجهات Flutter

تم إنشاء entrypoint مستقل:

```bash
flutter run -t lib/vendor_main.dart
```

وتم إنشاء وحدات Vendor Auth التالية:

```text
lib/features/vendor_auth/
├── controllers/vendor_auth_controller.dart
├── models/vendor_auth_models.dart
├── services/vendor_auth_service.dart
└── screens/vendor_auth_screens.dart
```

الشاشات المنفذة هي Splash، Login، Register، Forgot Password، Verify OTP، Reset Password، وحالة الحساب. جميعها تستخدم `ApiClient` و`TokenStorage` المشتركين، مع مفتاح توكن مستقل `aurexsafe_vendor_access_token`، ولا توجد بيانات متجر ثابتة داخل الواجهة.

تم نسخ شعار Vendor المرفق إلى:

```text
flutter/assets/branding/aurexsafe_vendor_logo.png
```

وتطبيق هوية AurexSafe الرسمية: RTL، Poppins، الأزرق الداكن `#0F4C81`، والبرتقالي `#F39C12`.

## الاختبارات

| الفحص | النتيجة |
|---|---:|
| كامل Laravel Feature Tests | **47 اختبارًا ناجحًا** |
| Assertions | **409 assertion** |
| اختبارات Vendor Auth الجديدة | **4 اختبارات ناجحة / 25 assertion** |
| PHP lint | ناجح لجميع ملفات `app` و`routes` و`database` و`tests` |
| Flutter Tree-sitter | **45 ملف Dart ناجح**، بعد إضافة ملفات Vendor إلى الفاحص |
| `migrate:fresh --seed --force` | ناجح |

## ملاحظات الأمان

لا يعيد Backend رمز OTP في الإنتاج، ولا يسجل الرمز في السجلات. يستخدم hash للرمز، مدة صلاحية عشر دقائق، حدًا أقصى لخمس محاولات، وصرفًا لمرة واحدة. بعد تغيير كلمة المرور يتم إلغاء توكنات التاجر السابقة. كما أن تسجيل الدخول لا يكشف ما إذا كان البريد موجودًا عند فشل بيانات الاعتماد.

## حدود المرحلة الحالية

تم وضع Dashboard مؤقتة بعد نجاح الدخول لتأكيد أن الجلسة تعمل، وسيتم استبدالها بلوحة التاجر التشغيلية في المرحلة الرابعة وما بعدها. لم يتم بعد تنفيذ المنتجات والخدمات والطلبات والشات الخاص بالتاجر، لأن ذلك مخطط للمراحل اللاحقة.

بيئة التنفيذ الحالية لا تحتوي على Flutter SDK، لذلك تم التحقق من صحة ملفات Dart عبر Tree-sitter والاستيرادات المحلية، بينما يحتاج التشغيل المرئي الفعلي إلى تنفيذ `flutter pub get` ثم `flutter run -t lib/vendor_main.dart` على جهاز المستخدم أو بيئة Flutter مكتملة.
