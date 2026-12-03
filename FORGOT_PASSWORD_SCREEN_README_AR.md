# Customer Forgot Password Screen — AurexSafe

تم تنفيذ شاشة **Forgot Password** لتطبيق العميل وربطها فعليًا من Login بالمسار:

```http
POST /api/customer/forgot-password
```

## التدفق

```text
Login
  └── Forgot Password → Forgot Password Screen

Forgot Password
  ├── Email invalid → Validation Error داخل الشاشة
  ├── Request success → رسالة فحص البريد الإلكتروني
  ├── Reset link من البريد → Reset Password Screen في المرحلة التالية
  └── Back to Login → Login
```

تم تسجيل مسار `AppRoutes.resetPassword` كوجهة المرحلة التالية، بينما شاشة Reset Password نفسها لم تُنفذ بعد احترامًا لقاعدة شاشة واحدة في كل مرحلة. في التدفق الحقيقي ينتقل العميل إلى Reset Password من الرابط الموجود داخل البريد، وليس من خلال كشف رمز الاستعادة داخل تطبيق العميل.

## Laravel API

يرسل Flutter:

```json
{
  "email": "customer@gmail.com"
}
```

ويستخدم Laravel Password Broker لإنشاء رمز قصير العمر وتخزينه في جدول `password_reset_tokens` ثم إرسال رسالة reset عبر إعدادات البريد في Laravel. يجب ضبط `MAIL_MAILER` وبيانات SMTP أو مزود البريد في `.env` عند الانتقال من `log` إلى الإرسال الفعلي.

الاستجابة العامة:

```json
{
  "success": true,
  "message": "If an active AurexSafe account exists, reset instructions have been sent to your email."
}
```

تُستخدم رسالة عامة حتى لا يعرف المهاجم ما إذا كان البريد مسجلًا في النظام. هذا يمنع Account Enumeration، بينما تتحقق Laravel داخليًا من وجود Customer فعال قبل إرسال الرابط.

## Flutter files

```text
flutter/lib/features/auth/forgot_password/
├── controllers/customer_forgot_password_controller.dart
├── models/forgot_password_state.dart
├── screens/customer_forgot_password_screen.dart
├── services/customer_forgot_password_service.dart
└── widgets/customer_forgot_password_form.dart
```

## حالات الشاشة

| الحالة | ما يراه العميل |
|---|---|
| Initial | حقل البريد وزر Send Reset Link |
| Validation Error | Email is required أو Invalid email format |
| Loading | مؤشر إرسال وتعطيل الحقل والزر |
| Success | رسالة فحص البريد ومجلد Spam وزر Back to Login |
| API/Network Error | رسالة الخطأ مع بقاء العميل في الشاشة |

## الربط مع بقية الشاشات

المسارات المركزية في:

```text
flutter/lib/core/routes/app_routes.dart
```

وتشمل حاليًا:

```text
Splash → Login
Login → Register
Login → Forgot Password
Forgot Password → Reset Password عبر رابط البريد في المرحلة التالية
Forgot Password → Login
Register → Login
Login → Home بعد نجاح المصادقة
```

## الاختبار

| الاختبار | المتوقع |
|---|---|
| فتح Forgot Password من Login | تظهر الشاشة الفعلية وليس placeholder |
| بريد فارغ | لا يرسل API وتظهر رسالة Email is required |
| صيغة خاطئة | لا يرسل API وتظهر Invalid email format |
| بريد صالح | يظهر Loading ثم رسالة نجاح عامة |
| بريد غير موجود | لا يكشف API أن الحساب غير موجود، وتظهر الرسالة العامة نفسها |
| حساب غير نشط | لا يكشف API حالته وتظهر الرسالة العامة نفسها |
| Back to Login | يعود فعليًا إلى Login |
| رابط البريد | يفتح Reset Password في المرحلة التالية بعد تنفيذها |

لم يتم تنفيذ Reset Password في هذه المرحلة، ولم يتم تغيير أي شاشة Vendor أو Admin.
