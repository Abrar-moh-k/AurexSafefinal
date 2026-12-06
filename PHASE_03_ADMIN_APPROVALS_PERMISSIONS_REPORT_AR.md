# تقرير المرحلة الثالثة: موافقات الإدارة والتحقق من الوثائق والصلاحيات

- **تاريخ التنفيذ:** 2026-12-06
- **المستودع:** https://github.com/Abrar-moh-k/AurexSafefinal
- **الفرع الأب:** `phase/02-password-reset-sessions`
- **SHA الأب:** `1eee12647ee127d01ec51abc166c2489171c56bf`
- **فرع الإصلاح:** `phase/03-admin-approvals-permissions`
- **Commit SHA لإصلاحات المرحلة:** `12819e0b79911a34910f297a2e6db6a46c23bd3c`
- **Pull Request:** لم يُنشأ بناءً على تعليمات عدم الدمج أو إنشاء PR دون موافقة المستخدم
- **الحالة:** `PARTIAL` مع اختبارات Laravel التشغيلية `BLOCKED`

## نطاق المراجعة

تمت مراجعة اعتماد Vendor وامتثال KYB، حالات الوثائق، مسارات Admin لمراجعة وثائق Vendor وDelivery، مسارات تذاكر دعم المندوبين، صلاحيات RBAC، عزل الوثائق الخاصة، واختبارات عزل PHPUnit في `phpunit.xml`.

## المشكلات المثبتة والسبب الجذري

### 1. اعتماد Vendor قبل مراجعة الوثائق — F-07

كان endpoint اعتماد Vendor يغيّر حالة التاجر إلى `active` ثم يحوّل كل وثائق `pending` إلى `approved` تلقائيًا. هذا يتجاوز مراجعة الإدارة ويجعل إنشاء الوثيقة مساويًا لاعتمادها. كما أن دالة تقييم التقدم كانت مناسبة لتحديد قابلية الإرسال، لكنها لم تكن حارسًا كافيًا لقرار الاعتماد النهائي.

### 2. اتساع صلاحيات وثائق Delivery

كانت مسارات وثائق Delivery وتذاكر دعم المندوبين تستخدم `manage-delivery-ops,manage-orders`. وبسبب منطق Middleware الذي يقبل أي صلاحية من القائمة، كان امتلاك صلاحية الطلبات أو عمليات التوصيل كافيًا للوصول إلى وثائق هوية خاصة. لم يكن هذا أقل صلاحية ممكنة ولا فصلًا مناسبًا بين الوثائق والدعم.

## الإصلاحات المنفذة

### اعتماد Vendor وKYB

- إضافة `approvalBlockers()` إلى `VendorOnboardingRequirementsService`.
- الحارس الجديد يفحص متطلبات التقييم العامة، ويتحقق بشكل مستقل من أن كل وثيقة إلزامية قبل الاعتماد حالتها `approved` وليست `pending` أو `rejected` أو `expired`.
- إرجاع HTTP 422 مع الرمز `approval_requirements_incomplete` وقائمة blockers عند محاولة الاعتماد المبكر.
- إزالة التحويل التلقائي للوثائق المعلقة إلى `approved` من `AdminVendorController`.
- تحديث اختبار دورة KYB ليشمل خطوة مراجعة الإدارة الصريحة لكل وثيقة قبل الاعتماد.

### صلاحيات Admin وعزل Delivery

- إضافة صلاحيتين مستقلتين إلى `AdminPermissionRegistry`:
  - `manage-delivery-documents` للوصول والمراجعة والتنزيل.
  - `manage-delivery-support` لتذاكر دعم المندوبين والردود وتحديث الحالة.
- تحديث الأدوار الافتراضية بحيث لا يحصل دور `support` على صلاحية الوثائق، بينما يحصل على صلاحية دعم المندوبين.
- تقييد مسارات الوثائق الثلاثة في Laravel بالصلاحية المتخصصة.
- تقييد مسارات تذاكر الدعم الثلاثة بالصلاحية المتخصصة.
- الإبقاء على الوثائق في مساحة تخزين خاصة ومسارات تنزيل مصادق عليها؛ لم تتم إضافة روابط عامة أو تجاوز للملكية.

## الملفات التي فُحصت

