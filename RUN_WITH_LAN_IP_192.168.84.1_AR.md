# دليل تشغيل AurexSafe باستخدام API_BASE_URL

## العنوان المعتمد

استخدم هذا العنوان في تطبيقات Flutter:

```text
http://192.168.84.1:8000/api
```

يجب أن يكون الكمبيوتر والمحاكي أو الهاتف على نفس الشبكة. إذا تغيّر عنوان الكمبيوتر في Wi-Fi، نفّذ `ipconfig` واستبدل العنوان في أوامر Flutter.

## 1. تشغيل MySQL من XAMPP

افتح XAMPP Control Panel، ثم شغّل:

```text
Apache
MySQL
```

تأكد من إنشاء قاعدة بيانات باسم `aurexsafe` من phpMyAdmin إذا لم تكن موجودة.

## 2. إعداد وتشغيل Laravel Backend

افتح PowerShell الأولى وانسخ الأوامر التالية:

```powershell
cd C:\xampp\htdocs\AurexSafe\backend

if (!(Test-Path .env)) { Copy-Item .env.example .env }

composer install
php artisan key:generate
php artisan config:clear
php artisan migrate --seed
php artisan route:list
php artisan serve --host=0.0.0.0 --port=8000
```

اترك هذه النافذة مفتوحة. يجب أن يظهر:

```text
Server running on [http://0.0.0.0:8000]
```

إذا فشل `composer install` بسبب إصدار PHP، تأكد من استخدام PHP 8.3 قبل الأمر:

```powershell
$env:Path = "C:\php83;" + $env:Path
php -v
composer install
```

إذا كان ملف `.env` موجودًا، تحقق من هذه القيم:

```env
APP_URL=http://192.168.84.1:8000
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=aurexsafe
DB_USERNAME=root
DB_PASSWORD=
PYTHON_CHATBOT_URL=http://127.0.0.1:8010
PYTHON_CHATBOT_KEY=change-this-in-private-env
PYTHON_CHATBOT_TIMEOUT=12
```

بعد تعديل `.env` نفّذ:

```powershell
php artisan config:clear
```

## 3. تشغيل Python Chatbot AI

افتح PowerShell ثانية:

```powershell
cd C:\xampp\htdocs\AurexSafe\python\chatbot_ai

py -3 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt

$env:PYTHON_SERVICE_KEY = "change-this-in-private-env"
$env:AI_MOCK_MODE = "true"
$env:AI_BASE_URL = ""
$env:AI_API_KEY = ""
$env:AI_MODEL = "gpt-5-mini"
$env:AI_TIMEOUT_SECONDS = "12"

uvicorn app:app --host 127.0.0.1 --port 8010
```

اترك النافذة مفتوحة. اختبار الصحة من PowerShell ثالثة:

```powershell
Invoke-RestMethod http://127.0.0.1:8010/health
```

يجب أن تحصل على استجابة ناجحة. الوضع `AI_MOCK_MODE=true` مناسب للاختبار المحلي ولا يحتاج مفتاح نموذج خارجي. عند استخدام نموذج فعلي، ضع المفتاح في Python فقط، ولا تضعه داخل Flutter.

## 4. فتح منفذ Laravel في Windows Firewall عند الحاجة

إذا كان المحاكي أو الهاتف لا يصل إلى `192.168.84.1:8000`، افتح PowerShell بصلاحية Administrator ونفّذ:

```powershell
New-NetFirewallRule -DisplayName "AurexSafe Laravel 8000" -Direction Inbound -Protocol TCP -LocalPort 8000 -Action Allow
```

لا تحتاج إلى فتح منفذ 8010 للهاتف؛ Flutter يتصل بـLaravel، وLaravel يتصل بخدمة Python محليًا.

## 5. تشغيل Customer على Android Emulator

افتح PowerShell ثالثة:

```powershell
cd C:\xampp\htdocs\AurexSafe\flutter\Customer
flutter clean
flutter pub get
flutter devices
flutter run -d emulator-5554 -t lib/main.dart --dart-define=API_BASE_URL=http://192.168.84.1:8000/api
```

إذا كان اسم المحاكي مختلفًا، استخدم الاسم الذي يظهر من `flutter devices` بدل `emulator-5554`.

## 6. تشغيل Vendor على Android Emulator

افتح PowerShell رابعة:

```powershell
cd C:\xampp\htdocs\AurexSafe\flutter\Vendor
flutter clean
flutter pub get
flutter run -d emulator-5554 -t lib/main.dart --dart-define=API_BASE_URL=http://192.168.84.1:8000/api
```

