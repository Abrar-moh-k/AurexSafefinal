# دليل التشغيل والتهيئة والاختبار لمنظومة AurexSafe (Windows XAMPP + الشبكة المحلية والمحاكي)

يوضح هذا الدليل خطوات تشغيل جميع مكونات منظومة **AurexSafe** على بيئة **Windows + XAMPP** (وصولًا إلى بيئة الإنتاج) مع حل إشكالية محولات الشبكة الافتراضية **VMware (`VMnet1` / `VMnet8`)** وتغيّر عنوان الـ Wi-Fi عبر DHCP.

---

## 1. تشغيل المنظومة بضغطة واحدة على Windows + XAMPP (الطريقة الموصى بها)

1. افتح **XAMPP Control Panel** وشغّل خدمة **MySQL** فقط (المنفذ `3306`)، وتأكد من وجود قاعدة بيانات باسم `aurexsafe` في `phpMyAdmin`.
2. من نافذة **PowerShell** داخل مجلد المشروع (`C:\xampp\htdocs\AurexSafe_Audit_2026` أو مجلد فك الضغط)، شغّل السكربت التلقائي:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\start_windows_stack.ps1 -MigrateAndSeed
   ```
   يقوم هذا السكربت تلقائيًا بـ:
   - اكتشاف عنوان **Wi-Fi IPv4 الحقيقي** لجهازك (مثل `192.168.8.192`) مع **استبعاد محولات VMware الافتراضية تلقائيًا** (`192.168.84.1` لـ `VMnet1` و`192.168.81.1` لـ `VMnet8`).
   - إنشاء `backend/.env` وتوليد `APP_KEY` ونسخ `python/chatbot_ai/.env` إن لم يكونا موجودين.
   - تنفيذ التهجيرات وبذر البيانات (`--MigrateAndSeed` في المرة الأولى فقط).
   - تشغيل خادم **Laravel API** على جميع الواجهات `0.0.0.0:8000` وخادم **Python FastAPI Chatbot** على `0.0.0.0:8010`.

---

## 2. فهم عناوين الشبكة (`ipconfig`) وربط تطبيقات Flutter بالخادم

بناءً على مخرجات `ipconfig` على جهازك:
- **`192.168.84.1` (`VMware Network Adapter VMnet1`) و`192.168.81.1` (`VMnet8`):** محولات افتراضية معزولة **لا يجوز استخدامها مطلقًا** في `API_BASE_URL`.
- **`192.168.8.192` (`Wireless LAN adapter Wi-Fi`):** هو عنوان الشبكة اللاسلكية الحقيقي لجهازك على الراوتر (`192.168.8.1`)، ويُلاحظ أنه قد يتغير عبر **DHCP** (كان `192.168.8.191` سابقًا ثم أصبح `192.168.8.192`).

لذلك تم تزويد التطبيقات الأربعة (`AppConstants.apiBaseUrl`) بآلية **اكتشاف ذكي حسب المنصة**:
1. **على محاكي أندرويد (`emulator-5554`) — يعمل تلقائيًا بدون أي متغيرات إضافية:**
   يستخدم التطبيق تلقائيًا `http://10.0.2.2:8000/api` (الجسر الداخلي الثابت من محاكي أندرويد إلى جهاز الكمبيوتر المضيف)، فلا يتأثر إطلاقًا بتغيّر عنوان الـ Wi-Fi من `.191` إلى `.192` ولا بمحولات VMware!
2. **على متصفح Chrome أو تطبيق Windows المكتبي — يعمل تلقائيًا بدون أي متغيرات إضافية:**
   يستخدم التطبيق تلقائيًا `http://127.0.0.1:8000/api`.
3. **على هاتف أندرويد حقيقي متصل بنفس شبكة الـ Wi-Fi (`192.168.8.192`):**
   مرّر عنوان الـ Wi-Fi الحالي عبر `LAN_HOST` أو `API_BASE_URL`:
   ```powershell
   flutter run --dart-define=LAN_HOST=192.168.8.192
   ```
   أو:
   ```powershell
   flutter run --dart-define=API_BASE_URL=http://192.168.8.192:8000/api
   ```
   *(ملاحظة: عند الاتصال من هاتف حقيقي عبر Wi-Fi تأكد من السماح للمنفذ `8000` في جدار حماية Windows عبر الأمر مرة واحدة كمسؤول:*  
   `netsh advfirewall firewall add rule name="AurexSafe Laravel 8000" dir=in action=allow protocol=TCP localport=8000` *).*

---

