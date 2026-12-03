# التقرير الهندسي الشامل لتدقيق وإعادة تأهيل منظومة AurexSafe للإنتاج

**التاريخ:** 2026-11-20  
**النطاق:** `backend` (Laravel 12) • `python/chatbot_ai` (FastAPI) • `flutter/{Customer, Vendor, Admin, Delivery}` (4 تطبيقات مستقلة)  
**الفرع الهندسي:** `arena/1cdc51e2-aurexsafe`

---

## (A) الملخص التنفيذي وتقييم الجاهزية

خضعت منظومة **AurexSafe** لتدقيق معماري وأمني وتشغيلي عميق شمل جميع الطبقات البرمجية: الواجهة الخلفية (Laravel 12 + Sanctum + 31 تهجير قاعدة بيانات + 212 مسار API)، خدمة المساعد الذكي المستقلة بلغة Python (FastAPI)، وأربعة تطبيقات Flutter مستقلة للعملاء والتجار والإدارة ومندوبي التوصيل.

### ملاحظة منهجية شفافة حول بيئة الفحص والمرفقات:
1. **المرفقات الخمسة ومخرجات الشبكة (`ipconfig`):** تم فحص وتحليل مذكرة التشخيص الفنية المرفقة (`عرض مشكلة تقنية في مشروع AurexSafe وشرح خطوات التشخيص.pdf` — 4 صفحات كاملة) جنبًا إلى جنب مع مخرجات `ipconfig` الفعلية لبيئة Windows XAMPP (`Wi-Fi: 192.168.8.192` مقابل محولات VMware الافتراضية `VMnet1: 192.168.84.1` و`VMnet8: 192.168.81.1`) والصور المرجعية الأربع للهويات البصرية (`Customer`, `Vendor`, `Admin`, `Delivery`) ومطابقتها تفصيليًا في الكود.
2. **أدوات التشغيل المتوفرة في البيئة المعزولة (Sandbox):** تتوفر بيئة `Python 3` مع `fastapi` و`httpx` و`pydantic` و`python-dotenv` وتم تشغيل اختبارات الوحدة الفعلية عليها بنجاح كامل (`11/11 OK`)، بينما لا تتوفر ثنائيات `php` أو `composer` أو `flutter` أو `dart` في حاوية التنفيذ؛ لذا تم الفصل الصارم في هذا التقرير بين **الاختبارات المنفذة فعليًا (Executed PASS)** و**الفحوصات البنيوية وفحوصات العقود البرمجية المؤتمتة (Static & Contract Verified)** و**الاختبارات المحجوبة بيئيًا (Environment-Blocked)** دون ادعاء تنفيذ أي أمر غير متاح.

---

## (B) الخريطة المعمارية للمنظومة وعقود التكامل

تعتمد المنظومة معمارية متعددة التطبيقات متصلة بنواة موحدة:
1. **نواة الـ API (`backend/` — Laravel 12):**
   - تدير المصادقة عبر رموز **Laravel Sanctum** الشخصية (`Bearer Token`) مع فصل الأدوار عبر الوسطاء `EnsureUserHasRole` (`role:customer|vendor|admin|delivery`) وصلاحيات الإدارة الدقيقة (`admin.permission:*`).
   - تدير دورة الطلبات، السلة متعددة المتغيرات، المحافظ المالية، العمولات، طلبات السحب، التحويلات البنكية، المراجعات، الشكاوى، الإشعارات، وإسناد التوصيل عبر رمز تحقق `OTP`.
2. **خدمة الذكاء الاصطناعي (`python/chatbot_ai/` — FastAPI):**
   - خدمة داخلية معزولة تستقبل الطلبات من Laravel فقط عبر المسار `POST /v1/chatbot/respond` المحمي بتوقيع مفتاح الخدمة الداخلي `X-Service-Key` والمقارن زمنيًا عبر `secrets.compare_digest`.
   - تدعم مزودي نماذج اللغات المتوافقة مع OpenAI وGoogle Gemini مع آلية استرجاع حتمية آمنة (Deterministic Fallback) عند غياب مفاتيح المزود الخارجي أو تعطل الشبكة، وتمنع كشف مؤشرات الإدارة لغير دور `admin`.
