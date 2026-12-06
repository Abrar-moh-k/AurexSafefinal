# تقرير المرحلة الخامسة: التكامل الحقيقي بين Flutter وLaravel

- **تاريخ التنفيذ:** 2026-12-06
- **المستودع:** https://github.com/Abrar-moh-k/AurexSafefinal
- **الفرع الأب:** `phase/04-flutter-sdk-compatibility`
- **SHA الأب:** `fe5ebdf1c5f838ecf63e2086b9762d9fcd6785ee`
- **فرع الإصلاح:** `phase/05-flutter-laravel-integration`
- **Commit الإصلاح:** سيُثبت بعد commit هذه المرحلة
- **Pull Request:** لم يُنشأ
- **قرار المرحلة:** `PARTIAL`

## المشكلة والسبب الجذري

كانت تطبيقات Flutter الأربعة تحتوي على عناوين LAN ثابتة داخل مصدر التطبيق، منها عناوين قديمة مرتبطة بشبكة محلية بعينها. هذا يجعل التطبيق يرسل الطلبات إلى بيئة غير مقصودة بعد تغيير الشبكة، ويصعّب الاختبار على Emulator والجهاز الحقيقي. كما أن الاعتماد على fallback HTTP في Release خطر حتى مع وجود فحص لاحق في `ApiClient`.

## الإصلاح المنفذ

تم توحيد سياسة العنوان في تطبيقات Admin وCustomer وDelivery وVendor. الأولوية الآن لـ `API_BASE_URL` الممرر عند البناء، ثم `LAN_HOST` للاختبار المحلي، ثم fallback محلي معروف: `10.0.2.2` لـ Android Emulator و`127.0.0.1` للويب/سطح المكتب/iOS Simulator في Debug. عند بناء Release دون عنوان API صريح يرفض التطبيق الإعداد بوضوح، كما يرفض `validateApiBaseUrl` أي عنوان غير HTTPS في Release.

لم تتم إضافة مفاتيح أو عناوين إنتاجية أو أسرار إلى المستودع. ما زالت عناوين HTTP محصورة في مسار Debug المحلي، بينما يبقى Android Manifest في Release مضبوطًا على منع cleartext traffic.

## الملفات المعدلة

- `flutter/Admin/lib/core/constants/app_constants.dart`
- `flutter/Customer/lib/core/constants/app_constants.dart`
- `flutter/Delivery/lib/core/constants/app_constants.dart`
- `flutter/Vendor/lib/core/constants/app_constants.dart`
- `PHASE_05_FLUTTER_LARAVEL_INTEGRATION_REPORT_AR.md`

## الفحص الساكن للعقود

تمت مراجعة نقاط إنشاء `ApiClient` في التطبيقات الأربعة، وتبين أنها تمرر العنوان إلى `validateApiBaseUrl`. كما تمت مراجعة وجود معالجة 401 وتنظيف التوكن في العملاء، ومراجعة مسارات Laravel المرجعية في الثوابت والخدمات. لا يمكن اعتبار ذلك اختبار HTTP تكامليًا؛ فهو تحقق ساكن فقط.

## نتائج الاختبارات والفحوصات

| الفحص | النتيجة |
|---|---|
| عدم بقاء عناوين LAN الثابتة القديمة في الثوابت | **PASS** — بقيت فقط تعليقات وثائقية محدثة، والعناوين التنفيذية محلية قابلة للضبط |
| وجود HTTPS guard في التطبيقات الأربعة | **PASS** — فحص ساكن |
| `git diff --check` | **PASS** |
| `flutter pub get` | **BLOCKED** — Flutter/Dart غير مثبتين |
| `flutter analyze` و`flutter test` | **BLOCKED** — لم يتم تشغيلهما |
| اختبار HTTP حقيقي مع Laravel | **NOT RUN** — لا توجد بيئة Laravel/PHP وتشغيل خادم في Sandbox |
| التحقق من نتيجة قاعدة البيانات بعد الطلب | **NOT RUN** — يتطلب MySQL/SQLite وLaravel runtime |
| اختبار 401/403/422/429/500 على جهاز | **NOT RUN** — لا يوجد Emulator أو خادم قابل للتشغيل |

## المخاطر المتبقية

يلزم تشغيل التطبيقات مع `--dart-define=API_BASE_URL` في بيئة HTTPS حقيقية واختبار عقود الاستجابات، خصوصًا رفع الملفات، 422، انتهاء الجلسة، وبيانات القوائم الفارغة. لا يثبت الفحص الساكن وحده أن كل شاشة تعرض بيانات Laravel أو أن كل عملية تغيّر قاعدة البيانات بصورة صحيحة.

## القرار

`PARTIAL` — أزيلت عناوين الاتصال الثابتة غير الآمنة ووُحّدت سياسة Release/Debug، لكن التكامل التشغيلي الكامل محجوب بسبب غياب Flutter وPHP/Composer وخادم Laravel.
