# AurexSafe Admin Flutter App

هذا مشروع Flutter مستقل خاص بـ **Admin**. يتصل بنفس Laravel Backend المشترك، لكنه يملك `pubspec.yaml` و`lib/` و`assets/` وملفات إعداد مستقلة عن التطبيقين الآخرين.

## التشغيل

```bash
flutter pub get
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

عنوان Laravel المحلي للـChrome وiOS Simulator هو `http://127.0.0.1:8000/api`. داخل Android Emulator استخدم `http://10.0.2.2:8000/api`. لا تستخدم HTTP عند بناء Release؛ استخدم HTTPS.

## التحقق

```bash
flutter analyze
flutter test
```

## Backend المشترك

شغّل Laravel من `../../backend` على المنفذ 8000، وشغّل Python AI من `../../python/chatbot_ai` على المنفذ 8010 عند الحاجة. لا يتصل هذا التطبيق بقاعدة البيانات مباشرة.

## نطاق التطبيق

لوحة إدارة Flutter Web لإدارة المنصة والصلاحيات والمالية والمحتوى.
