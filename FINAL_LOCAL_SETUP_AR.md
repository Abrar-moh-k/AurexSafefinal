# AurexSafe — دليل التشغيل والفحص المحلي النهائي

هذا الملف يشرح تشغيل النسخة النهائية من AurexSafe داخل Visual Studio Code. النظام يتكون من **Laravel API موحد** وقاعدة بيانات واحدة، وثلاثة entrypoints في Flutter، وخدمة Python FastAPI داخلية للـAI. لا تتصل تطبيقات Flutter بقاعدة البيانات مباشرة؛ الاتصال يمر عبر Laravel API.

## 1. المتطلبات

ثبّت PHP 8.3 أو أحدث، Composer 2، Python 3.11 أو أحدث، Flutter SDK متوافقًا مع Dart المشروع، Android Studio أو Chrome، وVisual Studio Code. يُنصح بإضافات Flutter وDart وPHP Intelephense وPython وPylance.

افتح جذر المستودع `AurexSafe` في VS Code. الأرشيف النهائي لا يحتوي على `.env` أو `vendor` أو قاعدة SQLite أو مجلدات البناء؛ هذه العناصر تُنشأ محليًا.

## 2. إعداد Laravel Backend

افتح Terminal في VS Code ونفّذ:

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
mkdir -p database
touch database/database.sqlite
php artisan storage:link
php artisan migrate:fresh --seed
```

في Windows PowerShell استخدم:

```powershell
cd backend
composer install
Copy-Item .env.example .env
php artisan key:generate
New-Item -ItemType Directory -Force database | Out-Null
New-Item -ItemType File -Force database/database.sqlite | Out-Null
php artisan storage:link
php artisan migrate:fresh --seed
```

يستخدم الإعداد المحلي SQLite. إذا أردت MySQL، عدّل `backend/.env` فقط، ولا تضع ملف `.env` داخل الأرشيف أو Git. في الإنتاج يجب ضبط `CORS_ALLOWED_ORIGINS` على allowlist حقيقية وعدم استخدام wildcard.

شغّل Laravel في Terminal مستقل:

```bash
cd backend
php artisan serve --host=0.0.0.0 --port=8000
```

عنوان API المحلي هو `http://127.0.0.1:8000/api` للـChrome وiOS Simulator. استخدم `http://10.0.2.2:8000/api` من Android Emulator. استخدم عنوان LAN لجهاز التطوير عند تشغيل الهاتف الفعلي.

## 3. إعداد Python AI ChatBot

افتح Terminal ثانيًا:

```bash
cd python/chatbot_ai
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app:app --host 0.0.0.0 --port 8010 --reload
```

في Windows PowerShell:

```powershell
cd python/chatbot_ai
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
python -m uvicorn app:app --host 0.0.0.0 --port 8010 --reload
```

يجب أن يتطابق `PYTHON_CHATBOT_URL=http://127.0.0.1:8010` في `backend/.env` مع منفذ Uvicorn. يجب أن يتطابق `PYTHON_CHATBOT_KEY` في Laravel مع `PYTHON_SERVICE_KEY` في Python. إذا لم تكن هناك حاجة إلى مزود LLM خارجي، اترك `AI_MOCK_MODE=true` في خدمة Python؛ سيستخدم النظام fallback المنظم. لا تضع مفاتيح LLM في Flutter أو داخل Git.

## 4. إعداد Flutter

افتح Terminal ثالثًا:

```bash
cd flutter
flutter pub get
flutter analyze
```

### Customer App

على Android Emulator:

```bash
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

على Chrome أو iOS Simulator:

```bash
flutter run -t lib/main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

### Vendor App

```bash
flutter run -t lib/vendor_main.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

### Admin Dashboard

```bash
flutter run -d chrome -t lib/admin_main.dart --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

في Release يجب استخدام عنوان HTTPS فقط؛ يحتوي `ApiClient` على حارس يرفض العنوان غير الآمن في Release. عناوين HTTP أعلاه مخصصة للتطوير المحلي.

## 5. التشغيل من سكربتات المشروع

من جذر المشروع في Windows PowerShell:

```powershell
.\scripts\setup.ps1
.\scripts\start-ai.ps1
.\scripts\start-backend.ps1
.\scripts\start-customer.ps1
.\scripts\start-vendor.ps1
.\scripts\start-admin.ps1
```

شغّل كل أمر في Terminal مستقل. سكربت `start-ai.ps1` يستخدم المنفذ 8010، و`start-backend.ps1` يستخدم المنفذ 8000.

## 6. حسابات Seeder المحلية

بعد `php artisan migrate:fresh --seed` توجد حسابات الاختبار الموجودة في Seeder. استخدمها للفحص المحلي فقط، وغيّر كلمات المرور قبل أي استخدام حقيقي. لا تستخدم حسابات Seeder في الإنتاج، ولا تُضمّن كلمات المرور في تطبيق Flutter أو ملفات البيئة العامة.

## 7. الاختبارات

### Laravel وPHP

```bash
cd backend
php artisan test
find app routes database tests -name '*.php' -print0 | xargs -0 -n1 php -l
composer audit --no-interaction
```

### Python AI

```bash
cd python/chatbot_ai
python3 -m unittest -v test_app.py
```

### Flutter

عند توفر Flutter SDK:

```bash
cd flutter
flutter analyze
flutter test
```

عند عدم توفر Flutter SDK، شغّل فحص Dart المحلي من جذر المشروع:

```bash
python3 tools/verify.py
```

## 8. الفحص الأمني السريع

اختبر أن Customer لا يصل إلى Admin أو Vendor APIs، وأن Vendor A لا يقرأ موارد Vendor B، وأن Customer A لا يقرأ طلب Customer B. اختبر أيضًا رفض روابط المرفقات الخارجية، رفض الملفات التنفيذية، منع replay في Vendor withdrawal، رفض Payment idempotency key على Order مختلف، وإرجاع 401 لخدمة Python عند غياب مفتاح الخدمة.

## 9. المشاكل الشائعة

إذا ظهر `No internet connection` في Flutter، تحقق من تشغيل Laravel ومن قيمة `API_BASE_URL` المناسبة للجهاز. لا تستخدم `localhost` داخل Android Emulator؛ استخدم `10.0.2.2`.

إذا ظهر خطأ 401 في ChatBot، تحقق من تطابق `PYTHON_CHATBOT_KEY` في Laravel مع `PYTHON_SERVICE_KEY` في Python. إذا لم تعمل SQLite، أنشئ `backend/database/database.sqlite` ثم نفّذ `php artisan migrate:fresh --seed`.

إذا تعذر تشغيل `flutter analyze`، تحقق من إصدار Flutter وDart ثم نفّذ `flutter clean` و`flutter pub get`. لا يعتبر فحص Tree-sitter بديلًا كاملًا عن `flutter analyze` و`flutter test` عند توفر SDK.

## 10. ملاحظات الإصدار النهائي

النسخة النهائية تحتوي Customer وVendor وAdmin وLaravel وPython AI والتوثيق والاختبارات والإصلاحات الأمنية. لا تحتوي على `.env` أو `vendor` أو SQLite أو `__pycache__` أو logs أو storage أو Git metadata. تبقى بيئة الإنتاج بحاجة إلى private file downloads وmalware scanning وإثبات TLS وCORS وserver hardening وتوفير مجلدات Android/iOS/Web وفحصها قبل الإطلاق التجاري.
