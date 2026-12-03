# حزمة الاستكمال: إصلاح أدوات التحقق وأخطاء عقود API

**التاريخ:** 2026-11-22
**الفرع:** `arena/cfdd4002-aurexsafe`

## الخلاصة

النسخة السابقة كانت تصرّح بأن الفحوص ناجحة، لكن أدوات الفحص نفسها كانت تعمل على مسار غير موجود (`AurexSafe-Flutter/`)، فكانت تفحص **صفر ملف** ثم تطبع `passed`. أُعيد بناء أدوات التحقق لتقفل على المشاريع الأربعة الحقيقية، ورفض النجاح عند عدم فحص أي ملف، وكشفت الأداة الجديدة أخطاء عقد حقيقية في أربع شاشات Vendor وأخطاء خطوط في ثلاثة تطبيقات، وتم إصلاحها.

## 1. الأدوات التي كانت تنجح على مجلد فارغ

| الأداة | المشكلة | الإصلاح |
|---|---|---|
| `tools/parse_split_flutter_projects.py` | `ROOT = .../'AurexSafe-Flutter'` غير موجود، واسم الحزمة مكتوب `backend` بدل `aurexsafe_*`، فطبع `Customer: 0 Dart files` مع كود خروج 0 | يقرأ من `flutter/` عبر `tools/flutter_apps.py`، ويفشل إذا كان عدد الملفات صفراً |
| `tools/check_split_flutter_imports.py` | نفس المسار الخاطئ | حُذف ودمج فحص الاستيرادات داخل الأداة أعلاه |
| `scripts/check_flutter_imports.py` | نسخة مكررة | حُذف، والتحقق موحّد في `tools/` |
| `tools/check_flutter_structure.py` | يفحص توازن الأقواس فقط ويقارن أقواساً داخل النصوص، فيفشل على `padLeft(2, '0')` | حُذف واستُبدل بتحليل Tree-sitter حقيقي |
| `scripts/test-all.ps1` | يستدعي أداة محذوفة، ويشغّل ثلاث تطبيقات فقط، ولا يذكر التطبيقات عند مسار صحيح | يستدعي boابات `tools/` الأربع ثم `flutter pub get/analyze/test` للتطبيقات الأربعة |

**قاعدة جديدة مفروضة في كل أداة:** إذا كان عدد الملفات المفحوصة صفراً، يطبع `FAILED` ويخرج بكود 1.

## 2. بوابات تحقق جديدة

| البوابة | ما تثبته |
|---|---|
| `tools/check_php_syntax.py` | تحليل بنيوي لـ282 ملف PHP في `backend/{app,routes,database,tests,config,bootstrap}` عبر Tree-sitter (لا يغني عن `php -l`) |
| `tools/check_flutter_api_contract.py` | كل مسار API تستدعيه تطبيقات Flutter له مسار فعلي في `routes/api.php`، مع فك `Route::prefix` المتداخل و`apiResource` — 140 مساراً |
| `tools/check_request_payloads.py` | كل جسم طلب JSON من Flutter لا يرسل إلا مفاتيح يتحقق منها Controller الحقيقي — 68 طلباً في التطبيقات الأربعة، مع دعم `FormRequest` وقواعد `items.*` والتحقق من عدم القدرة على إسناد المسار لـController |
| `tools/verify.py` | يشغّل البوابات الخمس (ومنها اختبارات Python) بأمر واحد |

تحقّقت من أن البوابات تفشل فعلاً: أُعيد إدخال الخطأ القديم (`message` بدل `body`) ففشلت البوابة وأشارت إلى الملف والسطر الصحيحين، وكذلك أخطاء مُفتعلة في Admin (`note` بدل `notes`) وDelivery (`available` بدل `is_available`). كما تحقّقت البوابة من أن كل مسار يُمكن إسناده إلى Controller فعلي، وإلا فإنها تفشل بدل أن تتجاهله بصمت.

## 3. أخطاء عقود حقيقية تم إصلاحها

كلها كانت تُنتج **422 دائماً** عند الاستخدام الفعلي، لأن Laravel لا يتحقق من المفاتيح المرسلة:

| الملف | ما كان يرسله Flutter | ما يتحقق منه Laravel | الأثر |
|---|---|---|---|
| `Vendor/.../vendor_communication.dart` | `{'message': text}` | `body` | كل رد على عميل كان يفشل، فلا يستطيع التاجر المحادثة إطلاقاً |
| `Vendor/.../vendor_catalog_service.dart` | `{'visible': bool}` | `status: approved\|hidden` | تعطيل/تفعيل ظهور المنتج لم يعمل قط |
| `Vendor/.../vendor_operations.dart` (تقرير الزيارة) | `report_type/findings_summary/mark_completed` | `technician_name/visit_status/findings/actions_taken/safety_compliance_result` | إصدار تقرير الزيارة الفني كان يفشل دائماً |
| `Vendor/.../vendor_operations.dart` (عرض السعر) | `valid_until/terms_and_conditions/item_name/...` | `delivery_days/validity_days/items[].item_name` | تقديم عرض سعر B2B كان يفشل دائماً |
| `Vendor/.../vendor_operations.dart` (قرار المرتجع ×2) | `vendor_response` | `notes` | قبول/رفض طلب الإرجاع كان يفشل دائماً |
| `Vendor/.../vendor_operations.dart` (فحص المرتجع) | `items[]/condition_status` | `inspection_notes/restock_items/initiate_refund` | إعادة الأصناف للمخزون لم تعمل قط |

