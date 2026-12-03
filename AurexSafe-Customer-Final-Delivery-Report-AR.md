# تقرير التسليم النهائي — AurexSafe Customer
**الفرع:** `arena/56d33317-aurexsafe` — **تاريخ التقرير:** 2026-11-22
**النطاق المنفَّذ في هذه الجلسة:** حزمة الإصلاحات الحرجة (الشكاوى، الإشعارات، تغيير البريد/الجوال بـOTP، إدارة الجلسات، الوضع الداكن، حجم الخط) + إعادة بناء شاشات المحور التجاري (الرئيسية، التصنيفات، المفضلة، السلة) + تقوية الـBackend وكتابة اختبارات.

---

## 1. ملخص تنفيذي

| البند | الحالة |
|---|---|
| الشكاوى: الإرسال + التأكيد + رقم التذكرة | ✅ مُصلح ومربوط بـAPI (كان الزر يفشل بصمت) |
| صفحة تفاصيل الشكوى + الخط الزمني | ✅ جديدة بالكامل ومربوطة بـ`GET /customer/complaints/{id}` |
| الإشعارات من البداية للنهاية | ✅ تبويبان (الكل/غير المقروء)، حذف/حذف الكل، تحديث عند وصول FCM، عدّاد غير المقروء من `meta` |
| تغيير البريد/الجوال بـOTP حقيقي | ✅ جدول تحقق + إشعار بريد/بوابة SMS + شاشة إدخال رمز من 6 خانات |
| تسجيل الخروج: الجهاز الحالي / الأجهزة الأخرى / الكل | ✅ تمييز واضح + تأكيد + إبطال من الخادم + `revokeCurrentDevice()` |
| الوضع الداكن | 🟡 مُركزي بالكامل + 11 شاشة محوّلة بالكامل؛ 15 شاشة ما زالت بألوان ثابتة (تفصيل في §10) |
| حجم الخط | ✅ 4 مستويات، يُطبَّق عالميًا عبر `MediaQuery.textScaler` ويتعايش مع مقياس النظام، محفوظ محليًا وعلى الخادم |
| صفحة الترخيص الوهمية | ✅ لا وجود لملف ترخيص منفصل في التطبيق؛ لا توجد نصوص اعتماد/شهادات مُختلقة؛ تم التحقق ببحث نصي |
| الهوية البصرية | ✅ الأساسي تم توحيده إلى `#FF6600`، خلفية دافئة `#FFF5EE`، سطوح `#FAFAFC`، نص `#1A1A24`، خط Cairo |
| الاختبارات | ⏳ 6 ملفات اختبار Dart + 2 اختبارات PHP مكتوبة؛ **لم تُشغَّل** لعدم توفر Toolchain (انظر §2) |

---

## 2. قيود البيئة والتحقق (إفصاح صريح)

بيئة العمل هذه تحتوي `node` و`python3` فقط. **لا يوجد** `flutter` ولا `dart` ولا `php` ولا `composer`، لذلك:

- ❌ لم يُنفَّذ `flutter pub get` / `flutter analyze` / `flutter test` فعليًا.
- ❌ لم يُنفَّذ `php artisan route:list` / `test` / `migrate` فعليًا.
- ✅ ما تم تنفيذه فعليًا كتحقق:
  1. فحص توازن الأقواس `{} () []` لكل ملفات `flutter/Customer/lib/**/*.dart` (مع تجاهل النصوص والتعليقات، بما فيها النصوص الثلاثية) → **لا يوجد ملف غير متوازن**.
  2. نفس الفحص لكل ملفات PHP المعدّلة/الجديدة + `routes/api.php` → **متوازنة**.
  3. فحص عدم وجود أحرف CJK/غريبة داخل الكود (نتيجة حادثة سابقة) → **لا شيء**.
  4. فحص `const` الممنوع: البحث عن `const` يحتوي `context.`/`Theme.of` في الملفات المعاد كتابتها → لا نتائج حقيقية.
  5. `grep` على بقايا واجهات قديمة (`showSearch`, `FavoriteController` خارج المجلد، `0xFFFF6A00`) → نظيف.
  6. مطابقة توقيعات الخدمات/المتحكمات/النماذج سطرًا بسطر مع كل واجهة تستدعيها (الشكاوى، الإعدادات، المفضلة، السلة، الإشعارات).

**لذلك:** أي عبارة في هذا التقرير بمعنى «تم الاختبار» تعني «تم التحقق ساكنًا» ما لم يُذكر خلاف ذلك.

---

## 3. الإصلاحات الحرجة السبع

