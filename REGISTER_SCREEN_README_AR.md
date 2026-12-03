# Customer Register Screen — AurexSafe

تم تنفيذ **Customer Register Screen** الخاصة بتطبيق العميل فقط، مع ربطها الفعلي بـLaravel API وبشاشة Login. عند نجاح التسجيل يعود العميل إلى Login وفق السياسة المعتمدة في المخطط، ثم ينتقل بعد تسجيل الدخول إلى Home.

## API

```http
POST /api/customer/register
Accept: application/json
Content-Type: application/json
```

```json
{
  "name": "Abrar Ali",
  "email": "abrar@gmail.com",
  "phone": "777000000",
  "password": "12345678",
  "password_confirmation": "12345678",
  "terms_accepted": true
}
```

الاستجابة الناجحة `201 Created` لا تقوم بتسجيل الدخول تلقائيًا:

```json
{
  "success": true,
  "message": "Registration successful.",
  "requires_login": true,
  "user": {
    "id": 25,
    "name": "Abrar Ali",
    "email": "abrar@gmail.com",
    "phone": "777000000",
    "role": "customer",
    "status": "active",
    "email_verified_at": null
  }
}
```

تتحقق Laravel من الاسم، البريد الفريد، الهاتف الفريد، كلمة مرور لا تقل عن 8 محارف، تطابق التأكيد، وقبول الشروط. يتم تخزين كلمة المرور عبر cast `hashed` في نموذج User، ولا تُعاد كلمة المرور في الاستجابة.

## ملفات Flutter

```text
flutter/lib/core/routes/app_routes.dart
flutter/lib/features/auth/register/
├── controllers/customer_register_controller.dart
├── models/register_result.dart
├── models/register_state.dart
├── screens/customer_register_screen.dart
├── services/customer_register_service.dart
└── widgets/customer_register_form.dart
```

## التنقل المربوط فعليًا

```text
Splash
  ├── Token valid → Home
  └── Token invalid → Login

Login
  ├── Login success → Home
  ├── Create New Account → Register
  └── Forgot Password → Forgot Password route placeholder

Register
  ├── Create Account success → Login
  ├── Already have an account → Login
  └── Back → Login
```

لا توجد شاشة منفذة معزولة عن تدفقها. المسارات موحدة في `AppRoutes`، وتم تسجيل Register في `MaterialApp.routes`. أما Home وForgot Password فهما placeholders فقط إلى أن يأتي دور تنفيذهما، لكن مساراتهما موجودة حتى لا ينكسر الربط.

## الدمج

انسخ ملفات `flutter/lib/features/auth/register` و`flutter/lib/core/routes/app_routes.dart` إلى مشروع Flutter، ثم استبدل مسار `/register` في `MaterialApp` بـ:

```dart
AppRoutes.register: (_) => const CustomerRegisterScreen(),
```

وتأكد أن Login يستخدم:

```dart
Navigator.of(context).pushNamed(AppRoutes.register);
```

وأن Register يستخدم:

```dart
Navigator.of(context).pushReplacementNamed(AppRoutes.login);
```

أو يرجع إلى Login عبر `pop` عندما تكون الشاشة مفتوحة من Login.

## Test checklist

| الاختبار | النتيجة المتوقعة |
|---|---|
| فتح Register من Login | تظهر شاشة Create Account بالهوية نفسها |
| الحقول فارغة | لا يُرسل طلب وتظهر رسائل التحقق |
| بريد مستخدم | تظهر رسالة البريد موجود مسبقًا من API |
| هاتف مستخدم | تظهر رسالة الهاتف موجود مسبقًا من API |
| كلمة مرور قصيرة | تظهر رسالة الحد الأدنى |
| تأكيد غير مطابق | تظهر رسالة عدم التطابق |
| الشروط غير مقبولة | يمنع الإرسال |
| API loading | يظهر مؤشر تحميل ويُمنع تكرار الطلب |
| تسجيل ناجح | يعود المستخدم إلى Login |
| Login link | يعود المستخدم إلى Login |
| Back | يعود المستخدم إلى Login |
| Login success | ينتقل المستخدم إلى Home |

تم تنفيذ وفحص مسارات الملفات بنيويًا. لا يمكن تشغيل `php artisan` أو `flutter analyze` في بيئة التنفيذ الحالية لعدم توفر PHP وFlutter CLI، لذلك يجب تشغيل أوامر المشروع على جهاز الدمج بعد نسخ الملفات.
