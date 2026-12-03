# ابدأ هنا — AurexSafe للتشغيل المحلي

**نسخة شيفرة محلية للاختبار، وليست إصداراً إنتاجياً.** يُقدَّم المشروع في أرشيف واحد، من دون اعتماديات مثبّتة أو قاعدة بيانات أو ملف `.env` فعلي أو APK أو سجل Git. المعلومات هنا وفي `LOCAL_INTEGRATION_AUDIT_AR.md` مقدّمة على أي تعليمات تاريخية داخل المجلدات؛ ولا تعني نتائج الاختبار أن جميع الوظائف أو الضوابط الأمنية مكتملة.

## المحتويات والمتطلبات

- `backend/`: Laravel API وملفات الترحيل والاختبارات. القفل المرفق للمرشح المحلي هو Laravel **12.73.0**؛ اختُبر فعلياً على PHP **8.2.36** و**8.4.28**. `config.platform.php=8.2.0` يضبط حل الاعتماديات فقط ولا يبدّل نسخة PHP المثبّتة. يلزم Composer 2 وإضافات PHP المطلوبة في `composer.lock`، ومنها PDO مع مشغّل قاعدة البيانات، وmbstring وXML وOpenSSL وfileinfo؛ راجع `composer check-platform-reqs`.
- `flutter/Customer`, `flutter/Vendor`, `flutter/Admin`, `flutter/Delivery`: أربعة تطبيقات مستقلة. استُخدم Flutter **3.38.10** للاختبار. للبناء على Android جهّز Android SDK وJDK متوافقاً وGradle طبقاً لـ`flutter doctor`؛ أول بناء قد يحتاج تنزيلات؛ Flutter 3.38 يُنشئ ملفات `gradlew` وملف wrapper المفقودة تلقائياً عند بدء إعداد بناء Android، بينما ملف إعداد الإصدار موجود. لا يعدّ ذلك دليلاً على نجاح البناء. مشروع Delivery المرفق يتضمن منصة Android فقط، ولا يُفترض اكتمال منصاته الأخرى.
- `python/chatbot_ai/`: خدمة FastAPI اختيارية؛ اختُبرت على Python 3.13. لا يتصل Flutter بها مباشرة.
- `compatibility/laravel11-php82/`: ملفا Composer فقط لإعادة تجربة Laravel 11، وليسا نسخة ثانية من التطبيق أو اختياراً للإنتاج. التعليمات أدناه.

## 1. تشغيل API على قاعدة محلية فارغة

استخدم قاعدة اختبار منفصلة فقط. مثال Bash من جذر المشروع:

```bash
cd backend
cp .env.example .env
composer install
php artisan key:generate
# عدّل إعدادات DB_* في .env وأَنْشئ قاعدة بيانات فارغة قبل الأمر التالي.
php artisan migrate
# اختياري وللتجربة المعزولة فقط: ينشئ حسابات وبيانات معروفة ويعيد ضبط بعضها.
php artisan db:seed
# اختياري للصور العامة محلياً؛ انتبه لتحذير المستندات القديمة أدناه.
php artisan storage:link
php artisan serve --host=0.0.0.0 --port=8000
```

في PowerShell استخدم `Copy-Item .env.example .env` بدلاً من `cp`. إعداد المثال هو MySQL/MariaDB؛ أدخل اسم القاعدة ومستخدمها وكلمة مرورها **محلياً**. ولـSQLite أنشئ ملفاً فارغاً مثل `backend/database/database.sqlite`، واضبط `DB_CONNECTION=sqlite` و`DB_DATABASE` بمساره المطلق في `.env`، مع تفعيل إضافة `pdo_sqlite`. على Windows استخدم شرطات مائلة `/` في المسار إذا لزم.