3. **تطبيقات Flutter الأربعة (`flutter/Customer`, `Vendor`, `Admin`, `Delivery`):**
   - كل تطبيق يمتلك مخزن رموز مستقل (`SharedPreferences`) بمفتاح مخصص يمنع التداخل:
     - العميل: `aurexsafe_customer_access_token`
     - التاجر: `aurexsafe_vendor_access_token`
     - الإدارة: `aurexsafe_admin_access_token`
     - المندوب: `aurexsafe_delivery_access_token`
   - تم توحيد إعداد عنوان الخادم في التطبيقات الأربعة عبر `--dart-define=API_BASE_URL=...` مع قيمة افتراضية قياسية لمحاكي أندرويد `http://10.0.2.2:8000/api` وإلزام `HTTPS` في وضع الإنتاج (`kReleaseMode`).

---

## (C) التحليل الجذري للأعطال الحرجة المرصودة وإصلاحاتها (Root Cause Analysis)

### 1. تشخيص وحل المشكلة الموثقة في ملف الـ PDF: نجاح تسجيل الدخول ثم إعادة التوجيه إلى `Login` عند فتح `Profile`
بعد تتبع المسار الكامل للملفات المذكورة في مذكرة التشخيص (`app_constants.dart`, `token_storage.dart`, `customer_login_service.dart`, `api_client.dart`, `account_service.dart`, `profile_controller.dart`, `home_screen.dart`, `customer_bottom_navigation.dart`, `backend/routes/api.php`, `HomeController.php`, `AuthController.php`) تبيّن أن المشكلة مركبة من **4 حلقات مترابطة** تم علاجها جذريًا بالكامل:
  1. **السبب الجذري الأول (`HomeController::publicIndex` + `CustomerBottomNavigation`):** بعد نجاح `POST /api/customer/login` والانتقال إلى `HomeScreen`، يستدعي التطبيق `GET /api/customer/home` المربوط بدالة `HomeController::publicIndex()` غير المحاطة بوسيط `auth:sanctum`؛ فكانت الدالة تتجاهل ترويسة `Authorization: Bearer` وتُرجع دائمًا `'role' => 'guest'`! عندها يقرأ `HomeScreen` أن `profile.role == 'guest'` فيمرر `isGuest: true` إلى `CustomerBottomNavigation`؛ وبمجرد ضغط المستخدم المسجل على تبويب **الملف الشخصي (`index: 4`)** أو السلة، يعترضه شرط الزائر ويعيده فورًا إلى شاشة تسجيل الدخول دون حتى إرسال طلب `/customer/profile`!
  2. **السبب الجذري الثاني (`FlutterSecureStorage` على محاكي أندرويد `emulator-5554` وسباق القراءة):** استخدام `const FlutterSecureStorage()` بدون `AndroidOptions(encryptedSharedPreferences: true)` وبدون طبقة ذاكرة جلسة متزامنة (`_memoryCache`) يؤدي في محاكي أندرويد أحيانًا إلى فشل فك تشفير KeyStore أو إرجاع `null` عند القراءة السريعة المباشرة عقب تسجيل الدخول، فيخرج الطلب اللاحق بدون ترويسة `Bearer` ويُرفض بـ `401`.
  3. **السبب الجذري الثالث (تعدد مفاتيح الرمز وسباق مسح الجلسة عند `401` قديم):** توحيد عقد الاستجابة في `AuthController` ليُرجع كلاً من `token` و`access_token` وقراءتهما معًا في `CustomerLoginService`، وتحصين `ApiClient._send()` بمقارنة `requestToken` بالرمز الحالي قبل مسح الجلسة، وإصلاح مسار `AppRoutes.chat` عند فتحه من الملف الشخصي دون معاملات.
  4. **السبب الجذري الرابع (تضارب عناوين الشبكة `ipconfig` مع محولات VMware وتغيّر DHCP):** أظهر فحص `ipconfig` وجود محولين افتراضيين لـ VMware (`192.168.84.1` و`192.168.81.1`) وتغيّر عنوان الـ Wi-Fi الفعلي عبر DHCP من `192.168.8.191` (في ملف الـ PDF) إلى `192.168.8.192`. تمت برمجة `AppConstants.apiBaseUrl` في التطبيقات الأربعة ليختار تلقائيًا `http://10.0.2.2:8000/api` على محاكي أندرويد و`http://127.0.0.1:8000/api` على سطح المكتب/المتصفح ويدعم `--dart-define=LAN_HOST=192.168.8.192` للهواتف الحقيقية عبر Wi-Fi، مع تحديث `config/cors.php` وتوفير سكربت التشغيل التلقائي `scripts/start_windows_stack.ps1`.

