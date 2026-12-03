# دليل تشغيل وفحص AurexSafe عبر Visual Studio Code

## نظرة عامة

يتكون AurexSafe من ثلاثة أجزاء مترابطة: **Laravel REST API** في مجلد `backend`، وتطبيق **Flutter Customer App** في مجلد `flutter`، وخدمة **Python FastAPI ChatBot** في مجلد `python/chatbot_ai`. جميع البيانات الديناميكية تمر عبر Laravel API، بينما يتصل Laravel بخدمة Python عند تنفيذ وظائف ChatBot. لا يتضمن الأرشيف النهائي ملفات `.env` أو `vendor` أو قاعدة SQLite أو مجلدات البناء؛ لذلك تُنشأ هذه الملفات محليًا أثناء الإعداد.

## المتطلبات

يُنصح باستخدام PHP 8.3 أو أحدث، Composer 2، وPython 3.11 أو أحدث، وFlutter SDK مستقر متوافق مع Dart المشروع. ثبّت أيضًا Git وVS Code. في VS Code يُنصح بإضافات **Dart-Code Dart** و**Dart-Code Flutter** و**PHP Intelephense** و**Laravel Extra Intellisense** و**Python** و**Pylance** و**EditorConfig**.

| الجزء | المنفذ المقترح | المجلد |
|---|---:|---|
| Laravel API | `8000` | `backend` |
| Python ChatBot | `8010` | `python/chatbot_ai` |
| Flutter | حسب الجهاز أو المحاكي | `flutter` |

## فتح المشروع

افتح جذر مستودع `AurexSafe` في VS Code. افتح ثلاث نوافذ Terminal داخل VS Code، أو استخدم ملفات Workspace منفصلة، بحيث تكون نافذة للـBackend ونافذة لخدمة Python ونافذة لـFlutter.

## إعداد Laravel Backend

نفّذ الأوامر التالية من مجلد المشروع:

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
```

افتح `.env` وتأكد من إعداد SQLite للتجربة المحلية، أو استخدم MySQL حسب بيئتك. عند استخدام SQLite:

```bash
mkdir -p database
touch database/database.sqlite
```

ثم شغّل migrations وبيانات الاختبار:

```bash
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000
```

يصبح عنوان API على جهاز Android Emulator عادةً `http://10.0.2.2:8000/api`. في iOS Simulator استخدم `http://127.0.0.1:8000/api`. أما الهاتف الفعلي فيحتاج إلى عنوان LAN لجهاز التطوير، مع السماح بالمنفذ في الجدار الناري.

## إعداد Python ChatBot

من نافذة Terminal ثانية:

```bash
cd python/chatbot_ai
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
uvicorn app:app --host 0.0.0.0 --port 8010 --reload
```

الوضع الافتراضي الآمن يستخدم fallback محليًا إذا لم تُضبط خدمة LLM. عند استخدام مزود OpenAI-compatible، انسخ الإعدادات المناسبة إلى `.env` الخاص بخدمة Python ولا تضع الأسرار داخل Git أو الأرشيف. يرسل Laravel طلبات ChatBot إلى عنوان الخدمة المحدد في إعدادات Laravel، ويستمر الرد المنظم حتى عند تعذر Python عبر fallback المعلن في المشروع.

## إعداد Flutter

### تشغيل Admin Dashboard Web

لوحة الأدمن لها entrypoint مستقل حتى لا تختلط مع Customer App. بعد تشغيل Laravel API نفّذ:

```bash
cd flutter
flutter pub get
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

للتجربة المحلية يستخدم Seeder حساب الأدمن التالي: `admin@aurexsafe.test` وكلمة المرور `password`. يجب تغيير هذه البيانات فور إعداد بيئة حقيقية، وعدم استخدام حساب Seeder في Production. مسارات الأدمن محمية بـSanctum و`role:admin`، بينما Customer وVendor لا يستطيعان الوصول إليها.

من نافذة Terminal ثالثة:

```bash
cd flutter
flutter pub get
flutter analyze
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

للهاتف الفعلي استبدل `API_BASE_URL` بعنوان جهاز التطوير على الشبكة المحلية. يجب أن يطابق العنوان مسار `/api` في Laravel. لا تستخدم `localhost` داخل Android Emulator لأنه يشير إلى المحاكي نفسه.

## التشغيل من VS Code

للتشغيل السريع اختر مجلد `flutter` كمجلد العمل ثم شغّل ملف `lib/main.dart` من Run and Debug. قبل التشغيل تحقق من اختيار جهاز Flutter الصحيح. لتشغيل Backend استخدم Terminal، أو أضف إعداد PHP/Artisan محليًا حسب نسخة PHP لديك. لتشغيل Python اختر المفسر `.venv/bin/python` من أمر **Python: Select Interpreter** ثم شغّل Uvicorn من Terminal.

