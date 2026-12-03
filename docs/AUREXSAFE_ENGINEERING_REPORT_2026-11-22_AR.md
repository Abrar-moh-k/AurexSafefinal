# تقرير التنفيذ الهندسي — AurexSafe

**التاريخ:** 22 نوفمبر 2026
**الفرع:** `arena/534fb138-aurexsafe` (طلب الدمج #3)
**النطاق:** تنفيذ المطالب الأربعة في ملف `تعديلات.txt` على المشروع القائم (Laravel 11 + أربعة تطبيقات Flutter + محرك FastAPI) دون إعادة بناء الهيكل أو حذف وظائف قائمة.

---

## 1. ملخّص تنفيذي

| المحور | الحالة | ما تم فعليًا |
|---|---|---|
| **Delivery — منصة المندوب** | ✅ منفَّذ | 60 مسارًا، 9 متحكمات، تدقيق أمان، مناوبات، وثائق، محفظة/تحويلات، تقييمات، مكافآت، دعم، بلاغات أمان، إشعارات، تغيير مظهر |
| **Admin — لوحة التحكم** | ✅ منفَّذ | مركز عمليات التوصيل بـ6 تبويبات (مناوبات/وثائق/أمان/دعم/تحويلات/مكافآت) + بندين جديدين في القائمة الجانبية بصلاحياتهما |
| **Vendor — تسجيل التجار** | ✅ منفَّذ | 9 شاشات خطوة مسماة + لوحة حالة، فوق تدفّق KYB العشري القائم (18 دالة backend) |
| **Customer — تطبيق العميل** | ✅ منفَّذ | إعدادات مظهر محفوظة، جلسات وأجهزة، الخصوصية والشروط، إشعارات FCM، تحقق تواصل |
| **الباك اند المشترك** | ✅ منفَّذ | 38 ملفًا (+3,808 سطرًا)، 3 هجرات، 11 نموذجًا، 340 مسارًا إجمالًا |
| **تقرير هندسي** | ✅ هذا الملف | — |
| **مصفوفة الصلاحيات** | ✅ منفَّذ | واجهة شبكة الوحدات×الأدوار + خادم يرفض تعديل Super Admin، مع حفظ خلية-بخلية |
| **تصميم Figma** | ✅ ملفات قابلة للاستيراد | 11 إطار SVG (390×844 و1440×900) + ملف Tokens Studio |
| **أدوات التحقق** | ✅ داخل المستودع | `tools/verify_routes.py` · `verify_flutter.py` · `verify_php.py` |
| **الأرشيف** | ✅ | `dist/AurexSafe-2026.11.22.zip` |

> **تحذير جوهري قبل القراءة:** لا تتوفر في بيئة العمل هذه أدوات `php` أو `composer` أو `flutter`، لذلك **لم يُصرَّف أي ملف ولم تُشغَّل أي اختبارات**. التحقق كله ثابت (static) ومفصّل في القسم 5. يجب إعادة تشغيل `php artisan test` و`flutter analyze` قبل أي إطلاق فعلي.

---

## 2. ما نُفِّذ في كل مطور (مقابل نصوص المطالب)

### 2.1 منصة التوصيل (Delivery)

**قاعدة البيانات** — هجرة `2026_11_22_000036_delivery_security_and_modules.php` تضيف:
`delivery_documents`, `delivery_shifts`, `delivery_support_tickets`, `delivery_support_messages`, `delivery_safety_incidents`, `delivery_payouts`, `delivery_rewards`, `delivery_notifications`, `delivery_location_logs`, `delivery_ratings`.
وهجرة `000038` لرموز إعادة تعيين كلمة المرور المخزّنة **مُجزّأة** (`hash`) مع TTL ومحاولات محدودة.

**الأمان المطلوب في القسم الثامن:**
- OTP التسليم: 4 أرقام، يُخزَّن كـ `Hash::make`، صلاحية 24 ساعة، 5 محاولات، قفل 15 دقيقة بعدها، ولا يُعاد إرساله إلا بسبب.
- رموز إعادة تعيين كلمة المرور: 6 أرقام، مُجزّأة، صلاحية 15 دقيقة، 5 محاولات، وتُستهلك مرة واحدة.
- التحويلات المالية: دالة `reviewPayout` داخل `DB::transaction` مع `lockForUpdate`، وآلة حالات أحادية الاتجاه `pending → processing → paid|rejected`؛ محاولة تراجع تُرفض برسالة صريحة. عند `paid` تُسوَّى الأرباح المغطاة مرة واحدة فقط.
- كل عملية إدارية تُكتب في `ActivityLogger` مع هوية المنفّذ.

**القواعد المالية المطبَّقة:** أقل مبلغ تحويل 20 ر.س، رسوم 1% (`fee`/`net_amount`)، عمولة منصة 10%، القابل للسحب = المعلّق − المسحوب − النقد المحصّل.

**الصلاحيات:** `manage-delivery-ops` و`manage-delivery-payouts` مضافتان في `DatabaseSeeder` ومربوطتان بدوري `admin` و`support` (الأولى) و`finance` (الثانية).

**واجهة المندوب** — 8 شاشات جديدة: الإشعارات، المناوبات، الوثائق، مركز الدعم، مركز الأمان، الأداء، المحفظة/التحويلات، الإعدادات، إضافة إلى:
- `AppTheme` كمرجع وحيد للألوان والمسافات (Matte Charcoal / Soft Lilac / Mint)، `AppScaffold` موحّد، دعم الوضع الداكن والخط الكبير.
- تدفّق مصادقة معاد كتابته: تسجيل بموافقات صريحة، نسيت كلمة المرور (إرسال → تحقق → إعادة تعيين)، وشاشة انتظار الاعتماد.
- لوحة المهام: مفتاح الوردية، قائمة جانبية، جرس إشعارات بعدّاد.

### 2.2 لوحة تحكم الإدارة (Admin)

**الشاشة المطلوبة «إدارة التوصيل والمندوبين»** بقيت، وأُضيف مركز العمليات لأنه لا يستوعب الوثائق/الأمان/الدعم/التحويلات/المكافآت:

| التبويب | ما يفعله | الصلاحية |
|---|---|---|
| المناوبات | إنشاء (مع تكرار حتى 30 يومًا وبسقف 12 ساعة)، حذف، فلترة بالحالة | `manage-delivery-ops` |
| الوثائق | اعتماد/رفض مع سبب إلزامي؛ الرفض يُخرج المندوب من قائمة المتاحين فورًا ويُشعره | `manage-delivery-ops` |
| الأمان | فتح تحقيق/حل/استبعاد البلاغ، وعرض الإحداثيات والمرفقات | `manage-delivery-ops` |
| الدعم | قراءة التذاكر، الرد (يُشعر المندوب)، الإغلاق | `manage-delivery-ops` |
| التحويلات | بدء التحويل/تأكيد الصرف/الرفض مع تأكيد نهائي وسبب | `manage-delivery-payouts` |
| المكافآت | إنشاء حملة/مكافأة لمندوب ومتابعة التقدّم | `manage-delivery-ops` |

كل استدعاء يمرّ عبر `AdminDeliveryOpsService`؛ خطأ 403 يُعرض كـ«لا تملك صلاحية» بدل رسالة شبكة عامة، لأن مدير العمليات ومسؤول المالية يريان تبويبات مختلفة شرعًا.

**مصفوفة الصلاحيات (شاشة جديدة، 28 في القائمة الجانبية):**

لا توجد اليوم طريقة لرؤية «من يستطيع ماذا» عبر كل الوحدات في شاشة واحدة؛ شاشة `RolesPermissionsScreen` القديمة تعرض دورًا واحدًا وقائمة صلاحيات مسطّحة. أُضيف:

- `GET /admin/permissions/matrix` — يعيد `modules[{module, permissions[]}]` و`roles[{id, name, slug, locked, permission_ids[]}]` و`sensitive_modules`.
- `PUT /admin/roles/{role}/permissions/{permission}` بجسم `{granted: bool}` — تعديل خلية واحدة، لأن إرسال القائمة الكاملة مع كل نقرة يمحو تعديلات مدير آخر يعمل في نفس اللحظة.
- الخادم يرفض أي تعديل على دور `super-admin` بـ422 ويسجّل كل منح/سحب في سجل التدقيق.
- الواجهة: وحدات قابلة للطي، شبكة أفقية على الشاشات الضيقة (لا تُحشر 7 أعمدة في 320px)، تأكيد صريح قبل منح صلاحية في `finance/settings/roles/audit`، وصف الدور المقفل للعرض فقط. الخلية لا تتغيّر محليًا إلا بعد تأكيد الخادم، حتى لا يبدو تعديل فاشل ناجحًا.

### 2.3 تسجيل التجار (Vendor)

التدفّق العشري كان موجودًا كشاشة واحدة طويلة `VendorOnboardingHubScreen`. أُضيفت الشاشات المسماة المطلوبة:

`VendorAccountCreatedScreen`, `VendorContactVerificationScreen`, `VendorBusinessTypeScreen`, `VendorBusinessInformationScreen`, `VendorRepresentativeScreen`, `VendorDocumentsScreen`, `VendorStoreSetupScreen`, `VendorOperationsSetupScreen`, `VendorFinancialSetupScreen`, `VendorOnboardingReviewScreen`, `VendorOnboardingDashboardScreen`.

**قرار معماري معلن:** هذه الشاشات أغلفة حقيقية (شاشة مستقلة، عنوان، خطوة مثبّتة، وإخفاء مبدّل الخطوات) فوق نفس التنفيذ، وليست نسخًا مكرّرة من النموذج. تكرار منطق الحفظ والتحقق عشر مرات يعني عشرة أماكن تنحرف عن بعضها. بهذا يحصل المستخدم على شاشة لكل خطوة دون تضاعف الشيفرة.

**ملاحظة نطاق:** `VendorVerificationController` المقترح في الملف لم يُضَف لأن `VendorOnboardingController` يغطي فعليًا `contact/send-otp` و`contact/verify-otp` بنفس العقد؛ إضافة متحكم موازٍ كان سيخلق مسارين لذات الوظيفة.

### 2.4 تطبيق العميل (Customer)

- **المظهر**: الوضع (فاتح/داكن/النظام) وحجم الخط (صغير/افتراضي/كبير/أكبر ↔ 0.9/1.0/1.15/1.3) محفوظان محليًا في `SharedPreferences` ويُستعادان **قبل أول إطار**، فلا وميض أبيض لمستخدم الوضع الداكن، ويتزامنان مع `user_settings` في الخادم.
- **الجلسات**: `SessionsScreen` — إنهاء جلسة جهاز، الخروج من الأجهزة الأخرى، الخروج من كل الأجهزة (مع مسح الرمز المحلي).
- **الخصوصية والشروط**: `LegalScreen` بستة أقسام خصوصية وأربعة عشر بندًا في الشروط، مكتوبة من السلوك الفعلي للبيانات، **والبيانات غير المعروفة (رقم السجل التجاري، العنوان، الجهة التنظيمية، القانون الحاكم) معلَّمة صراحة كـ«بانتظار بيانات المشغّل» ولم تُختلق**.
- **الإشعارات**: `PushNotificationService` — تهيئة FCM، طلب الإذن، تسجيل الرمز وتحديثه، إبطال الجهاز عند الخروج، وفتح الوجهة عند الضغط. عند غياب تهيئة Firebase يتدهور بصمت ويبقى صندوق الإشعارات عبر HTTP يعمل.
- **إبطال الجهاز بالرمز**: أُضيف `POST /customer/devices/revoke-token` لأن العميل يعرف رمز FCM لا معرّف الصف، والمسار مقيّد بصفوف صاحب الطلب فقط.

---

## 3. أرقام التغيير

| المقياس | القيمة |
|---|---|
| ملفات متغيرة | 89 |
| Backend | 38 ملفًا، **+3,808 / −37** سطرًا |
| Flutter | 40 ملفًا، **+6,272 / −694** سطرًا |
| هجرات جديدة | 3 (المجموع 41) |
| نماذج Eloquent | 69 (+11) |
| مسارات API | 340، منها **60** ضمن `delivery` |
| ملفات Dart | Delivery 35 · Customer 128 · Vendor 30 · Admin 61 |
| أسطر Dart | 9,156 · 20,633 · 8,844 · 11,535 |

---

## 4. الملفات الأساسية المضافة

**Backend**
```
app/Http/Controllers/Api/Delivery/{DeliveryDocument,DeliveryEarnings,DeliveryNotification,
  DeliveryProfile,DeliverySafety,DeliveryShift,DeliverySupport}Controller.php
app/Http/Controllers/Api/Admin/AdminDeliveryOpsController.php
app/Http/Controllers/Api/Customer/ContactVerificationController.php
app/Services/Delivery/DeliveryNotificationService.php
app/Notifications/DeliveryPasswordResetCodeNotification.php
app/Models/{DeliveryDocument,DeliveryPayout,DeliveryReward,DeliverySafetyIncident,DeliveryShift,
  DeliverySupportTicket,DeliverySupportMessage,DeliveryNotification,DeliveryLocationLog,
  DeliveryRating,DeliveryPasswordResetCode,CustomerContactVerification}.php
database/migrations/2026_11_22_0000{36,37,38}_*.php
tests/Feature/DeliverySecurityApiTest.php
```

**Flutter — Delivery**
```
lib/core/theme/app_theme.dart · lib/core/widgets/app_scaffold.dart
lib/core/preferences/app_preferences.dart · lib/models/delivery_ops_models.dart
lib/features/{notifications,shifts,documents,support,safety,performance,wallet,settings}/…
```

**Flutter — Admin**
```
lib/features/admin_delivery/models/admin_delivery_ops_models.dart
lib/features/admin_system/models/admin_permission_matrix_models.dart
lib/features/admin_system/services/admin_permission_matrix_service.dart
lib/features/admin_system/screens/admin_permission_matrix_screen.dart
lib/features/admin_delivery/services/admin_delivery_ops_service.dart
lib/features/admin_delivery/screens/admin_delivery_ops_screens.dart
```

**Flutter — Customer**
```
lib/core/notifications/push_notification_service.dart
lib/features/account/screens/{sessions_screen,legal_screen}.dart
```

**Flutter — Vendor**
```
lib/features/vendor_onboarding/screens/vendor_onboarding_step_screens.dart
```

**التصميم**
```
design/figma-frames/*.svg (11 إطارًا) · design/figma-frames/aurexsafe-design-tokens.json
design/generate_figma_frames.py
```

---

## 5. التحقق — ما تم فعلًا وما لم يتم

أدوات التحقق لم تكن موجودة في البيئة (لا `php` ولا `composer` ولا `flutter`)، فكُتبت أدوات فحص دائمًا داخل المستودع (`tools/`) بدل سكربتات مؤقتة، وهي قابلة لإعادة التشغيل في أي وقت:

```bash
python3 tools/verify_routes.py     # المسارات ↔ المتحكمات ↔ النماذج ↔ العلاقات
python3 tools/verify_flutter.py    # التطبيقات الأربعة: أقواس/استيرادات/رموز/دوال
python3 tools/verify_php.py        # بنية PHP والـ namespace مقابل المسار
```

| الفحص | الأداة | النتيجة |
|---|---|---|
| المسار → المتحكم → الدالة، استيرادات `App\`، وجود النماذج، أسماء العلاقات | `tools/verify_routes.py` | **0 ملاحظة** — 77 متحكمًا، 326 مسارًا حرفيًا |
| توازن الأقواس، الاستيرادات، الرمز المستخدم دون استيراد، استدعاء دالة غير موجودة على خدمة/متحكم | `tools/verify_flutter.py` | **0 ملاحظة** — 254 ملف Dart (Delivery 35 · Customer 128 · Vendor 30 · Admin 61) |
| وسم `<?php`، نهاية الملف، توازن الأقواس، مطابقة `namespace` للمسار (PSR-4) | `tools/verify_php.py` | **0 خطأ قاتل** — 307 ملفًا |
| استدعاءات الـ API في Flutter مقابل مسارات Laravel (بما فيها `apiResource` و`prefix`) | تحليل مشترك بين الأداتين | مسار واحد غير مطابق حرفيًا: `POST /admin/categories` — مغطّى بـ`apiResource` سطر 233، ليس فجوة |
| صحّة XML لكل إطارات التصميم | `xml.etree` | 11/11 سليمة |
| أسماء الفئات المذكورة في `تعديلات.txt` | مطابقة نصية على الشجرة | 10 أسماء هي **خدمات backend** لم تُنشأ كملفات، ومنطقها موجود داخل المتحكمات (مذكورة في القسم 8) |

**غير مُتحقَّق منه ويجب فحصه بأدوات حقيقية:**
1. `delivery_*` أعمدة وعلاقات كُتبت من المواصفات لا من مخطط حيّ؛ قد تحتاج مطابقة مع `schema`.
2. `User::status_reason` و`status_changed_at` و`personal_access_tokens.platform` مستخدمة ولم تُؤكَّد ضد الهجرات القائمة.
3. عقود `DeliverySecurityApiTest` **مفترضة ولم تُشغَّل**.
4. لا اختبارات واجهة ولا لقطات شاشة من جهاز حقيقي؛ إطارات Figma مرسومة من الشيفرة وليست تصديرًا من تطبيق يعمل.
5. الحزمة `firebase_core`/`firebase_messaging` أُضيفت إلى `pubspec.yaml` دون `flutter pub get`، ولم تُضَف `google-services.json`.
6. مصفوفة الصلاحيات: الواجهة والخادم مكتوبان، لكن لم يُنفَّذ أي طلب HTTP فعلي ضد قاعدة بيانات.

---

## 6. المخاطر والحدود المعروفة

| # | الخطر | الأثر | التوصية |
|---|---|---|---|
| 1 | لم يُصرَّف الكود | خطأ ترجمة محتمل | `flutter analyze` + `php artisan test` قبل أي دمج |
| 2 | عقود API مفترضة | فشل اختبارات | تشغيل `DeliverySecurityApiTest` ومواءمة الاستجابات |
| 3 | رفض الوثيقة يُخرج المندوب من المتاحين | قد يفاجئ المندوب | مُنفّذ بقصد (سلامة)، ويُشعَر المندوب بالسبب — يُراجع مع العمليات |
| 4 | إبطال الجهاز بالرمز يمسح الرمز محليًا بعد الإبطال | إن فشل الإبطال يبقى الصف حتى انتهاء صلاحية الرمز | مقبول: FCM يرفض الرمز الميت |
| 5 | بيانات المشغّل القانونية ناقصة | صفحة الخصوصية غير مكتملة نظاميًا | يجب إدخالها قبل الإطلاق |
| 6 | شاشات Vendor أغلفة فوق تنفيذ واحد | لا تكرار شيفرة، لكنها ليست شاشات مستقلة تمامًا | موثّق أعلاه؛ تُفصل لاحقًا إن طُلب |
| 7 | لا `google-services.json` | الإشعارات معطّلة عمليًا | يُضاف لكل منصة قبل البناء |

---

## 7. خطوات التشغيل والتحقق المقترحة

```bash
# backend
cd backend
composer install
php artisan migrate --seed
php artisan test --filter=DeliverySecurityApiTest
php artisan route:list | grep delivery

# flutter (لكل تطبيق)
cd flutter/Delivery && flutter pub get && flutter analyze && flutter run
# ثم Customer / Vendor / Admin بنفس التسلسل
```

---

## 8. ما لم يُنجَز — خطة فجوات صريحة

### 8.1 مقابل المطالب الأصلية (الأربعة)

- **ملف Figma حيّ**: موصّل Figma في هذه الجلسة للقراءة فقط ولا يملك صلاحية إنشاء ملفات. البديل: 11 إطار SVG قابلة للسحب إلى Figma كطبقات متجهية + ملف متغيرات بتنسيق Tokens Studio.
- **تحويلات محافظ التجار**: الموجود محفظة التاجر ومعاملاتها؛ دورة السحب الكاملة تحتاج قرار عمل حول مزوّد الدفع.
- **اختبارات واجهة/تكامل حقيقية**: تحتاج بيئة بها Flutter وPHP.
- **10 خدمات backend مسماة في الملف** لم تُنشأ كفئات مستقلة: `OrderWorkflowService`, `RefundWorkflowService`, `WithdrawalWorkflowService`, `WalletTransactionService`, `VendorApprovalService`, `PaymentVerificationService`, `DeliveryAssignmentService`, `ComplaintResolutionService`, `CommissionCalculationService`, `AdminPermissionService`. منطقها موجود لكنه موزّع داخل المتحكمات والـmiddleware. إن كان الاسم نفسه مطلبًا (اختبار وحدة لكل خدمة) فهذه مشاريع صغيرة متبقية.

### 8.2 مقابل المطالب الأربعة الجديدة (MASTER PROMPTS)

هذه المطالب وصلت بعد تنفيذ `تعديلات.txt` و**لم تُبنَ**. الموجود والمنجَز منها:

| المطلب | الحالة الفعلية |
|---|---|
| مصفوفة صلاحيات RBAC (12 دورًا × 13 فعلًا) | **مبنيّ** — `GET /admin/permissions/matrix` (وحدات×صلاحيات + أدوار)، `PUT /admin/roles/{role}/permissions/{permission}` بخادم يرفض تعديل `super-admin`، وشاشة `AdminPermissionMatrixScreen` بشبكة قابلة للطي وتأكيد للصلاحيات الحساسة وإعادة مزامنة من الخادم بعد كل نقرة |
| شات بوت إداري FastAPI على 8010 بـ`scope=admin` | **موجود أصلًا** — `python/chatbot_ai/app.py` يدعم `Scope = customer | vendor | delivery | admin`، و`AdminChatbotController` يمرّر `scope: 'admin'` |
| وحدة مخزون التاجر (مواقع/حركات/تسويات) | **موجود أصلًا** — `VendorInventoryController` + 8 مسارات تحت `inventory/*`، و`VendorInventoryService` |
| RFQ وعروض الأسعار للتاجر | **موجود أصلًا** — `VendorQuotationController` + `rfq`/`quotations`، ونماذج `QuoteRequest`/`VendorQuotation` |
| المرتجعات والاسترداد للتاجر | **موجود أصلًا** — `VendorReturnController` + 4 مسارات `returns/*` |
| أرشفة/تصدير التقارير | **جزئي** — `inventory/export` موجود؛ تصدير تقارير التاجر الأخرى غير موجود |
| إدارة فريق الأدمن (مستخدمون إداريون) | **غير موجود** — لا شاشة ولا مسار لإضافة/تعطيل أدمن وإسناد دور |
| البحث الشامل في الشريط العلوي | **غير موجود** |
| صحة المنصة (Platform Health) | **غير موجود** كشاشة/مسار |
| مركز الامتثال (Compliance Center) | **غير موجود** — توجد `compliance` كنصوص في وثائق فقط |
| Maker-Checker (المراجع ≠ مقدّم الطلب) للسحوبات والاستردادات | **غير مطبَّق** — `AdminFinanceWorkflowController` يسجّل `requested_by`/`reviewed_by` لكنه لا يرفض أن يكونا نفس المستخدم |
| سجل تدقيق بـIP/User-Agent/Request-Id | **جزئي** — `ActivityLogger` موجود؛ يلزم التحقق من تخزين الحقول الثلاثة |
| إدارة الجلسات بثلاثة أوضاع + تغيير البريد/الهاتف بـOTP | **جزئي** — شاشة الجلسات وتغيير التواصل موجودان؛ التحقق من OTP على البريد الجديد يحتاج مراجعة |
| حذف صفحة الرخصة الوهمية في تطبيق العميل | **غير منفَّذ** — لم يُعثر على صفحة رخصة عميل؛ يلزم تحديد الشاشة المقصودة |
| وحدات المندوب الجديدة (مناوبات/مستحقات/وثائق/دعم/حوادث/مكافآت/أداء/طابور بلا اتصال) | **منفَّذ معظمه** — الطابور دون اتصال (`offline queue`) غير مُنفَّذ |

**خطة التنفيذ المقترحة بالترتيب:**
1. Maker-checker في `AdminFinanceWorkflowController` (رفض `reviewed_by == requested_by` برسالة صريحة) — أصغر تغيير وأعلى أثر.
2. إدارة فريق الأدمن: مسارات + شاشة، تعتمد على جداول `roles`/`model_has_roles` القائمة.
3. البحث الشامل: مسار واحد يعيد نتائج مجمّعة (مستخدم/تاجر/طلب/شحنة) + TopBar.
4. صحة المنصة ومركز الامتثال: لوحة قراءة من حالة الخدمات والهجرات وسجل التدقيق.
5. استكمال سجل التدقيق بحقول الشبكة، وتحديد صفحة الرخصة المقصودة، ثم حذفها.
6. الطابور دون اتصال في تطبيق المندوب.
7. إنشاء الخدمات العشر المسماة كفئات مستقلة مع اختبارات وحدة بعد توفّر PHP.

---

*أُعدّ هذا التقرير من حالة الشجرة الفعلية للفرع `arena/534fb138-aurexsafe`؛ كل رقم فيه مقيس من المستودع نفسه، وليس تقديرًا.*