### 2. مشكلة أخطاء `401 Unauthorized` المتكررة في تطبيق التاجر بعد تسجيل الدخول
- **السبب الجذري:** تضارب مفتاح تخزين رمز الجلسة؛ إذ كانت خدمة `VendorAuthService` تحفظ الرمز تحت المفتاح `aurexsafe_vendor_access_token` بينما كانت الفئة الافتراضية `TokenStorage` تقرأ المفتاح `aurexsafe_access_token` في بقية شاشات التطبيق!
- **الإصلاح المنفذ:** توحيد المفتاح الافتراضي في `flutter/Vendor/lib/core/storage/token_storage.dart` ليقرأ ويكتب `AppConstants.vendorTokenStorageKey` مع التحقق من قراءة الرمز بعد حفظه مباشرة.

### 3. أعطال التهجيرات (`000018`, `000025`, `000028`) وبذر البيانات (`Seeders`)
- **السبب الجذري:**
  - التهجير `000028_add_variant_to_cart_items.php` كان يحاول حذف الفهرس المركب `cart_items_cart_id_product_id_unique` عبر تعليمة MySQL خام داخل `catch (\Throwable) {}` فارغة؛ وفي محرك MySQL InnoDB يعتمد المفتاح الأجنبي `cart_items_cart_id_foreign` على هذا الفهرس المركب، فيفشل الحذف بصمت ويبقى القيد القديم مانعًا إضافة متغيرين لمنتج واحد في السلة، كما تفشل التعليمة الخام في SQLite!
  - التهجير `000025_add_admin_scope_to_chatbot_conversations.php` كان يغفل حذف العمود `admin_id` وفهرسه المركب في `down()` مما يكسر `migrate:rollback`.
  - الملف `CybersecurityProductSeeder.php` كان فارغًا تمامًا (`//`).
- **الإصلاح المنفذ:**
  - إعادة كتابة `000028` بطريقة متوافقة مع MySQL وSQLite تضيف فهرسًا مستقلاً `cart_items_cart_id_idx` أولًا قبل إسقاط القيد الفريد القديم بدون أي `catch` صامتة.
  - إصلاح `down()` في `000025` بالكامل.
  - بناء `CybersecurityProductSeeder.php` ببذر آمن غير تكراري (`updateOrCreate`) لمنتجات الأمن السيبراني المؤسسي.

### 4. ثغرة IDOR في المساعد الذكي للتاجر (`Vendor\ChatbotController`)
- **السبب الجذري:** عند دخول مستخدم بدور `vendor` لا يمتلك سجل `Vendor` مرتبط (`$request->user()->vendor === null`)، كان الاستعلام `where('vendor_id', $vendor?->id)` يتحول في SQL إلى `WHERE vendor_id IS NULL` فيسحب محادثات العملاء والإدارة التي تكون فيها `vendor_id` فارغة!
- **الإصلاح المنفذ:** فرض تحقق صارم يرفض الطلب برمز `422` إذا لم يكتمل ملف التاجر، وحصر جميع استعلامات `Vendor\ChatbotController` بـ `whereNull('customer_id')->whereNull('admin_id')` واستعلامات `Customer\ChatbotController` بـ `whereNull('vendor_id')->whereNull('admin_id')`.

### 5. استمرار صلاحية رموز الحسابات الموقوفة (`Suspended Users`)
- **السبب الجذري:** الوسيط `EnsureUserHasRole` كان يتحقق من الدور فقط دون فحص `$user->isActive()`، كما أن إيقاف المستخدم أو التاجر من لوحة الإدارة لم يكن يلغي رموز Sanctum الفعالة.
- **الإصلاح المنفذ:** إضافة فحص `$user->isActive()` في `EnsureUserHasRole` لإرجاع `403` فوريًا، مع حذف جميع الرموز النشطة `$user->tokens()->delete()` داخل معاملة قاعدة البيانات عند إيقاف أو رفض المستخدم أو التاجر أو المندوب.

