# ملخص التعديلات في هذه النسخة (مختصر)

**التاريخ:** 2026-11-22 · **الفرع:** `arena/56d33317-aurexsafe` · **الأساس:** `1b5ac1a`

## 1) الإصلاحات الحرجة
1. **الشكاوى:** كان الزر يفشل بصمت (تحقق بلا رسالة). الآن: تحقق حقلي عربي + SnackBar + إبقاء المدخلات + رقم تذكرة حقيقي + صفحة تفاصيل جديدة بخط زمني + تسجيل الحدث في الـBackend.
2. **الإشعارات:** تبويبان (الكل/غير المقروء)، عدّاد من `meta.unread_count`، سحب للحذف بتأكيد، حذف الكل، تحديث عند وصول FCM، وربط آمن بـ`reference_type/reference_id`.
3. **تغيير البريد/الجوال:** OTP حقيقي (رمز 6 أرقام مُهشَّر، 10 دقائق، حد محاولات) عبر بريد أو بوابة SMS، مع شاشة إدخال رمز داخل التطبيق.
4. **الجلسات:** خروج من الجهاز الحالي / الأجهزة الأخرى / الكل، بإبطال من الخادم + تأكيد + حالة فراغ واضحة.
5. **الوضع الداكن:** توكنات لونية مركزية + امتداد `BuildContext`؛ 11 شاشة محوّلة بالكامل (رئيسية، تصنيفات، مفضلة، سلة، شكاوى، إشعارات، حساب، إعدادات، جلسات، قانوني، تنقّل سفلي).
6. **حجم الخط:** 4 مستويات تُطبَّق عالميًا وتتعايش مع مقياس النظام، محفوظة محليًا وعلى الخادم.
7. **صفحة الترخيص الوهمية:** لا وجود لها في التطبيق؛ أُزيلت أي صياغات اعتماد غير موثّقة، والراية التسويقية بلا خصم مُختلق.

## 2) الشاشات المعاد بناؤها
`home_screen`, `catalog_card`, `customer_bottom_navigation`, `categories_screen`, `favorites_screen`, `cart_screen`, `complaint_screen`, `complaint_details_screen` (جديد), `notifications_screen`, `profile_screen`, `settings_screen` (نسخة واحدة قانونية + shim), `sessions_screen`, `legal_screen`.

## 3) الـBackend
- Controllers: `ComplaintController`, `AccountController`, `ContactVerificationController`, `NotificationController`, `AdminComplaintController`.
- Models: `Complaint` (علاقة `updates`)، `ComplaintUpdate` (جديد).
- Notification: `ContactVerificationCodeNotification` + `SmsGateway` (log/http).
- Migration جديدة: `2026_11_22_000039_customer_support_verification_hardening.php` (أعمدة الشكوى، جدول `complaint_updates`، فهارس الإشعارات/الأجهزة، أعمدة تحقق المستخدم).
- Resources: `ComplaintResource`, `UserResource` (أعلام التحقق).
- Requests: `CreateComplaintRequest` (vendor/preferred_contact/consent/مرفق داخلي).
- Tests: `CustomerComplaintFlowApiTest`, `CustomerContactVerificationApiTest` + تحديث اختبارات الحساب والدعم.

## 4) الهوية والتصميم
- الأساسي `#FF6600`، خلفية فاتحة دافئة `#FFF5EE`، سطح `#FAFAFC`، نص `#1A1A24`، خط Cairo فقط في الملفات المعاد بناؤها.
- ارتفاع حقول/أزرار 52، نصف قطر 16، حالات تحميل/خطأ/فراغ موحّدة، استجابة عبر `LayoutBuilder` + `SafeArea` + `TextScaler`.

## 5) الاختبارات المضافة (Dart)
`complaint_controller_test`, `complaint_screen_widget_test`, `design_system_test`, `models_test`, وإعادة كتابة `widget_test`.

> لم تُشغَّل `flutter analyze/test` ولا `php artisan test` داخل بيئة البناء (لا توفر الأدوات)؛ التحقق المنفَّذ ساكن (توازن الأقواس، مطابقة التوقيعات، فحص `grep`).
