# Customer Login Screen — AurexSafe

تم تنفيذ شاشة تسجيل الدخول الخاصة بتطبيق **AurexSafe Customer** فقط. هذه الشاشة لا تُستخدم في Vendor App أو Admin App، لأن كل تطبيق يملك واجهته وصلاحياته مع بقاء الـBackend موحدًا.

## نطاق الشاشة

تبدأ الشاشة بعد Splash عند عدم وجود Customer token صالح. يستطيع العميل إدخال البريد وكلمة المرور، تفعيل Remember Me، إظهار كلمة المرور أو إخفائها، الانتقال إلى Register أو Forgot Password، ثم الانتقال إلى Home بعد نجاح المصادقة.

تم الالتزام بالهوية المعتمدة: خلفية بيضاء، شعار AurexSafe، خط Poppins، أزرق `#0F4C81`، برتقالي `#F39C12`، نص أساسي `#2C3E50`، وحالات الخطأ باللون `#E74C3C`.

## Flutter files

```text
flutter/lib/features/auth/login/
├── controllers/
│   └── customer_login_controller.dart
├── models/
│   └── login_state.dart
├── screens/
│   └── customer_login_screen.dart
├── services/
│   └── customer_login_service.dart
└── widgets/
    └── customer_login_form.dart
```

تمت إعادة استخدام الملفات المشتركة من مرحلة Splash:

```text
flutter/lib/core/network/api_client.dart
flutter/lib/core/storage/token_storage.dart
flutter/lib/core/constants/app_constants.dart
flutter/lib/features/auth/services/auth_service.dart
```

## API contract

```http
POST /api/customer/login
Accept: application/json
Content-Type: application/json
```

Request body:

```json
{
  "email": "customer@gmail.com",
  "password": "12345678",
  "remember_me": true
}
```

Success response `200`:

```json
{
  "success": true,
  "message": "Login successful.",
  "token": "1|SANCTUM_TOKEN",
  "user": {
    "id": 15,
    "name": "Abrar Ali",
    "email": "abrar@gmail.com",
    "phone": "777000000",
    "role": "customer",
    "status": "active",
    "email_verified_at": null
  },
  "customer": {
    "id": 15,
    "name": "Abrar Ali",
    "email": "abrar@gmail.com",
    "phone": "777000000",
    "role": "customer",
    "status": "active",
    "email_verified_at": null
  }
}
```

تُرجع الحالة `401` عند عدم صحة البريد أو كلمة المرور:

```json
{
  "success": false,
  "message": "Invalid email or password."
}
```

وتُرجع الحالة `403` عندما يكون الحساب غير نشط:

```json
{
  "success": false,
  "message": "Your account has been deactivated.",
  "account_status": "inactive"
}
```

## Navigation

```text
Splash
  └── token invalid أو غير موجود → /login

Login
  ├── login success → /home
  ├── Forgot Password → /forgot-password
  └── Create New Account → /register
```

المساران `/register` و`/forgot-password` موجودان في مثال الدمج كـ placeholders فقط، ولم يتم تنفيذ شاشاتهما احترامًا لقاعدة شاشة واحدة في كل مرحلة.

## دمج شاشة Login

أضف إلى `pubspec.yaml` الاعتماديات الموجودة في `pubspec_additions.yaml`، ثم انسخ الشعار إلى `assets/branding/aurexsafe_logo.png` ونفّذ:

```bash
flutter pub get
```

سجّل الشاشة في `MaterialApp`:

```dart
'/login': (_) => const CustomerLoginScreen(),
```

واستخدم شاشة Home الفعلية لديك بدل placeholder. تأكد من أن `API_BASE_URL` يشير إلى Laravel:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

## Backend changes

تمت إضافة:

```text
POST /api/customer/login
```

مع تقييد المسار على المستخدم ذي `role = customer` وفحص `status = active` قبل إنشاء Sanctum token. بقي المسار العام `/api/auth/login` متاحًا للأدوار المصرّح بها في مراحل Backend اللاحقة، بينما تستخدم شاشة Customer المسار المخصص أعلاه.

## Test checklist

| الاختبار | النتيجة المتوقعة |
|---|---|
| فتح الشاشة | يظهر الشعار والعنوان والحقول وفق الهوية |
| الضغط على Login والحقول فارغة | تظهر رسائل الحقول المطلوبة |
| بريد غير صالح | تظهر رسالة `Please enter a valid email.` |
| كلمة مرور فارغة | تظهر رسالة الحقل المطلوبة |
| بيانات خاطئة | تظهر رسالة `Invalid email or password.` |
| حساب غير نشط | تظهر رسالة تعطيل الحساب |
| طلب قيد التنفيذ | يتغير الزر إلى مؤشر تحميل ويُمنع التكرار |
| دخول ناجح | يُخزّن التوكن في Secure Storage وتفتح Home |
| إظهار/إخفاء كلمة المرور | يتغير وضع الحقل دون فقدان القيمة |
| Remember Me | يُرسل `remember_me` إلى API |
| Forgot Password | ينتقل إلى `/forgot-password` |
| Create New Account | ينتقل إلى `/register` |
| انقطاع الإنترنت | تظهر رسالة اتصال مناسبة من ApiClient |

لا تنتقل هذه المرحلة تلقائيًا إلى تنفيذ Register أو Forgot Password أو Home. الشاشة الحالية جاهزة، ويمكن بدء الشاشة التالية بأمر مستقل.