### 3.1 الشكاوى لا تُرسل / لا تُؤكِّد (كانت العلة الأساسية)
**الأعراض:** الضغط على «إرسال» لا يفعل شيئًا أو يفشل بلا رسالة، وبعد الإرسال الناجح لا يظهر رقم مرجعي.

**الأسباب الفعلية المكتشفة:**
1. `ComplaintController.submit()` كان يعيد `null` عند فشل التحقق المحلي **دون** تعيين أي رسالة (`errorMessage` يبقى `null`) → لا SnackBar ولا خطأ حقلي.
2. الشاشة كانت تعرض `e.toString()` في بعض المسارات (تسريب رسائل تقنية للمستخدم).
3. لا شاشة تفاصيل للشكوى، و`AppRoutes.complaintDetails` موجود لكن لا يوجد Route فعلي لها في `onGenerateRoute` → 404.
4. الـBackend: `complaint_updates` لم يكن يُكتب فيه سجل عند الإنشاء، و`ComplaintResource` لم يكن يُرجع `updates`/`type_label`/`preferred_contact`، و`CreateComplaintRequest` لم يكن يتحقق من `vendor_id`/`preferred_contact`/`consent`.

**ما تم:**
- `ComplaintController`: تحقق حقيقي لكل حقل + `fieldErrors` + `errorMessage` عربي + حالة `submitting` + **إبقاء المدخلات عند الخطأ** + دمج أخطاء 422 القادمة من الخادم في الحقول.
- `ComplaintScreen`: بطاقة نجاح تعرض **رقم التذكرة الحقيقي** من الخادم، تمرير تلقائي لأعلى عند الخطأ، سجل الشكاوى السابق، زر «عرض التفاصيل».
- `ComplaintDetailsScreen` + `ComplaintDetailsController` (جديدان): تفاصيل + خط زمني للحالة + المرفق + الحل.
- Backend: `ComplaintUpdate` model + تسجيل الحدث الابتدائي عند الإنشاء + تسجيل كل تغيير حالة من لوحة الإدارة + `ComplaintResource` مُوسَّع + تحقق `CreateComplaintRequest` + حماية ملكية في `show` (شكوى مستخدم آخر = 404).

### 3.2 الإشعارات (End-to-End)
- `GET /customer/notifications?unread=1` مفعّل، و`meta.unread_count` يُستخدم لشارة التبويب.
- الشاشة: تبويبان، سحب للحذف مع تأكيد، «حذف الكل» بتأكيد، «تعليم الكل مقروء»، حالات تحميل/خطأ/فراغ، وربط `reference_type`+`reference_id` بالانتقال الصحيح (طلب/خدمة/شكوى/محادثة) — وإن كان `reference_id` فارغًا يتم التعليم كمقروء فقط دون انتقال أعمى.
- FCM: وصول إشعار في المقدمة → `controller.refresh()`؛ الضغط → `_handlePushTap` مع **قائمة بيضاء** للمسارات المسموحة (حماية من Payload مزوّر).
- دورة حياة التوكن: `registerForCurrentUser()` بعد الدخول وبعد تفعيل الإشعارات، و`revokeCurrentDevice()` قبل الخروج/الخروج الكلي/تغيير كلمة المرور/حذف الحساب.

### 3.3 تغيير البريد/الجوال بـOTP حقيقي
- Backend: `ContactVerificationController` + `customer_contact_verifications` + `ContactVerificationCodeNotification` + `SmsGateway` (driver: `log` أو `http`).
- القواعد: رمز 6 أرقام مُهشَّر (`Hash::make`)، صلاحية 10 دقائق، 5 محاولات، حظر تكرار للقيمة نفسها، تحقق من التفرد قبل الإرسال، وتحديث `email_verified_at`/`phone_verified_at` عند التأكيد.
- **الصدق:** لا يُقال «تم إرسال رمز» إلا بعد استجابة الخادم. في بيئة `testing` يعيد الخادم `debug_code`؛ في الإنتاج يعتمد على `MAIL_*` / `SMS_DRIVER`.
- Flutter: `_ContactChangeSheet` (قيمة + كلمة مرور → رمز → 6 خانات) ثم إعادة تحميل الملف الشخصي.

### 3.4 الجلسات والأجهزة
- `SessionsScreen`: تمييز «هذا الجهاز» vs «أجهزة أخرى»، خروج من جهاز واحد، خروج من الأجهزة الأخرى، خروج كلي — كلها بتأكيد وبإبطال من الخادم (`DELETE /customer/sessions/{id}`, `POST /customer/sessions/logout-others`, `POST /customer/settings/logout-all`).
- لا يُحذف التوكن محليًا كإجراء أساسي؛ الحذف المحلي يحدث **بعد** استجابة الخادم، والحالة الفارغة تعرض «لا توجد جلسات نشطة أخرى».
- لا تُخزَّن التوكنات الخام في سجلات الأجهزة (الجدول يحتفظ ببصمة/معلومات الجهاز فقط).