عند استخدام `db:seed` في قاعدة مؤقتة فقط، حسابات التجربة هي `customer@aurexsafe.test` و`vendor@aurexsafe.test` و`admin@aurexsafe.test` و`delivery@aurexsafe.test`، وكلمة مرورها التجريبية المعروفة `password`. لا تستخدمها مع بيانات حقيقية أو شبكة عامة. يرفض كل من `DatabaseSeeder` و`CybersecurityProductSeeder` بيئة `production`، لكن الخطأ في إعداد البيئة لا يوفّر حماية كافية. لا تُشغّل أيّاً منهما على بيانات حقيقية؛ الـseeder الثاني اختياري ويُنشئ حساب عرض معروفاً مستقلاً. المنتجات التجريبية **الجديدة فقط** تُربط بموقع مخزون موسوم `DEMO-SEED`؛ إعادة تشغيل seeder لا تعيد ضبط مخزون تلك المنتجات أو تخمّن مواقع الأرصدة القديمة، لكنها قد تعيد ضبط بيانات حسابات العرض.

اختبار Backend الافتراضي يستخدم SQLite في الذاكرة وفق `phpunit.xml`:

```bash
composer check-platform-reqs
composer audit --locked
php artisan test
```

لا توجّه الاختبارات أو الترحيلات إلى قاعدة فعلية؛ بعض الاختبارات تعيد إنشاء الجداول. قبل ترقية بيانات موجودة، خذ نسخة احتياطية واختبر الترحيل والتراجع على نسخة معزولة. الأرصدة والطلبات القديمة غير الموزعة على مواقع موثقة تُحجب للمطابقة اليدوية، ولا يجوز إسناد موقع تخميناً.

## 2. خدمة Python الاختيارية

```bash
cd python/chatbot_ai
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
# ولّد سراً عشوائياً محلياً، وضعه في PYTHON_SERVICE_KEY هنا وفي
# PYTHON_CHATBOT_KEY داخل backend/.env، مع إبقاء AI_MOCK_MODE=true للتجربة.
uvicorn app:app --host 127.0.0.1 --port 8010
```

في Windows يمكن تفعيل البيئة بـ`.venv\Scripts\Activate.ps1`. لتوليد قيمة عشوائية محلياً: `python -c "import secrets; print(secrets.token_urlsafe(32))"`؛ لا ترسل الناتج في المحادثة ولا تضعه في الشيفرة أو التطبيق. أبقِ الخدمة على واجهة خاصة. الاختبارات دون مزود حي:

```bash
# Bash: احجب أي إعداد حي قبل الاختبار
export AI_MOCK_MODE=true AI_API_KEY='' ALLOW_LIVE_PROVIDER_TEST=''
python -m unittest discover -v
```

في PowerShell اضبط القيم المقابلة باستخدام `$env:AI_MOCK_MODE='true'` و`$env:AI_API_KEY=''` و`$env:ALLOW_LIVE_PROVIDER_TEST=''`. أدوات فحص OpenRouter ومثال الترميز **لا تتصل عند الاستيراد**؛ تشغيلها المباشر يتطلب `ALLOW_LIVE_PROVIDER_TEST=1`، وقد يرسل بيانات ويُحدث تكلفة، فلا تستخدم مفاتيح حقيقية أثناء الفحص المحلي.

## 3. تشغيل أحد تطبيقات Flutter

كرّر الأوامر من مجلد التطبيق المطلوب؛ `lib/main.dart` نقطة الدخول للتطبيقات الأربعة:

```bash
cd flutter/Customer       # أو Vendor أو Admin أو Delivery
flutter pub get --enforce-lockfile
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

العنوان أعلاه لمحاكي Android فقط. على هاتف فعلي استخدم عنوان IP للجهاز الذي يشغّل API على الشبكة المحلية، مع ضبط جدار الحماية و`APP_URL` وCORS، ولا تستخدم `localhost` للهاتف. لتجربة Admin على متصفح الجهاز يمكن استخدام `http://127.0.0.1:8000/api`. HTTP مناسب فقط لتجربة محلية معزولة؛ التطبيقات تشترط HTTPS في وضع release. تطبيقات Customer وVendor وAdmin مضبوطة على Gradle 8.14 وAGP 8.11.1 وNDK `30.0.15729638`؛ وDelivery يستخدم Gradle 7.6.3 وAGP 7.3.0، ويمكن تجربة JDK 17 متوافقاً. نجح تهيئة wrapper فقط للتطبيقات الأربعة دون بناء APK؛ ومحاولة بناء Customer الفعلية فشلت باختفاء Gradle daemon. قبل أي إصدار يجب استبدال معرّفات `com.example` وإعداد توقيع release آمن؛ الإعداد الحالي يستخدم توقيع debug.