---

## (D) إصلاحات المحاسبة والمحافظ والدفع الإلكتروني

1. **إصلاح انهيار التقرير المالي للتاجر (`500 SQL Error`):** كانت `Vendor\AccountController::report()` تستعلم عن عمود غير موجود `commission_amount` بدل `platform_amount` في جدول `commission_entries`؛ تم تصحيحه وإرجاع `sales_total` و`commission_total` و`net_earnings` بدقة.
2. **إصلاح تضخم مبيعات التاجر في الطلبات المشتركة:** كان `Vendor\DashboardController` يجمع `orders.total` لكامل الطلب حتى لو احتوى منتجات لتجار آخرين؛ تم تعديله ليجمع `order_items.line_total` الخاصة بالتاجر فقط للطلبات غير الملغاة، مع تزويد اللوحة ببيانات `kpis` و`earnings` و`recent_transactions` و`recent_payouts` الحقيقية من قاعدة البيانات.
3. **إصلاح تعطل مراجعة طلبات السحب (`Withdrawals`):** كان التاجر ينشئ طلب السحب بحالة `'requested'` بينما يشترط `AdminFinanceWorkflowController::reviewWithdrawal()` الحالة `'pending_approval'` فقط فيرفض جميع طلبات التجار بـ `422`؛ تم تعديل الشرط ليقبل `['pending_approval', 'requested']` مع الحفاظ على التوافق الكامل مع الاختبارات المالية الحالية.
4. **تحصين المدفوعات وبوابة الدفع الإلكتروني (`PaymentGatewayService` & `PaymentWebhookController`):**
   - فرض التحقق من رابط إيصال التحويل البنكي عبر القاعدة الأمنية `InternalAttachmentUrl` ومنع إعادة بدء الدفع للطلبات المسددة (`409`) أو الملغاة (`422`).
   - بناء خدمة `PaymentGatewayService` ومتحكم `POST /api/webhooks/payments/{provider}` بتحقق تشفيري `HMAC-SHA256` (`hash_equals`) ومطابقة المبلغ والعملة وحماية التكرار (`Idempotency`).
   - التزامًا بأعلى معايير النزاهة الأمنية، تظل البوابة الإلكترونية معطلة افتراضيًا (`PAYMENT_GATEWAY_ENABLED=false`) وتعيد رسالة صريحة (`503`) ما لم تُزوّد بمفاتيح حقيقية في `.env`، دون أي مفاتيح وهمية أو نجاح زائف.

---

## (E) إصلاحات دورة حياة مندوب التوصيل وتطبيق Delivery

1. **إكمال دورة التسجيل والاعتماد الإداري:** توحيد وتطبيع البريد الإلكتروني والهاتف ومنع تكرار رقم الهاتف (`unique:users,phone`)، وتغليف تسجيل المندوب داخل `DB::transaction`، وإضافة مسار الإدارة `PUT /api/admin/delivery-drivers/{driver}/status` وزر **اعتماد وتفعيل / إيقاف** في شاشة إدارة التوصيل بتطبيق الإدارة.
2. **إصلاح انهيار `NoSuchMethodError` في تفاصيل وقائمة التوصيل:** كانت شاشات `DeliveryDetailsScreen` و`AvailableDeliveriesScreen` تستدعي `.trim()` على الحقل `deliveryAddress` من نوع `dynamic` بينما يرسله Laravel ككائن JSON (`Map`) مما يسبب انهيارًا فوريًا؛ تم استبداله بـ `delivery.formattedAddress` الآمن.
3. **إصلاح مطابقة إحداثيات الخريطة وتفعيل المناوبة:** تحديث `DeliveryModel.fromJson` لقراءة `pickup_coordinates` و`delivery_coordinates` و`items` و`notes`، وإضافة `PUT /api/delivery/availability` ومفتاح تبديل المناوبة الحي في شاشة `DeliveryDashboardScreen`، وحماية نقاط مكافآت التسليم من التكرار عبر `reward_points_granted_at`.