### 3.5 الوضع الداكن
- توكنات مركزية في `core/theme/app_theme.dart` (سطوح/حدود/نصوص/ألوان دلالية) + امتداد `BuildContext` (`appSurface`, `appSurfaceMuted`, `appBorder`, `appTextPrimary`, `appTextSecondary`, `appPrimary`, `appDanger`, `appSuccess`, `appBrandTint`, `isDarkMode`).
- الثيمات تغطي: AppBar, Cards, Dialogs, BottomSheets, Inputs, Chips, Lists, Tabs, SnackBars, Tooltips, NavigationBar, Badges, Switches, Checkboxes, Radios, Progress, PopupMenu, Dropdown, Dividers.
- شاشات محوّلة بالكامل: home, catalog_card, customer_bottom_navigation, complaints (form/details), notifications, profile, settings, sessions, legal, favorites, categories, cart, app_async_state (الهيكل العظمي لم يعد أبيض في الداكن).
- **الباقي:** 15 شاشة بألوان ثابتة (قائمة دقيقة في §10).

### 3.6 حجم الخط
- 4 مستويات: صغير 0.9 / افتراضي 1.0 / كبير 1.15 / كبير جدًا 1.3.
- يُطبَّق عالميًا في `MaterialApp.builder` عبر `MediaQuery.textScaler` مضروبًا في مقياس النظام (لا يُلغيه)، ومحفوظ في `SharedPreferences` ليُطبَّق قبل أول إطار + محفوظ على الخادم في `user_settings.font_size`.

### 3.7 صفحة الترخيص الوهمية
- تم البحث عن `license`, `about`, `شهادات`, `ISO`, `اعتمادات` → **لا يوجد ملف ترخيص/اعتمادات** في تطبيق العميل. لا حاجة لحذف ملف.
- تم إصلاح الصياغات التي كانت توحي باعتماد غير موثّق:
  - راية الصفحة الرئيسية أصبحت **بدون خصم أو تاريخ انتهاء مُختلق**.
  - نصوص «الدفع عند الاستلام» لا تَعِد بخيار دفع غير مفعّل.
- `legal_screen.dart` يعرض سياسة الخصوصية/الشروط من الخادم، وأي بيانات شركة ناقصة تُعرض كـ«غير متوفر» بدل اختلاقها.

---

## 4. أخطاء أخرى تم اكتشافها وإصلاحها