- `backend/app/Services/VendorOnboardingRequirementsService.php`
- `backend/app/Http/Controllers/Api/Admin/AdminVendorController.php`
- `backend/app/Http/Controllers/Api/Admin/AdminDeliveryOpsController.php`
- `backend/app/Http/Controllers/Api/Delivery/DeliveryDocumentController.php`
- `backend/app/Services/Delivery/DeliveryDocumentService.php`
- `backend/app/Support/AdminPermissionRegistry.php`
- `backend/app/Http/Middleware/EnsureAdminPermission.php`
- `backend/routes/api.php`
- `backend/app/Models/Vendor.php`
- `backend/app/Models/VendorDocument.php`
- `backend/app/Models/DeliveryDocument.php`
- `backend/app/Models/DeliveryDriver.php`
- `backend/phpunit.xml`
- `backend/tests/Feature/VendorOnboardingKybApiTest.php`
- `backend/tests/Feature/DeliveryDocumentPrivacyTest.php`
- `backend/tests/Feature/DeliverySecurityApiTest.php`
- خدمات وشاشات Admin Flutter الخاصة بوثائق Delivery وتذاكر الدعم.

## الملفات المعدلة

- `backend/app/Services/VendorOnboardingRequirementsService.php`
- `backend/app/Http/Controllers/Api/Admin/AdminVendorController.php`
- `backend/app/Support/AdminPermissionRegistry.php`
- `backend/routes/api.php`
- `backend/tests/Feature/VendorOnboardingKybApiTest.php`
- `backend/tests/Feature/Phase3AdminApprovalsPermissionsTest.php`
- `PHASE_03_ADMIN_APPROVALS_PERMISSIONS_REPORT_AR.md`

## الاختبارات والفحوصات

| الاختبار | الأمر أو الطريقة | النتيجة |
|---|---|---|
| سلامة المسافات والتنسيق | `git diff --check` | **PASS** |
| تطابق Registry والمسارات | فحص Python ساكن للصلاحيات الجديدة | **PASS** |
| إزالة الاعتماد التلقائي للوثائق المعلقة | فحص ساكن لـ `AdminVendorController` | **PASS** |
| اختبار منع اعتماد Vendor بوثائق معلقة | `php artisan test --filter Phase3AdminApprovalsPermissionsTest` | **BLOCKED** — PHP وComposer غير متوفرين |
| اختبار عزل صلاحيات Delivery | PHPUnit Feature | **BLOCKED** — PHP وComposer غير متوفرين |
| اختبار دورة KYB بعد إضافة مراجعة الوثائق | PHPUnit Feature | **BLOCKED** — PHP وComposer غير متوفرين |
| اختبار خصوصية الملفات فعليًا | PHPUnit Feature/DeliveryDocumentPrivacyTest | **BLOCKED** — PHP وComposer غير متوفرين |
| اختبار مسارات Flutter Admin | `flutter analyze` و`flutter test` | **BLOCKED** — Flutter/Dart غير متوفرين |
| اختبار تنزيل وثيقة من جهاز أو Emulator | Android/iOS runtime | **NOT RUN** — لا توجد بيئة تشغيل جوال |
| عزل PHPUnit | مراجعة `phpunit.xml` | **STATIC REVIEW** — يستخدم SQLite `:memory:` و`APP_ENV=testing`، دون تشغيل فعلي |

## نتيجة المراجعة

تم تنفيذ الإصلاحات ذات الدليل الساكن، وأضيفت اختبارات مخصصة تمنع Regression في الاعتماد المبكر وتتحقق من فصل صلاحيات وثائق Delivery عن الدعم. لا يمكن تصنيف المرحلة `PASS` لأن اختبارات Laravel وFlutter لم تُشغّل فعليًا في البيئة الحالية.

## المشكلات والمخاطر المتبقية

1. يجب تشغيل PHPUnit في بيئة تحتوي PHP وComposer وSQLite للتأكد من توافق جميع الحقول والـ migrations والـ factories.
2. يجب تشغيل اختبارات Flutter Admin وDelivery بعد تثبيت Flutter/Dart.
3. يجب التحقق من إعادة seed للصلاحيات في تثبيت قائم؛ Registry هو المصدر الجديد، لكن قواعد البيانات الموجودة تحتاج تشغيل seeder أو migration تشغيلية وفق سياسة النشر.
4. ما زالت وثائق Vendor وDelivery تعتمد custom authenticated download endpoints؛ يجب اختبار الرؤوس وسلوك التخزين على إعدادات الإنتاج الفعلية.
5. يجب إجراء اختبار صلاحيات تكاملي بدور مراجع Vendor ودور Delivery Manager ودور Support، وليس super-admin فقط.

## قرار المرحلة

`PARTIAL` — تم إصلاح تجاوز اعتماد Vendor وفصل الصلاحيات الحساسة لوثائق Delivery وتذاكر الدعم، مع إضافة اختبارات مخصصة. تبقى النتيجة التشغيلية محجوبة إلى حين تشغيل PHP/Composer وFlutter/Dart واختبارات runtime الفعلية.