إعدادات Debug مقترحة يمكن إضافتها إلى `.vscode/launch.json` المحلي:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "AurexSafe Flutter",
      "request": "launch",
      "type": "dart",
      "program": "flutter/lib/main.dart",
      "args": ["--dart-define=API_BASE_URL=http://10.0.2.2:8000/api"]
    },
    {
      "name": "AurexSafe ChatBot",
      "request": "launch",
      "type": "python",
      "module": "uvicorn",
      "cwd": "${workspaceFolder}/python/chatbot_ai",
      "args": ["app:app", "--host", "0.0.0.0", "--port", "8010"]
    }
  ]
}
```

## فحص Backend

نفّذ من `backend`:

```bash
php artisan migrate:fresh --seed --force
# يتضمن المهاجرات 000018 Finance/Wallet/Disputes و000019 Coupons/Banners
php artisan test
find app routes database tests -name '*.php' -print0 | xargs -0 -n1 php -l
```

يغطي الاختبار الجديد المفضلة، العناوين، قائمة الطلبات، قائمة طلبات الخدمات، الدفع النقدي، تقييم المنتج، وتسجيل جهاز Push، إضافةً إلى الاختبارات السابقة.

## فحص Flutter وPython

في بيئة تحتوي Flutter SDK:

```bash
cd flutter
flutter analyze
flutter test
```

في بيئة المشروع الحالية التي لا تحتوي Flutter SDK، تُستخدم فحوصات Tree-sitter المحلية:

```bash
python3 tools/verify.py
```

تنفّذ هذه الأداة خمس بوابات: تحليل PHP البنيوي، تحليل مشاريع Flutter الأربعة والاستيرادات والخطوط والأصول، مطابقة مسارات API مع Laravel، مطابقة حقول الطلبات مع قواعد التحقق، واختبارات خدمة Python. كل بوابة تفشل إذا لم تفحص أي ملف، لذلك لا يمكن أن تنجح بالخطأ على مجلد فارغ.

وفحص ChatBot:

```bash
cd python/chatbot_ai
python3 -m unittest -v
```

## مسارات الاختبار المهمة

| الوظيفة | المسار |
|---|---|
| المفضلة | `/api/customer/favorites` و`/api/customer/favorites/toggle` |
| العناوين | `/api/customer/addresses` و`/api/customer/addresses/{id}/default` |
| الطلبات | `/api/customer/orders` |
| طلبات الخدمات | `/api/customer/service-requests` |
| التقييمات العامة | `/api/products/{id}/reviews` و`/api/services/{id}/reviews` |
| تقييم العميل | `/api/customer/reviews` و`/api/customer/reviews/mine` |
| الدفع التأسيسي | `/api/customer/orders/{id}/payments/intent` و`/api/customer/orders/{id}/payment` |
| أجهزة Push | `/api/customer/devices` |

## استكشاف الأخطاء

إذا ظهر `No internet connection` في Flutter، تحقق أولًا من أن Laravel يعمل وأن `API_BASE_URL` صحيح بالنسبة لنوع الجهاز. إذا ظهر خطأ 401، امسح Token المحلي وسجّل دخول العميل من جديد. إذا ظهر خطأ في SQLite، أنشئ `backend/database/database.sqlite` ثم أعد `php artisan migrate:fresh --seed`.

إذا لم يعمل ChatBot، شغّل Uvicorn يدويًا وتحقق من المنفذ وإعداد URL في Laravel. الخدمة مصممة لتقديم fallback منظم، لذلك تعطل Python لا ينبغي أن يكسر واجهة ChatBot بالكامل. إذا فشل `flutter analyze` بسبب عدم توافق SDK، استخدم نسخة Flutter مستقرة حديثة ثم أعد `flutter pub get` قبل الفحص.

## مسارات Admin Dashboard الرئيسية

جميع مسارات لوحة الإدارة تعمل خلف `auth:sanctum` و`role:admin` وmiddleware الصلاحية المناسب. بعد تشغيل Laravel، شغّل Admin Web باستخدام `lib/admin_main.dart`.

| الوحدة | المسارات الأساسية |
|---|---|
| المصادقة والملف الشخصي | `/api/admin/login`، `/api/admin/me`، `/api/admin/profile`، `/api/admin/change-password` |
| المستخدمون والتجار | `/api/admin/users`، `/api/admin/vendors` |
| الكتالوج | `/api/admin/categories`، `/api/admin/products`، `/api/admin/services` |
| الطلبات والخدمات | `/api/admin/orders`، `/api/admin/service-requests` |
| الدعم | `/api/admin/complaints`، `/api/admin/chat` |
| النظام | `/api/admin/notifications`، `/api/admin/reports`، `/api/admin/settings`، `/api/admin/roles`، `/api/admin/activity-logs` |
| Finance | `/api/admin/payments`، `/api/admin/commission-rules`، `/api/admin/commission-entries`، `/api/admin/wallets` |
| Disputes | `/api/admin/disputes`، `/api/admin/disputes/from-complaint/{complaint}` |
| Marketing & Content | `/api/admin/coupons`، `/api/admin/banners` |

## فحص الإصدار النهائي

من مجلد المشروع نفّذ فحوص Flutter الإضافية التالية عند غياب Flutter SDK:

```bash
python3 tools/verify.py
```

في بيئة Flutter كاملة، نفّذ كذلك:

```bash
cd flutter/Admin
flutter pub get
flutter analyze
flutter test
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

## ملاحظات الأمان والتسليم

لا تُرسل ملفات `.env` أو مفاتيح LLM أو Tokens داخل الأرشيف. استخدم `.env.example` كمرجع فقط. لا تُضمّن `vendor` أو `.dart_tool` أو `build` أو `__pycache__` أو قاعدة SQLite في الحزمة النهائية؛ هذه العناصر تُعاد محليًا بالأوامر السابقة.
