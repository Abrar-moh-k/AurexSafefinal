# تطبيقات AurexSafe Flutter

يحتوي هذا المجلد على أربعة مشاريع Flutter مستقلة، جميعها متصلة بـLaravel REST API واحد وقاعدة بيانات واحدة:

```text
flutter/
├── Customer/   تطبيق العميل،       entrypoint: lib/main.dart
├── Vendor/     تطبيق التاجر،       entrypoint: lib/vendor_main.dart
├── Admin/      لوحة الإدارة (Web)، entrypoint: lib/admin_main.dart
└── Delivery/   تطبيق المندوب،      entrypoint: lib/main.dart
```

كل مجلد مشروع مستقل: له `pubspec.yaml` و`lib/` و`assets/` خاصة به، ويمكن فتحه وتشغيله منفردًا في Visual Studio Code.

## Backend المشترك

يبقى Laravel في `../backend`، وخدمة Python AI في `../python/chatbot_ai`. شغّل Laravel على المنفذ 8000 وPython على 8010، ثم شغّل التطبيق المطلوب من مجلده.

```powershell
..\scripts\start-backend.ps1
..\scripts\start-ai.ps1
```

## التشغيل السريع

```bash
cd Customer
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

لوحة الإدارة (Web):

```bash
cd Admin
flutter pub get
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

تطبيق المندوب:

```bash
cd Delivery
flutter pub get
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

استخدم `10.0.2.2` على Android Emulator، و`127.0.0.1` على Chrome وiOS Simulator، وعنوان LAN لجهاز التطوير عند التجربة على هاتف حقيقي.

## الخطوط المدمجة

كل تطبيق يضم عائلتي الخطوط `Cairo` و`Poppins` داخل `assets/fonts/` ويعلنها في `pubspec.yaml`. لا تعتمد التطبيقات على خطوط النظام، لذلك لا يحدث Fallback إلى Roboto أو تغيّر في الهوية البصرية.

## الفحص

من جذر المستودع:

```bash
python3 tools/verify.py
```

تشغّل هذه الأداة فحصاً بنيوياً لـPHP، وتحليلاً لكل ملفات Dart في المشاريع الأربعة، وتحقّقاً من الاستيرادات والأصول والخطوط، ومطابقة مسارات API وحقول الطلبات مع Laravel، واختبارات خدمة Python. عند توفر Flutter SDK نفّذ داخل كل تطبيق:

```bash
flutter pub get
flutter analyze
flutter test
```
