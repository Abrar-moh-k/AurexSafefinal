# AurexSafe V2 — Burgundy Delivery Edition

هذه النسخة تضم Customer وVendor وAdmin وDelivery مع Backend موحد. تمت إعادة إدخال دورة التوصيل وإدارة المندوبين داخل Admin مع الحفاظ على هوية V1 العنابية والذهبية.

## التطبيقات

```text
backend/
flutter/Customer/
flutter/Vendor/
flutter/Admin/
flutter/Delivery/
python/chatbot_ai/
```

## دورة الطلب والتوصيل

```text
Customer: إنشاء الطلب
Vendor: pending → accepted → processing → ready_for_pickup → shipped
Admin: إنشاء/إسناد مهمة التوصيل إلى مندوب نشط
Delivery: assigned → accepted → picking_up → picked_up → out_for_delivery → arrived
Delivery: إدخال OTP → delivered
Backend: مزامنة Order إلى delivered وإنشاء proof وearning وإشعار العميل
```

## حسابات Seeder التجريبية

بعد تشغيل `php artisan migrate:fresh --seed` تكون الحسابات الأساسية عادةً:

```text
Customer: customer@aurexsafe.test / password
Vendor:   vendor@aurexsafe.test   / password
Admin:    admin@aurexsafe.test    / password
Delivery: delivery@aurexsafe.test / password
```

حساب Delivery التجريبي يحتاج أن يكون نشطًا ومرفقًا بسجل DeliveryDriver في Seeder. لا تستخدم هذه البيانات في الإنتاج.

## فحص V2

من Backend:

```powershell
cd C:\xampp\htdocs\AurexSafe-V2-Burgundy-Delivery\backend
composer install
copy .env.example .env
php artisan key:generate
php artisan optimize:clear
php artisan migrate:fresh --seed
php artisan route:list --path=delivery
php artisan route:list --path=admin
php artisan test
php artisan serve --host=0.0.0.0 --port=8000
```

من كل تطبيق Flutter نفذ:

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
```

ثم شغل التطبيقات الأربعة بعنوان المحاكي:

```powershell
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

اختبر الدورة بهذا الترتيب: Customer ينشئ الطلب، Vendor ينقله إلى `accepted` ثم `processing` ثم `ready_for_pickup`، Admin يفتح إدارة التوصيل ويسند المهمة إلى مندوب نشط، Delivery ينفذ الحالات حتى `arrived`، ثم يقرأ العميل OTP من الإشعارات ويدخله المندوب، وبعدها تحقق من أن Order أصبح `delivered` وأن proof وearning وإشعار العميل ظهرت.

نجاح lint وحده لا يثبت التكامل التشغيلي؛ يجب تنفيذ هذه الدورة على MySQL وFlutter فعليًا.