## 7. تشغيل Admin على Android Emulator

افتح PowerShell خامسة:

```powershell
cd C:\xampp\htdocs\AurexSafe\flutter\Admin
flutter clean
flutter pub get
flutter run -d emulator-5554 -t lib/main.dart --dart-define=API_BASE_URL=http://192.168.84.1:8000/api
```

## 8. تشغيل أي تطبيق على Chrome

للتشغيل على Chrome استخدم نفس عنوان LAN المطلوب:

```powershell
cd C:\xampp\htdocs\AurexSafe\flutter\Customer
flutter pub get
flutter run -d chrome -t lib/main.dart --dart-define=API_BASE_URL=http://192.168.84.1:8000/api
```

واستبدل `Customer` بـ`Vendor` أو`Admin` لتشغيل التطبيق الآخر. يمكن استخدام `http://127.0.0.1:8000/api` على نفس الكمبيوتر، لكن هذا ليس العنوان المطلوب للمحاكي أو الهاتف في هذا الدليل.

## 9. اختبار اتصال Backend قبل Flutter

من PowerShell جديدة:

```powershell
Invoke-WebRequest http://192.168.84.1:8000/api/customer/home -UseBasicParsing
```

إذا أعاد JSON أو استجابة HTTP من Laravel، فالاتصال الأساسي يعمل. إذا ظهر Timeout:

```powershell
ipconfig
Test-NetConnection 192.168.84.1 -Port 8000
```

يجب أن تظهر قيمة `TcpTestSucceeded : True`. إذا كانت `False`، تأكد من أن Laravel يعمل بـ`--host=0.0.0.0`، وأن Firewall يسمح بالمنفذ 8000، وأن الجهازين على نفس الشبكة.

## 10. اختبار Chatbot عبر Laravel

بعد تسجيل الدخول من Customer أو Vendor أو Admin، خذ Bearer Token واختبر المسار المناسب. مثال Customer:

```powershell
$token = "ضع_التوكن_هنا"
$headers = @{ Authorization = "Bearer $token" }
$body = @{ message = "أريد منتجًا للأمن والسلامة" } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri http://192.168.84.1:8000/api/customer/chatbot -Headers $headers -ContentType "application/json" -Body $body
```

مثال Vendor:

```powershell
$body = @{ message = "ما حالة طلباتي ومنتجاتي؟" } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri http://192.168.84.1:8000/api/vendor/chatbot -Headers $headers -ContentType "application/json" -Body $body
```

مثال Admin:

```powershell
$body = @{ message = "ما عدد التجار والطلبات؟" } | ConvertTo-Json
Invoke-RestMethod -Method Post -Uri http://192.168.84.1:8000/api/admin/chatbot -Headers $headers -ContentType "application/json" -Body $body
```

النتيجة المتوقعة أن تحتوي على `data.reply` و`data.bot_message` و`data.intent`. يجب ألا تتصل تطبيقات Flutter بخدمة Python مباشرة.

## 11. بيانات الاختبار

بعد تنفيذ Seeder استخدم بيانات الاختبار الموجودة في المشروع. إذا كانت النسخة الحالية تستخدم القيم الافتراضية، فهي عادةً:

```text
Customer: customer@aurexsafe.test / password
Vendor: vendor@aurexsafe.test / password
Admin: admin@aurexsafe.test / password
```

إذا لم تعمل هذه القيم، افتح `backend/database/seeders/DatabaseSeeder.php` واعتمد البريد وكلمة المرور الموجودين فعليًا في Seeder بدل التخمين.

## 12. فحوصات قبل اعتبار التشغيل ناجحًا

نفّذ من جذور المشاريع:

```powershell
cd C:\xampp\htdocs\AurexSafe\backend
php artisan route:list
php artisan migrate:status

cd C:\xampp\htdocs\AurexSafe\flutter\Customer
flutter analyze

cd C:\xampp\htdocs\AurexSafe\flutter\Vendor
flutter analyze

cd C:\xampp\htdocs\AurexSafe\flutter\Admin
flutter analyze
```

يكون الاختبار ناجحًا عندما يعمل Laravel دون Exception، وتظهر خدمة Python استجابة Health، تنجح `flutter analyze` أو لا تحتوي على أخطاء، وتستطيع التطبيقات تسجيل الدخول وقراءة البيانات وإرسال رسالة Chatbot.
