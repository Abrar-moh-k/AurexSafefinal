# Customer Reset Password Screen — AurexSafe

تم تنفيذ شاشة **Reset Password** لتطبيق AurexSafe Customer، وربطها بالمسار:

```http
POST /api/customer/reset-password
```

## التدفق الكامل

```text
Login
  ↓
Forgot Password
  ↓
Reset link sent by email
  ↓
Reset Password
  ↓
Login
```

يحتوي رابط البريد على `token` و`email`، ويجب أن يفتح مسار Flutter التالي:

```text
/reset-password?token=...&email=...
```

في مثال الدمج، يتم تمريرهما إلى الشاشة عبر `settings.arguments`:

```dart
Navigator.pushNamed(
  context,
  AppRoutes.resetPassword,
  arguments: {
    'token': token,
    'email': email,
  },
);
```

## Flutter files

```text
flutter/lib/features/auth/reset_password/
├── controllers/customer_reset_password_controller.dart
├── models/reset_password_state.dart
├── screens/customer_reset_password_screen.dart
├── services/customer_reset_password_service.dart
└── widgets/customer_reset_password_form.dart
```

الشاشة تعرض شعار AurexSafe والعنوان والوصف وحقل New Password وحقل Confirm Password مع إظهار وإخفاء كلمة المرور، ثم تعرض نجاح العملية وتعيد العميل إلى Login.

## Laravel API

Request:

```json
{
  "token": "A9X8YZ123",
  "email": "customer@gmail.com",
  "new_password": "NewPassword123",
  "confirm_password": "NewPassword123"
}
```

Success `200`:

```json
{
  "success": true,
  "message": "Password updated successfully.",
  "next_route": "login"
}
```

Invalid أو expired token `422`:

```json
{
  "success": false,
  "message": "The reset link is invalid or has expired."
}
```

يستخدم Laravel Password Broker جدول `password_reset_tokens` للتحقق من الرمز وانتهائه. عند النجاح يتم تحديث كلمة المرور بواسطة cast `hashed`، حذف جميع Sanctum tokens القديمة، وحذف رمز الاستعادة من جدول Laravel. لا يتم إعادة كلمة المرور أو الرمز في الاستجابة.

## البريد الإلكتروني

تمت إضافة `CustomerResetPasswordNotification`، وهي تنشئ رابطًا من:

```env
AUREXSAFE_RESET_URL=aurexsafe://reset-password
```

في الإنتاج يجب استخدام HTTPS أو Universal Link/App Link مناسب للتطبيق بدل scheme تجريبي. يجب أيضًا ضبط SMTP أو مزود البريد في `.env`، وعدم وضع مفاتيح البريد في Flutter.

## التنقل

| الشاشة | الإجراء | الوجهة |
|---|---|---|
| Login | Forgot Password | Forgot Password |
| Forgot Password | Email sent | رابط البريد إلى Reset Password |
| Reset Password | Password updated | Login |
| Reset Password | Invalid/expired token | يبقى في الشاشة ويظهر الخطأ |
| Reset Password | Back | Login |

## Test checklist

| الاختبار | النتيجة المتوقعة |
|---|---|
| فتح الشاشة بدون token | رسالة Reset link token is missing |
| كلمة مرور أقل من 8 محارف | Validation error بدون API |
| كلمتا المرور مختلفتان | Validation error بدون API |
| token منتهي | `422` ورسالة invalid/expired |
| بيانات صحيحة | تحديث كلمة المرور وإظهار Success |
| بعد النجاح | الانتقال إلى Login وإزالة التوكنات القديمة |
| تسجيل الدخول بالكلمة الجديدة | نجاح Customer Login |
| استخدام الرابط مرة ثانية | فشل لأن الرمز استُهلك أو انتهت صلاحيته |