| # | العَرَض | السبب الجذري | الإصلاح | الملف |
|---|---|---|---|---|
| 1 | `const AppBarTheme(...)` بقيم وقت التشغيل | «Invalid constant value» → الثيم لا يُبنى | إعادة كتابة كاملة `ThemeData` بـ`copyWith` بدون `const` على القيم الديناميكية | `core/theme/app_theme.dart` |
| 2 | `AppThemeController.fontScaleFor` غير موجود | شاشة الإعدادات تنادي دالة غير معرّفة | إضافة الاسم + إبقاء الجدول في `AppTheme` | `core/theme/app_theme_controller.dart` |
| 3 | الشريط السفلي: معامل `showSearch` غير موجود بعد إعادة الكتابة | تعارض بين نسختين من الويدجت | إزالة المعامل وتحديث موقعي الاستدعاء (`cart` index 3، `search` index 1) | `customer_bottom_navigation.dart`, `cart_screen.dart`, `search_screen.dart` |
| 4 | بطاقة المنتج تُظهر سعرًا/خصمًا مُختلقًا للخدمات | نص سعر موحّد لكل الأنواع | `_priceLabel()`: خدمة → «يبدأ من …»، ومنتج → سعر + سعر قبل الخصم مشطوب | `home/widgets/catalog_card.dart` |
| 5 | سعر داخل `${...}` بنص فيه علامة اقتباس واحدة | خطأ تحليل Dart | استخراج `_priceLabel(item)` | `catalog_card.dart` |
| 6 | الهيكل العظمي للتحميل يبقى أبيض في الداكن | لون ثابت `#ECE7E9` | اشتقاق التدرّج من `colorScheme.surface` حسب السطوع | `core/widgets/app_async_state.dart` |
| 7 | الهوم لا يتحدّث بعد العودة للتطبيق | لا مراقب دورة حياة | `WidgetsBindingObserver` + `load(refresh: true)` | `home_screen.dart` |
| 8 | الهوم يتجاوز أفقيًا على 320dp | أعمدة أفقية بمقاسات ثابتة | `LayoutBuilder` + `ConstrainedBox(1080)` + هوامش 14/16/24 | `home_screen.dart` |
| 9 | الزائر يرى أزرارًا تتطلب تسجيل دخول بلا توجيه | لا تمييز ضيف | شريط علوي/ترحيب مختلف + CTA لتسجيل الدخول | `home_screen.dart` |
| 10 | المسننات/الشيفرون معكوسة في LTR | أيقونات ثابتة | `Directionality.of(context)` | home / notifications / details / settings |
| 11 | المفضلة: إزالة تفشل بصمت | `remove()` يبتلع الخطأ | إرجاع `bool` + SnackBar خطأ + إزالة متفائلة داخلية متسقة | `favorite_controller.dart`, `favorites_screen.dart` |
| 12 | السلة: فشل كود الخصم بلا رسالة | لا معالجة لـ`errorMessage` بعد الإجراء | SnackBar يوضح سبب الخادم + تعطيل الأزرار أثناء `actionLoading` | `cart_screen.dart` |
| 13 | السلة: أرقام إنجليزية وعناوين `translateEnglish` | استخدام APIs خاطئة | كل النصوص عربية عبر `translate()` | `cart_screen.dart` |
| 14 | شاشة الإعدادات مكرّرة (700 سطر نسخة ثانية) | تكرار ملف | الملف القديم أصبح `export` واحد إلى النسخة القانونية | `features/settings/screens/settings_screen.dart` |
| 15 | تبويب `notifications/unread-count` مكرر الدلالة | مساران | العميل يستخدم `meta.unread_count` من قائمة الإشعارات | `notifications_screen.dart` |
| 16 | `confirmDismiss` يحذف قبل انتهاء الطلب | `VoidCallback` متزامن | `Future<bool> Function()` + `await` قبل الإزالة من القائمة | `notifications_screen.dart` |
| 17 | الإعدادات: فشل الحفظ يُبقي القيمة المعروضة | تحديث متفائل بلا تراجع | حفظ `previous` والرجوع إليه عند الفشل | `settings_controller.dart` |
| 18 | أزرار محظورة أثناء الإرسال تسمح بالنقر المزدوج | لا حارس | `_busy`/`actionLoading`/`isSubmitting` على كل زر مدمّر أو شبكي | settings / cart / complaints / sessions |
| 19 | `AppRoutes.emailVerification` مسار ميت بلا شاشة | ثابت غير مستخدم ولا مولّد له | حُذف الثابت (كان أي تنقّل إليه سيرمي استثناء) | `core/routes/app_routes.dart` |

---

## 5. ميزات جديدة

1. **صفحة تفاصيل الشكوى** (`ComplaintDetailsScreen`) مع خط زمني ووسم «فريق الدعم».
2. **الخط الزمني للشكاوى في الـBackend** (`complaint_updates`) + تسجيل تلقائي من لوحة الإدارة.
3. **التحقق من البريد/الجوال** (`/customer/contact-verification`, `/confirm`) + قناة SMS قابلة للتبديل + إشعار بريد.
4. **إدارة الأجهزة**: إبطال جهاز واحد / أخرى / الكل، مع سجل `customer_devices`.
5. **`AppThemeController`** مركزي: تخزين مؤقت قبل أول إطار، تطبيق فوري، مزامنة مع الخادم.
6. **مقياس خط عالمي** مع 4 مستويات يقاوم التقطيع.
7. **راية العلامة التجارية** الجديدة في الهوم بدون عروض وهمية + شرائح تصنيفات محسوبة العدد.
8. **`AppLoadingState`/`AppErrorState`/`AppEmptyState`** موحّدة وتعمل في الوضعين.
9. **`SmsGateway`** في الـBackend (`log` افتراضي، `http` عبر `SMS_ENDPOINT`).
10. **اختبارات**: وحدة للشكاوى، النماذج، نظام التصميم، وويدجت لشاشة الشكوى (بما فيها 320dp وtextScaler 1.3).

---

## 6. الملفات

### 6.1 ملفات جديدة

**Backend**
```
backend/app/Models/ComplaintUpdate.php
backend/app/Notifications/ContactVerificationCodeNotification.php
backend/app/Services/SmsGateway.php
backend/database/migrations/2026_11_22_000039_customer_support_verification_hardening.php
backend/tests/Feature/CustomerComplaintFlowApiTest.php
backend/tests/Feature/CustomerContactVerificationApiTest.php
```