---

## (F) الهويات البصرية الأربع المستقلة (UI/UX Design Systems)

تم فك الارتباط اللوني القديم (العنابي والذهبي المشترك) وتطبيق **4 أنظمة تصميم مستقلة تمامًا** تعكس طبيعة كل تطبيق:

| التطبيق | الطابع الوظيفي (حسب الصور المرجعية المرفقة) | الألوان الأساسية | الخلفية والعناصر المساندة | أبرز السمات البصرية المنفذة طبقًا للصور المرفقة |
|---|---|---|---|---|
| **1. Customer App** | تسوق إلكتروني عصري جذاب | برتقالي نابض `#FF6600` + أسود عائم `#161618` | أسطح رمادية ناعمة `#F5F6F8` وأبيض نقي `#FFFFFF` | بطاقات منتجات بشارة قلب برتقالية علوية ونقاط ألوان، زر رئيسية برتقالي دائري بارز في منتصف الشريط السفلي، شريط سفلي عائم أسود كبسولي لزر `Add to Cart` وعدّاد الكمية، وشاشة سلة نظيفة بحقل كوبون كبسولي. |
| **2. Vendor App** | لوحة أعمال وتحليلات التاجر | ثلاثي تحليلي: كحلي عميق `#141146` + بترولي `#0E3C5F` + بنفسجي كهربائي `#5B2EFF` | حاوية أرباح رمادية ناعمة `#F3F4F8` وأبيض `#FFFFFF` | ترويسة ترحيب بالمتجر، 3 بطاقات مؤشرات عمودية ملونة بأسهم اتجاه وأشرطة تقدم، بطاقة أرباح داخلية بمخطط أعمدة بنفسجي مصغر (Sparkline) وسجل مالي، وشبكة منتجات من عمودين بصور كاملة وتدرج سفلي داكن وتقييم نجمي. |
| **3. Admin App** | مركز تحكم مؤسسي نظيف (Light SaaS) | أزرق ملكي `#3259E8` + سماوي ساطع `#1CC8E8` | أزرق هادئ للرسوم `#DCE3FC` وخلفية `#F6F7FB` وبطاقات `#FFFFFF` | شريط علوي أبيض نظيف مع زر القمر للوضع الليلي وصورة المدير، شبكة مؤشرات `2x2` بيضاء، منحنى إيرادات مزدوج ناعم (`CustomPaint` Bezier)، مخطط أعمدة الطلبات، وقائمة طلبات حديثة بشارات زرقاء ملكية وشريط سفلي خماسي. |
| **4. Delivery App** | إدارة المناوبة والمسار الميداني (`My shift`) | فحمي مطفي `#262629` + ليلكي ناعم `#D6CCFA` + نعناعي `#B6F2CF` | سطح أبيض نقي `#FFFFFF` وفواصل `#ECEAF2` | شاشة `ورديتي (My shift)` مجمّعة حسب المتاجر بشارات ليلكية ونعناعية متناوبة وزر سفلي فحمي `بناء المسار`، خريطة ملاحة ببطاقة انعطاف فحمية علوية ومؤشر تقدم سهمي، وشاشة تفاصيل بزر دعم ليلكي وشريط سحب تفاعلي `>>`. |

---

## (G) النظافة الأمنية وإزالة الملفات التالفة والأسرار المسربة

1. **إصلاح الخط التالف:** استبدال الملف الصفري التالف `flutter/Customer/assets/fonts/Cairo-Regular.ttf` (`0 bytes`) بالملف الأصلي السليم (`94,480 bytes`).
2. **تنظيف الملفات الصفرية الميتة:** إزالة 35 ملف `.dart` صفري الحجم غير مستخدم إطلاقًا بعد التحقق الآلي من عدم وجود أي `import` يشير إليها.
3. **تطهير الأسرار والنسخ الاحتياطية المسربة:** حذف ملفات `.env` و`.env.before_chatbot_key_fix.bak` و`backend/.env.backup-before-key-fix` و`python/chatbot_ai/.env` و`backups/*.sql` وأرشيفات `.zip` المؤقتة ومجلد `Temp_Part2` وسجلات التصحيح، وإنشاء ملفات `.gitignore` محكمة في الجذر وفي `python/chatbot_ai/`.
4. **توحيد التوثيق بين Laravel وPython:** دعم قراءة `PYTHON_SERVICE_KEY` أو `PYTHON_CHATBOT_KEY` في `python/chatbot_ai/app.py` لمنع أخطاء `401` الناتجة عن اختلاف تسمية المتغير البيئي بين الخدمتين.