أُضيف اختبار انحدار في `backend/tests/Feature/VendorCommunicationApiTest.php` يثبت أن المفتاح الخاطئ يُرفض بـ422 وأن المفتاح الصحيح ينشئ الرسالة.

## 4. أخطاء الخطوط (هوية بصرية)

ثلاثة تطبيقات كانت تستخدم `fontFamily: 'Poppins'` (362 موضعاً في Customer) دون تضمين ملف الخط أو إعلانه:

- **Customer:** أُضيفت `assets/fonts/poppins/` وأُعلنت في `pubspec.yaml` بجانب Cairo.
- **Admin:** لم يكن يعلن أي خط إطلاقاً — أُضيفت Poppins بالأوزان 400/500/600/700.
- **Delivery:** أعلن Poppins في `ThemeData` دون ملف خط — أُضيفت الملفات والإعلان.
- **Vendor:** كان سليماً بالفعل.

النتيجة: لا Fallback إلى Roboto ولا تغيّر في الهوية العربية على أجهزة مختلفة.

## 5. المحادثة المباشرة (فجوة كانت موثقة كغير مكتملة)

أضيف تحديث دوري كل 15 ثانية مع إلغاء صريح عند `dispose`:

- **Customer:** `ChatController.refreshThread()` تحديث صامت لا يدخل حالة `loading/error`، ويوقف نفسه أثناء الإرسال، ويمرّر إلى أحدث رسالة عند وصول رد جديد.
- **Vendor:** `_pollActiveThread()` يحدّث الرسائل فقط عند تغيّر آخر معرّف، مع زر تحديث يدوي في الرأس.
- فشل أي دورة Polling لا يمسح المحادثة المحمّلة، وهو ما يميزه عن WebSocket غير المتوفر في هذه البيئة.

## 6. أمن التطبيق

`flutter/Delivery` كان التطبيق الوحيد بلا حارس HTTPS في Release. أُضيف `AppConstants.validateApiBaseUrl` ورُبط في `ApiClient`، ليطابق Customer وVendor وAdmin.

## 7. تنظيف

- حُذفت 16 أداة لمرة واحدة تشير إلى `/home/ubuntu/...` ولا تعمل في المستودع.
- حُذفت ملفات `.bak` و`.backup` و`.before_*` التي كان Git يتعقبها.
- حُذف `flutter/routes/app_routes.dart` المكرر (نسخة قديمة من `flutter/Customer/lib/core/routes/app_routes.dart` بلا `vendorStore`).
- صُححت المسارات الوهمية في `README.md` و`README_SEPARATED_APPS_AR.md` و`AurexSafe-Separated-Local-Guide-AR.md` و`VSCODE_SETUP_AR.md` و`FINAL_LOCAL_SETUP_AR.md` و`AurexSafe-Complete-Local-Guide-AR.md` و`flutter/README_AR.md` وملفات README الثلاثة للتطبيقات.
- أُضيف `.vscode/launch.json` و`tasks.json` للتطبيقات الأربعة بالمسارات الصحيحة (كان يذكر Delivery ناقصاً ومسارات `AurexSafe-Flutter`).
- أُضيف `scripts/start-delivery.ps1` المفقود.

## 8. نتائج التحقق

```text
PHP files parsed: 282                          PASSED
Customer 125 / Vendor 29 / Admin 55 / Delivery 22 Dart files  PASSED
140 Flutter API paths -> Laravel routes         PASSED
68 Flutter request bodies vs validation         PASSED
  (Customer 22 / Vendor 22 / Admin 17 / Delivery 7)
Python chatbot tests (15)                        OK
```

## 9. ما لم يمكن تشغيله هنا

لا يوجد PHP ولا Flutter SDK في بيئة التنفيذ، لذلك:

- `php artisan test` (58 اختباراً سابقاً + اختبار الانحدار الجديد) يُشغّل على جهازك عبر `scripts/test-all.ps1`.
- `flutter analyze` و`flutter test` للتطبيقات الأربعة يُشغّلان على جهاز فيه Flutter SDK (3.22+ / Dart 3.4+).
- لا يمكن التحقق من بناء APK/IPA أو من سلوك Polling تحت شبكة حقيقية من هذه البيئة.

الفحص البنيوي عبر Tree-sitter يثبت سلامة الصياغة وعقود المفاتيح والمسارات، ولا يثبت نجاح build أصلي.