**Flutter**
```
flutter/Customer/lib/features/complaints/controllers/complaint_details_controller.dart
flutter/Customer/lib/features/complaints/screens/complaint_details_screen.dart
flutter/Customer/test/complaint_controller_test.dart
flutter/Customer/test/complaint_screen_widget_test.dart
flutter/Customer/test/design_system_test.dart
flutter/Customer/test/models_test.dart
```

### 6.2 ملفات معدّلة (Backend — 15)
```
backend/.env.example
backend/app/Http/Controllers/Api/Admin/AdminComplaintController.php
backend/app/Http/Controllers/Api/Customer/AccountController.php
backend/app/Http/Controllers/Api/Customer/ComplaintController.php
backend/app/Http/Controllers/Api/Customer/ContactVerificationController.php
backend/app/Http/Controllers/Api/Customer/NotificationController.php
backend/app/Http/Requests/CreateComplaintRequest.php
backend/app/Http/Resources/ComplaintResource.php
backend/app/Http/Resources/UserResource.php
backend/app/Models/Complaint.php
backend/config/services.php
backend/tests/Feature/CustomerAccountApiTest.php
backend/tests/Feature/CustomerSupportApiTest.php
```
(`routes/api.php` لم يُعدَّل: جميع المسارات المطلوبة كانت موجودة فعلاً؛ تحقّقتُ سطرًا بسطر.)

### 6.3 ملفات معدّلة (Flutter — 28)
```
flutter/Customer/lib/aurexsafe_integration_example.dart
flutter/Customer/lib/core/notifications/push_notification_service.dart
flutter/Customer/lib/core/routes/app_routes.dart
flutter/Customer/lib/core/theme/app_theme.dart
flutter/Customer/lib/core/theme/app_theme_controller.dart
flutter/Customer/lib/core/widgets/app_async_state.dart
flutter/Customer/lib/features/account/controllers/profile_controller.dart
flutter/Customer/lib/features/account/screens/profile_screen.dart
flutter/Customer/lib/features/account/screens/sessions_screen.dart
flutter/Customer/lib/features/account/screens/settings_screen.dart
flutter/Customer/lib/features/account/services/account_service.dart
flutter/Customer/lib/features/auth/login/screens/customer_login_screen.dart
flutter/Customer/lib/features/auth/models/auth_user.dart
flutter/Customer/lib/features/cart/screens/cart_screen.dart
flutter/Customer/lib/features/categories/screens/categories_screen.dart
flutter/Customer/lib/features/complaints/controllers/complaint_controller.dart
flutter/Customer/lib/features/complaints/models/complaint_model.dart
flutter/Customer/lib/features/complaints/screens/complaint_screen.dart
flutter/Customer/lib/features/complaints/services/complaint_service.dart
flutter/Customer/lib/features/favorites/controllers/favorite_controller.dart
flutter/Customer/lib/features/favorites/screens/favorites_screen.dart
flutter/Customer/lib/features/home/screens/home_screen.dart
flutter/Customer/lib/features/home/widgets/catalog_card.dart
flutter/Customer/lib/features/home/widgets/customer_bottom_navigation.dart
flutter/Customer/lib/features/notifications/screens/notifications_screen.dart
flutter/Customer/lib/features/search/screens/search_screen.dart
flutter/Customer/lib/features/settings/screens/settings_screen.dart
flutter/Customer/test/widget_test.dart
```

### 6.4 ملفات محذوفة
**لا يوجد ملف.** أُزيل فقط ثابت المسار الميت `AppRoutes.emailVerification` (سطر واحد داخل `app_routes.dart`). لم أحذف أي ملف عامل. الملف `features/settings/screens/settings_screen.dart` أُبقي كـ re-export فقط (سطر واحد) لتفادي كسر أي استيراد قديم، ويمكن حذفه لاحقًا بعد تأكيد عدم وجود مستوردين (تحقّقت: لا يوجد).

---

## 7. تغييرات API

> كل التغييرات متوافقة للخلف: الحقول المضافة فقط، لا حذف ولا تغيير معنى.

| Endpoint | التغيير |
|---|---|
| `POST /customer/complaints` | يقبل ويتحقق من `vendor_id`, `preferred_contact` (`app\|phone\|email\|whatsapp`), `consent`, `attachment_url` (داخلي فقط عبر `InternalAttachmentUrl`), `attachment_name`. الاستجابة تحتوي `ticket_number`, `status_label`, `complaint_type_label`, `updates[]` |
| `GET /customer/complaints/{id}` | يتحقق من الملكية (404 لغيره)، ويعيد `updates[]` مرتبة زمنيًا + `resolution` |
| `GET /customer/notifications` | `meta.unread_count`, `meta.filter`؛ دعم `?unread=1` كان موجودًا وأصبح مستخدمًا |
| `POST /customer/contact-verification` | `{channel, value, password}` → `{data:{channel, value_masked, expires_at, debug_code?}}` |
| `POST /customer/contact-verification/confirm` | `{channel, code}` → يحدّث `users.email/phone` + `*_verified_at`، ويُرجع رسالة عربية |
| `GET /customer/profile` | `UserResource` يضيف `email_verified`, `phone_verified`, `avatar_url` |
| `POST /customer/settings/change-password` | يُبقي جلسة الجهاز الحالي ويُبطل كل ما عداها |
| `GET/PUT /customer/settings` | يقبل `font_size: small\|default\|large\|xlarge` و`theme: light\|dark\|system` |