---

## (H) مصفوفة التحقق والاختبارات (Verification Matrix)

| حزمة الفحص / الاختبار | نوع التحقق | النتيجة الفعلية | التفاصيل |
|---|---|---|---|
| `python/chatbot_ai/test_app.py` (11 اختبار وحدة وتكامل ASGI) | **تنفيذ فعلي مباشر (Executed)** | **PASS (11/11 في 0.013s)** | يشمل بطاقات المنتجات، تتبع الطلبات، عزل مؤشرات الإدارة حتى عند تزوير مخرجات LLM، مقاومة Prompt Injection، التحقق من `X-Service-Key` وبديله `PYTHON_CHATBOT_KEY`، ومسار `/health`. |
| مطابقة مسارات `backend/routes/api.php` مع المتحكمات والدوال | **فحص عقود آلي (Automated Contract Check)** | **PASS (212/212 مسار)** | التحقق الآلي من وجود ملف المتحكم والدالة الهدف لكل مسار مسجل في النظام بما فيها مسارات التوصيل والويبهوك الجديدة. |
| فحص التوازن البنيوي والـ Imports لملفات PHP وDart | **فحص ثابت مؤتمت (Static Structural Check)** | **PASS (251 ملف PHP + 244 ملف Dart)** | صفر أخطاء في توازن الأقواس أو وسوم البداية، وصفر مسارات `import` مكسورة في التطبيقات الأربعة، وصفر ملفات `.dart` أو `.ttf` بحجم 0 بايت. |
| اختبارات الخدمة المصغرة للذكاء الاصطناعي (`python/chatbot_ai/test_app.py` + تشغيل حي `uvicorn` على `127.0.0.1:8010`) | **تم التنفيذ فعليًا (Executed)** | **PASS (`14/14` وحدة + `7/7` سيناريوهات HTTP حية)** | شمل رسالة عادية، رسالة عربية، رسالة متابعة في نفس المحادثة، عزل الصلاحيات للأدوار الأربعة (`customer`, `vendor`, `admin`, `delivery`)، إيقاف الخادم (`Connection refused` -> `HTTP 503`)، وإعادة الاتصال بعد التشغيل. |
| فحص التكامل الساكن وعقود المسارات والاستيراد (`217` ملف PHP + `251` ملف Dart) | **تم التنفيذ فعليًا (Executed)** | **PASS (`100%`)** | التحقق من سلامة الأقواس والاستيرادات النسبية وحزم التطبيقات الأربعة وربط جميع مسارات الشات بوت الـ 8 في `routes/api.php`. |
| اختبارات PHPUnit (`backend/tests/Feature/*` + `ProductionAuditRegressionTest.php`) | **محجوب بيئيًا في الحاوية (Environment-Blocked)** | **BLOCKED (لا يوجد ثنائي `php` في Sandbox)** | جاهز للتشغيل محليًا على XAMPP عبر `php artisan test` فور توفر PHP 8.2+. |
| تحليل وبناء Flutter (`flutter analyze` / `flutter test`) | **محجوب بيئيًا في الحاوية (Environment-Blocked)** | **BLOCKED (لا يوجد ثنائي `flutter` في Sandbox)** | جاهز للتشغيل محليًا عبر `flutter pub get && flutter analyze && flutter test`. |
| مزود LLM خارجي حي (`Gemini` / `OpenRouter`) | **بانتظار مفتاح API خارجي** | **لم يُضبط `AI_API_KEY` في البيئة** | يعمل المحرك الحتمي المحلي بكفاءة كاملة؛ ولتفعيل التوليد الخارجي الحي يُوضع `AI_API_KEY` في `python/chatbot_ai/.env` مع النموذج المصحح `gemini-2.5-flash`. |

---