## 3. التهيئة اليدوية للواجهة الخلفية (`backend/`)

```powershell
cd backend
copy .env.example .env
composer install
php artisan key:generate
php artisan migrate --seed
php artisan db:seed --class=CybersecurityProductSeeder
php artisan storage:link
php artisan serve --host=0.0.0.0 --port=8000
```

إعدادات قاعدة بيانات XAMPP الافتراضية المجهزة مسبقًا في `backend/.env.example`:
```env
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=aurexsafe
DB_USERNAME=root
DB_PASSWORD=
CORS_ALLOWED_ORIGINS=*
PYTHON_CHATBOT_URL=http://127.0.0.1:8010
PYTHON_CHATBOT_KEY=change-me-shared-internal-secret
```

---

## 4. تشغيل خدمة المساعد الذكي (`python/chatbot_ai/`)

```powershell
cd python\chatbot_ai
copy .env.example .env
python -m venv .venv
.\.venv\Scripts\activate
pip install -r requirements.txt
python -m unittest test_app -v
uvicorn app:app --host 0.0.0.0 --port 8010
```
- تأكد من تطابق قيمة `PYTHON_SERVICE_KEY` في `python/chatbot_ai/.env` مع `PYTHON_CHATBOT_KEY` في `backend/.env`.
- يعمل المساعد الذكي فورًا عبر المحرك المحلي الحتمي للأدوار الأربعة (`customer`, `vendor`, `admin`, `delivery`). ولتفعيل مزود ذكاء اصطناعي خارجي حي (مثل Google Gemini أو OpenRouter)، ضع مفتاحك في `python/chatbot_ai/.env` (`AI_API_KEY=...` مع `AI_MODEL=gemini-2.5-flash` و`AI_BASE_URL=https://generativelanguage.googleapis.com/v1beta`، أو `https://openrouter.ai/api/v1`).
- في حال إيقاف خادم Python (`8010`)، سيعرض التطبيق رسالة واضحة لعدم توفر الخدمة مع زر **إعادة المحاولة**، وبمجرد إعادة تشغيل الخادم يعود الاتصال تلقائيًا دون الحاجة لإعادة تسجيل الدخول.

---

## 5. تشغيل تطبيقات Flutter الأربعة (`flutter/*`)

### أ) تطبيق العملاء (`Customer` — الهوية البرتقالية العصرية `#FF6600`)
```powershell
cd flutter\Customer
flutter pub get
# على المحاكي emulator-5554:
flutter run -d emulator-5554
# أو على هاتف حقيقي عبر Wi-Fi:
flutter run --dart-define=LAN_HOST=192.168.8.192
```

### ب) تطبيق التجار (`Vendor` — هوية تحليلات الأعمال `#141146` / `#0E3C5F` / `#5B2EFF`)
```powershell
cd flutter\Vendor
flutter pub get
flutter run -d emulator-5554 -t lib/vendor_main.dart
```

### ج) تطبيق الإدارة (`Admin` — هوية مركز التحكم المؤسسي الفاتح `#3259E8` / `#1CC8E8`)
```powershell
cd flutter\Admin
flutter pub get
flutter run -d emulator-5554 -t lib/admin_main.dart
```

### د) تطبيق مندوبي التوصيل (`Delivery` — هوية المناوبة والمسار `#262629` / `#D6CCFA` / `#B6F2CF`)
```powershell
cd flutter\Delivery
flutter pub get
flutter run -d emulator-5554
```

---

## 6. تفعيل بوابة الدفع الإلكتروني في الإنتاج (اختياري)

يدعم النظام الدفع عند الاستلام (`cash_on_delivery`) والتحويل البنكي الموثق بإيصال (`bank_transfer`) بشكل جاهز. لتفعيل بوابة دفع إلكتروني حية (مثل Moyasar):
1. اضبط في `backend/.env`:
   ```env
   PAYMENT_GATEWAY_ENABLED=true
   PAYMENT_GATEWAY_PROVIDER=moyasar
   PAYMENT_GATEWAY_BASE_URL=https://api.moyasar.com/v1
   PAYMENT_GATEWAY_SECRET_KEY=sk_live_...
   PAYMENT_GATEWAY_WEBHOOK_SECRET=whsec_...
   PAYMENT_GATEWAY_CALLBACK_URL=https://api.yourdomain.com/payments/callback
   ```
2. وجّه رابط إشعارات الدفع (Webhook) إلى `POST https://api.yourdomain.com/api/webhooks/payments/moyasar` مع ترويسة التوقيع `X-Webhook-Signature` (`HMAC-SHA256`).