**عقود جديدة في Flutter:** `ApiException.errors` (Map) يستخدمها النموذج لعرض أخطاء 422 تحت الحقول.

---

## 8. تغييرات قاعدة البيانات

**Migration جديدة:** `backend/database/migrations/2026_11_22_000039_customer_support_verification_hardening.php`

| الجدول | التغيير | الغرض |
|---|---|---|
| `complaints` | `+ vendor_id` (FK → `vendors`, nullOnDelete), `+ preferred_contact`, `+ consent_at`, `+ resolved_at`, `+ resolution` (إن لم تكن موجودة — محمي بـ`hasColumn`) | ربط الشكوى بالتاجر، الموافقة، حل الشكوى |
| `complaint_updates` (جديد) | `id, complaint_id (FK cascade), status, note, actor_type, actor_id, created_at` + فهرس `(complaint_id, created_at)` | خط زمني للشكوى |
| `users` | `email_verified_at`, `phone_verified_at`, `phone` (إن لم تكن موجودة) | التحقق الحقيقي |
| `customer_contact_verifications` | موجود من `000036`؛ يُستخدم الآن (channel, new_value, code_hash, expires_at, attempts, verified_at) مع فهرس `(user_id, channel, verified_at)` | OTP |
| `customer_notifications` | فهارس `(customer_id, read_at, created_at)` و`(customer_id, reference_type, reference_id)` | أداء القائمة والعدّاد |
| `customer_devices` | فهرس `(customer_id, revoked_at)` | إدارة الأجهزة |

**ملاحظات:** لا تغيير على جداول تطبيقات Vendor/Delivery/Admin المشتركة؛ لا حذف أعمدة؛ `down()` يحذف ما أنشأته فقط (with `hasColumn`/`hasTable` guards).

---

## 9. الاختبارات

### 9.1 مكتوبة (Dart)
| الملف | يغطي |
|---|---|
| `test/complaint_controller_test.dart` | رفض النموذج الفارغ بخطأ حقلي (وليس صمتًا)، وصف قصير، إرسال ناجح + تصفير النموذج + إضافة العنصر للقائمة، فشل 422 يُبقي الحقول ورسالة الخادم، تحميل القائمة |
| `test/complaint_screen_widget_test.dart` | بلا Overflow على 320×640، ظهور رسالة تحقق عند الإرسال الفارغ، ظهور رقم التذكرة الحقيقي بعد النجاح |
| `test/design_system_test.dart` | خيارات حجم الخط الأربعة + fallback، تمييز الثيمين، عدم بقاء الأسطح بيضاء في الداكن، Cairo + `#FF6600`، ارتفاع أزرار ≥48 |
| `test/models_test.dart` | تحليل الشكوى/الخط الزمني/المرجع، تسامح الحقول الناقصة، الإشعارات + `markRead`، أعلام التحقق، إعدادات افتراضية آمنة، تسمية المنصّة |
| `test/widget_test.dart` | الحالات الثلاث (تحميل/خطأ/فراغ) في الثيمين + `textScaler 1.3` على 320dp بلا استثناءات |

### 9.2 مكتوبة (PHP)
| الملف | يغطي |
|---|---|
| `tests/Feature/CustomerComplaintFlowApiTest.php` | إنشاء شكوى مع موافقة ومرفق داخلي، رفض مرفق خارجي، ظهور الخط الزمني، منع قراءة شكوى مستخدم آخر (404)، تحديث الحالة من الإدارة يولّد سجلًا + إشعارًا |
| `tests/Feature/CustomerContactVerificationApiTest.php` | طلب رمز بريد (بإشعار مُزيّف)، رمز خاطئ، رمز منتهي، تغيير البريد فعليًا بعد التأكيد، طلب رمز جوال، رفض كلمة المرور الخاطئة |
| `tests/Feature/CustomerSupportApiTest.php` (معدّل) | الإشعارات: الفلترة، التعليم، الحذف، ملكية |
| `tests/Feature/CustomerAccountApiTest.php` (معدّل) | إعدادات/جلسات/كلمة مرور |