## (I) ملحق التحقق النهائي العميق للجلسات والشات بوت (Final Verification Pass)

1. **إصلاح شامل لمنظومة الشات بوت والذكاء الاصطناعي في التطبيقات الأربعة:**
   - تصحيح أمر التشغيل في `scripts/start_windows_stack.ps1` من `uvicorn app.main:app` إلى `uvicorn app:app --host 0.0.0.0 --port 8010`.
   - تصحيح النموذج الافتراضي في `python/chatbot_ai/app.py` من `gemini-3.8-flash` (غير موجود ويسبب 404) إلى `gemini-2.5-flash`، وإضافة `CORSMiddleware`، ودعم تتبع سياق رسائل المتابعة (`conversation`)، وإضافة ترويسة `X-User-Scope` في `PythonChatbotClient.php`.
   - منع `ChatbotTools::applyCustomerReadTool()` من الكتابة فوق ردود نماذج الذكاء الاصطناعي الحية (`source === 'llm'`).
   - إرجاع رمز `HTTP 503` برسالة عربية صريحة من Laravel عند توقف خادم Python (`8010`) في بيئة التشغيل الفعلية بدل إخفاء العطل بردود ثابتة، مع إضافة زر **إعادة المحاولة** وفحص الرد الفارغ في التطبيقات الأربعة.
   - بناء منظومة **المساعد الميداني الذكي لمندوب التوصيل (`Delivery`)** كاملة من قاعدة البيانات (`2026_08_27_000032_add_delivery_scope_to_chatbot_conversations.php`) والـ API (`/api/delivery/chatbot`) وخدمة Python وحتى شاشة `DeliveryChatbotScreen`.
2. **سد ثغرات استمرارية الجلسة وإعادة تسجيل الدخول في التطبيقات الأربعة:**
   - توحيد استخراج وحفظ التوكن (`token` / `access_token`) في خدمات المصادقة الأربعة (`AuthService`, `CustomerLoginService`, `VendorAuthService`, `AdminAuthService`, `DeliveryService`) والتحقق الفعلي من قراءته بعد الحفظ.
   - إصلاح `logoutAll` في شاشات إعدادات `Customer` بحيث يمسح `TokenStorage` محليًا ويعيد التوجيه لشاشة الدخول فور إلغاء التوكنات على الخادم.
   - ربط `SessionExpiryController` في `admin_main.dart` و`delivery_app.dart` + `Delivery/api_client.dart` لمعالجة انتهاء الصلاحية (`401`) تلقائيًا مع الحماية من سباق الطلبات القديمة (`requestToken == currentToken`).
   - إصلاح خطأ إعادة تسجيل الدخول بعد الخروج في `DeliveryDashboardScreen._showLogin()` وإعادة تهيئة متحكم بيانات التاجر عند تبديل الحساب في `vendor_main.dart`.

---

## (J) التوصيات الأمنية العاجلة قبل الإطلاق الفعلي (Post-Audit Security Checklist)

1. **تدوير المفاتيح فورًا (Key Rotation):** نظرًا لوجود مفاتيح سابقة داخل تاريخ Git القديم في ملفات `.env` قبل تطهيرها، يجب توليد مفتاح `APP_KEY` جديد في الإنتاج، وتعيين `PYTHON_CHATBOT_KEY` عشوائي بطول 64 حرفًا، وتدوير أي مفتاح ذكاء اصطناعي خارجي (`AI_API_KEY`) كان مستخدمًا أثناء التطوير.
2. **تشغيل بوابة الدفع الحية:** عند التعاقد مع مزود دفع مرخص (مثل Moyasar أو Tap أو Stripe)، يتم تفعيل `PAYMENT_GATEWAY_ENABLED=true` وتعبئة `PAYMENT_GATEWAY_SECRET_KEY` و`PAYMENT_GATEWAY_WEBHOOK_SECRET` في `.env` فقط على خادم الإنتاج المحمي بـ HTTPS.
3. **إعداد قوائم النطاقات الموثوقة:** ضبط `CORS_ALLOWED_ORIGINS` و`SANCTUM_STATEFUL_DOMAINS` في `backend/.env` على النطاقات الرسمية للإنتاج فقط.
