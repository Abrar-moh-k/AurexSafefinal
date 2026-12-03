# تشغيل مشروع AurexSafe Customer بعد الدمج

هذه التعليمات تشغل الـBackend والـFlutter App محليًا بعد نسخ الملفات إلى مشاريعك. الحزمة الحالية تشمل المصادقة وشاشات Home وCategories وSearch الديناميكية، بينما بقية شاشات Customer ستُضاف في الحزم التالية قبل إصدار الحزمة النهائية الكاملة.

## 1. Laravel Backend

من داخل مشروع Laravel:

```bash
composer install
cp .env.example .env
php artisan key:generate
```

للتجربة السريعة باستخدام SQLite:

```bash
mkdir -p database
touch database/database.sqlite
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000
```

حساب التجربة:

```text
Email: customer@aurexsafe.test
Password: password
```

بيانات المنتجات والخدمات والتصنيفات التجريبية تُزرع تلقائيًا من `DatabaseSeeder`، وتظهر فقط البيانات التي حالتها `approved` أو `active` للعميل.

عند اختبار البريد الإلكتروني الحقيقي، اضبط SMTP في `.env` وعدّل:

```env
AUREXSAFE_RESET_URL="aurexsafe://reset-password"
```

## 2. Flutter Customer

من داخل مشروع Flutter:

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

العناوين حسب بيئة التشغيل:

| البيئة | `API_BASE_URL` |
|---|---|
| Android Emulator | `http://10.0.2.2:8000/api` |
| iOS Simulator | `http://127.0.0.1:8000/api` |
| جهاز حقيقي | `http://COMPUTER_LAN_IP:8000/api` |
| Backend مستضاف | `https://your-domain.com/api` |

يجب أن يكون الشعار موجودًا في:

```text
assets/branding/aurexsafe_logo.png
```

## 3. تجربة المسار

بعد فتح التطبيق، يبدأ المسار من Splash. في أول تشغيل ينتقل إلى Login. استخدم حساب التجربة، وبعد نجاح الدخول ينتقل التطبيق إلى Home ويجلب البيانات من Laravel. من Home يمكن فتح Categories أو Search، ومن Categories يمكن اختيار تصنيف لعرض نتائجه، ومن Search يمكن فتح Product Details أو Service Details كوجهات مسجلة للمرحلة التالية.

## 4. ملاحظات التشغيل

تم إجراء اختبار Laravel فعليًا بعد تثبيت الاعتماديات، وتشغيل migrations وseeders، وتجربة تسجيل الدخول وHome وCategories وSearch عبر HTTP، كما تم تشغيل Laravel Feature Tests بنجاح. لا يوجد Flutter SDK داخل بيئة التنفيذ الحالية؛ لذلك يجب تشغيل `flutter pub get` و`flutter analyze` و`flutter run` داخل بيئة Flutter لديك بعد الدمج.

هذه الحزمة ليست الإصدار النهائي الكامل لتطبيق Customer بعد؛ الإصدار النهائي سيُصدر بعد اكتمال بقية الشاشات المطلوبة وربط كل الوجهات المؤقتة بشاشاتها الفعلية.