### 9.3 أوامر التحقق المطلوب تشغيلها على جهاز به Toolchain
```bash
cd backend && cp .env.example .env && composer install && php artisan key:generate
php artisan migrate:fresh --seed
php artisan route:list --path=customer
php artisan test --filter=Customer
```
```bash
cd flutter/Customer && flutter pub get
flutter analyze
flutter test
```

---

## 10. ما تبقّى (بشفافية، مرتّب بالأولوية)

### 10.1 الوضع الداكن — شاشات ما زالت بألوان ثابتة (15)
عدد المراجع اللونية الثابتة لكل ملف (كلما قلّ، سهل التحويل):

| الشاشة | عدد الألوان الثابتة | ملاحظة |
|---|---|---|
| `features/services/screens/service_details_screen.dart` | 57 | الأكبر |
| `features/services/screens/service_request_tracking_screen.dart` | 54 | |
| `features/orders/screens/checkout_screen.dart` | 51 | حساس (الدفع) |
| `features/product_details/screens/product_details_screen.dart` | 46 | يحتوي عارض 3D |
| `features/services/screens/request_service_screen.dart` | 45 | نموذج متعدد الحقول |
| `features/search/screens/search_screen.dart` | 44 | |
| `features/orders/screens/order_tracking_screen.dart` | 44 | |
| `features/chat/screens/chat_screen.dart` | 42 | |
| `features/reviews/screens/reviews_screen.dart` | 32 | |
| `features/orders/screens/my_orders_screen.dart` | 28 | |
| `features/services/screens/my_service_requests_screen.dart` | 25 | |
| `features/auth/forgot_password/...` | 24 | |
| `features/payment/screens/payment_screen.dart` | 18 | |
| `features/vendor_store/screens/vendor_store_screen.dart` | 18 | |
| `features/chatbot/screens/chatbot_screen.dart` | 16 | |
| `features/auth/reset_password/...`, `login`, `register`, `splash`, `addresses` | 1–16 | |

**الطريقة الجاهزة:** استبدال مباشر بالامتداد الموجود:
`Colors.white → context.appSurface` · `Color(0xFF111111) → context.appTextPrimary` · `Color(0xFF777777)/0xFF9CA3AF → context.appTextSecondary` · `Color(0xFFE5E7EB)/0xFFECEEF2 → context.appBorder` · `0xFFFF6600/0xFFE85D04 → context.appPrimary` · `0xFFF8F9FA/0xFFF5F6F8 → Theme.of(context).scaffoldBackgroundColor` — مع إزالة `const` من العنصر الذي يستقبل اللون.

> لم أقم بهذه الجولة الشاملة لإبقاء التغيير مراجَعًا بلا مُترجم؛ تحويل شاشة نصفَياً (خلفية داكنة + بطاقات بيضاء) أسوأ من إبقائها فاتحة، لذلك حُوِّلت الشاشات بالكامل واحدة واحدة.

### 10.2 الأولويات التالية المقترحة
1. تحويل الشاشات أعلاه (§10.1) بنفس النمط.
2. مراجعة استجابية تشغيلية شاملة على 320/360/375/390/412/480/600/840dp + أفقي + خطوط كبيرة (البنية موجودة في الشاشات المعاد بناؤها فقط).
3. `search_screen`: دعم `arguments` كـ`Map` و`String` معًا والتحقق من `categoryId` الرقمي قبل الإرسال.
4. `checkout`/`payment`: تثبيت أن نجاح الدفع لا يُستنتج إلا من استجابة الخادم/الويب هوك (البنية موجودة؛ يلزم اختبار بوابة حقيقية).
5. الشات: التأكد من جدولة الـpolling وإيقافها عند مغادرة الشاشة (موجود مبدئيًا).
6. الشات بوت: التحقق من أن الردود لا تُخترع أسعارًا/مخزونًا (الخدمة في `python/chatbot_ai` لم تُعدّل في هذه الجلسة).

### 10.3 أشياء لم تُمَس (خارج نطاق الجلسة)
- `python/chatbot_ai` (FastAPI) — لم يُعدّل.
- تطبيقات Vendor / Delivery / Admin — لم تُعدّل.
- `pubspec.yaml` — لم يُضَف اعتماد جديد (كل ما استُخدم موجود).

---

## 11. متطلبات خارجية (لا يمكن استكمالها من الكود)