## 4. اختبار Laravel 11 دون استبدال مرشح Laravel 12

افتح **استخراجاً نظيفاً آخر للأرشيف قبل إنشاء أي `.env` أو قاعدة بيانات أو تثبيت `vendor`**، ومن جذر هذا الاستخراج في Bash:

```bash
cp -R backend backend-l11-test
cp compatibility/laravel11-php82/composer.json compatibility/laravel11-php82/composer.lock backend-l11-test/
cd backend-l11-test
cp .env.example .env
composer install
php artisan key:generate
composer check-platform-reqs
composer audit --locked
php artisan test
```

لا تنسخ بيئة أو قاعدة بيانات حقيقية إلى الاختبار. في PowerShell استخدم `Copy-Item -Recurse` و`Copy-Item` بدلاً من `cp`. القفل التجريبي هو Laravel **11.57.1** بمنصة PHP 8.2؛ أظهر فحص Composer وقت الاختبار **5 استشارات أمنية** في `laravel/framework`، وقد يرجع `composer audit` برمز فشل. لا يُعتمد للإنتاج. لا يلزم رفع أي من النسختين أو تبديل النسخة المعتمدة للإنتاج قبل قرار صاحب المشروع.

## تحذيرات مختصرة

- إعدادات `.env.example` محلية وغير آمنة للنشر: تتضمن `APP_DEBUG=true` و`CORS_ALLOWED_ORIGINS=*` وقِيماً افتراضية تجريبية. اضبط نطاقات CORS والأسرار والتفويض وHTTPS قبل أي نشر.
- اترك `PAYMENT_GATEWAY_ENABLED=false`. تكامل وتوقيع المزود وتسلسل أحداثه لم تُثبت مع مزود حقيقي. حالات الاسترداد أو الأحداث المتعارضة تُحجز للمراجعة؛ تسجيل مرجع تسوية في قاعدة البيانات **لا ينفّذ ولا يثبت تحويل أموال**.
- حُفظت محاولات دفع العميل وطلبات سحب التاجر والمندوب ذات النتيجة غير المؤكدة لإعادة التحقق بالمرجع نفسه. الرفض النهائي أو تلف التخزين قد يتطلب تدخّل الدعم؛ لا تنشئ محاولة جديدة لتجاوز نتيجة مجهولة. تتطلب استعادة العميل التحقق من حسابه واتصالاً بالخادم؛ الحماية المحلية من التداخل ضمن Dart isolate واحد فقط.
- مستندات التوصيل الجديدة خاصة، لكن نسخ المستندات التاريخية إلى التخزين الخاص لا يحذف الأصل العام. احجب الأصل العام وراجع الصلاحيات والاحتفاظ والتشفير قبل النشر. GPS وإثبات التسليم والخرائط تحتاج اختبارات أجهزة فعلية.
- استُبعد ملفا استجابة API قديمان احتويا رمز وصول من الأرشيف. إن كان ذلك الرمز ما زال صالحاً في أي بيئة فاسحب الجلسة/ألغِ الرمز؛ لا يمكن استنتاج صلاحيته من الشيفرة. الفحص الآلي المحدود ليس ضماناً لخلو كل الملفات والوسائط من أسرار؛ راجعها قبل المشاركة.
- راجع التفاصيل والقيود ونتائج الاختبار في `LOCAL_INTEGRATION_AUDIT_AR.md` قبل أي قرار تشغيل أو نشر.