| المتطلب | الأثر إن غاب |
|---|---|
| `MAIL_*` (SMTP) صالح | رمز تغيير البريد لا يصل (الشاشة ستعرض رسالة الخادم، والخادم يرفض بخطأ واضح) |
| `SMS_DRIVER=http` + `SMS_ENDPOINT`/`SMS_API_KEY` | رمز تغيير الجوال لا يصل (الافتراضي `log` يكتب في السجل فقط) |
| `FIREBASE_*`, `google-services.json`, `GoogleService-Info.plist`, APNs Key | لا إشعارات Push (In-App notifications تعمل) |
| مفاتيح بوابة الدفع + عنوان الويب هوك | لا دفع إلكتروني؛ لا يُعرض خيار غير مفعّل |
| `API_BASE_URL` (HTTPS في الإصدار) | التطبيق يرفض الإقلاع في Release بدون HTTPS |
| بيانات الشركة القانونية (اسم/عنوان/بريد/جهة ترخيص) | صفحات الخصوصية/الشروط ستبقى بلا بيانات رسمية |

---

## 12. خطوات التشغيل

```bash
# 1) Backend
cd backend
composer install
cp .env.example .env
php artisan key:generate
php artisan migrate
php artisan serve --host=0.0.0.0 --port=8000

# 2) Chatbot (اختياري)
cd ../python/chatbot_ai && pip install -r requirements.txt && uvicorn app:app --host 0.0.0.0 --port 8010

# 3) Flutter
cd ../../flutter/Customer
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

**تحقق يدوي سريع بعد التشغيل:**
1. أنشئ شكوى بدون عنوان → يجب أن تظهر رسالة حقل + SnackBar (لا صمت).
2. أرسل شكوى صحيحة → يظهر رقم تذكرة، وافتح التفاصيل → الخط الزمني.
3. غيّر البريد → يجب أن يصل رمز فعلي (أو رسالة صريحة بعدم الإرسال).
4. بدّل الثيم إلى الداكن → الشاشات المحوّلة §3.5 تتغيّر بالكامل وتبقى بعد إعادة التشغيل.
5. بدّل حجم الخط إلى «كبير جدًا» → لا تقطيع في الكتابة العربية.
6. سجّل الخروج من «الأجهزة الأخرى» → تبقى جلستك الحالية فقط في قائمة الجلسات.

---

## 13. مصفوفة القبول (مختصرة)

| # | السيناريو | حالة الكود | يحتاج تشغيلًا |
|---|---|---|---|
| 1 | تسجيل/دخول/تحقق جلسة | ✅ | نعم |
| 2 | تصفح الهوم (ضيف/مسجّل) | ✅ | نعم |
| 3 | تصنيفات + بحث من الخادم | ✅ | نعم |
| 4 | تفاصيل منتج/خدمة | 🟡 موجودة، ألوان ثابتة | نعم |
| 5 | سلة: كميات/خصم/إجمالي من الخادم | ✅ | نعم |
| 6 | Checkout + دفع | 🟡 موجودة، تحتاج بوابة | نعم |
| 7 | طلباتي/تتبع الطلب | 🟡 موجودة | نعم |
| 8 | طلب خدمة/تتبعها | 🟡 موجودة | نعم |
| 9 | المفضلة (إضافة/إزالة) | ✅ | نعم |
| 10 | العناوين | 🟡 موجودة | نعم |
| 11 | التقييمات (أهلية من طلب مُسلَّم/خدمة مكتملة) | 🟡 موجودة | نعم |
| 12 | الشات (خيوط/رسائل/غير مقروء) | 🟡 موجودة | نعم |
| 13 | الشات بوت | 🟡 موجودة | نعم |
| 14 | الشكاوى: إرسال/تفاصيل/خط زمني | ✅ | نعم |
| 15 | الإشعارات + FCM | ✅ (يحتاج مفاتيح) | نعم |
| 16 | تغيير البريد/الجوال OTP | ✅ (يحتاج بريد/SMS) | نعم |
| 17 | الإعدادات: ثيم/خط/لغة | ✅ | نعم |
| 18 | الجلسات: خروج جزئي/كلي | ✅ | نعم |
| 19 | الملف الشخصي + عدّادات | ✅ | نعم |
| 20 | خصوصية/شروط (بدون اختلاق) | ✅ (بيانات الشركة ناقصة) | نعم |

**الخلاصة الصادقة:** الإصلاحات الحرجة الست الأولى جاهزة في الكود، والشاشات التجارية الأساسية (الرئيسية/التصنيفات/المفضلة/السلة/الشكاوى/الإشعارات/الحساب) أصبحت متسقة بنيويًا وبصريًا. المتبقي الأساسي هو: تعميم التوكنات على 15 شاشة، والتحقق التشغيلي الكامل الذي لا يمكن إجراؤه في هذه البيئة لعدم توفر Flutter/PHP.
