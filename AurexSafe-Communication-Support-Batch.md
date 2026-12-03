# AurexSafe — Communication & Support Batch

تم تنفيذ دفعة التواصل والدعم للعميل في AurexSafe وتشمل **Chat، ChatBot، Complaint، وNotifications** مع Laravel API ديناميكي وواجهات Flutter مرتبطة بالمسارات السابقة.

## الشاشات المنفذة

تتيح شاشة **Chat** محادثة العميل مع التاجر في سياق اختياري مرتبط بطلب منتج أو طلب خدمة. يتم تحميل الرسائل من Laravel، إرسال الرسائل النصية، رفع الصور وملفات PDF والفيديو المسموح، إظهار حالة القراءة، وإنشاء إشعار للتاجر عند وصول رسالة جديدة.

تستخدم شاشة **ChatBot** سجلًا محفوظًا لكل عميل. عند إرسال سؤال يتحقق Laravel من العميل ويجهز سياق المنتجات والخدمات والأسئلة الشائعة، ثم يستدعي **Python AI Service** لتحليل النية وفهم اللغة العربية وصياغة رد منظم وبطاقات قابلة للفتح. بطاقة المنتج تفتح `Product Details` وبطاقة الخدمة تفتح `Service Details`، بينما طلبات التتبع تعيد توجيه العميل إلى التدفق المناسب. عند تعطل Python يستخدم Laravel fallback محدودًا ولا يتوقف مسار العميل.

تسمح شاشة **Complaint** بإنشاء تذكرة مرتبطة اختياريًا بطلب منتج أو طلب خدمة، مع نوع الشكوى والعنوان والوصف والمرفق. بعد الحفظ ينشئ Backend رقم تذكرة، إشعارًا للمدير، إشعارًا للعميل، وقائمة ديناميكية بشكاوى العميل السابقة.

تعمل شاشة **Notifications** كمركز إشعارات العميل، وتدعم التحميل، السحب للتحديث، تحديد الكل كمقروء، حذف إشعار، حذف الكل، والانتقال العميق إلى Order Tracking أو Service Request Tracking أو Chat أو Complaint حسب `reference_type` و`reference_id`.

## Laravel API

| الوظيفة | المسار | التنفيذ |
|---|---|---|
| فتح محادثة | `POST /api/customer/chat/open` | يفتح أو ينشئ محادثة مرتبطة بالتاجر والطلب أو الخدمة |
| جلب المحادثة | `GET /api/customer/chat/{thread}` | الرسائل والتاجر وحالة القراءة |
| إرسال رسالة | `POST /api/customer/chat/{thread}/messages` | نص أو مرفق، مع إشعار للتاجر |
| سجل ChatBot | `GET /api/customer/chatbot/history` | سجل العميل السابق |
| إرسال ChatBot | `POST /api/customer/chatbot` | استدعاء Python AI مع سياق المنتجات والخدمات وFAQ وإرجاع intent وبطاقات منظمة |
| قائمة الشكاوى | `GET /api/customer/complaints` | شكاوى العميل مع pagination |
| إنشاء شكوى | `POST /api/customer/complaints` | إنشاء تذكرة وربط الطلب وإشعار الإدارة |
| تفاصيل الشكوى | `GET /api/customer/complaints/{id}` | بيانات التذكرة والحالة |
| حالة الشكوى | `GET /api/customer/complaints/{id}/status` | تحديث خفيف |
| الإشعارات | `GET /api/customer/notifications` | قائمة مرتبة بالأحدث |
| قراءة إشعار | `PUT /api/customer/notifications/{id}/read` | تحديث `read_at` |
| قراءة الكل | `PUT /api/customer/notifications/read-all` | تعليم جميع إشعارات العميل |
| حذف إشعار | `DELETE /api/customer/notifications/{id}` | حذف آمن بملكية العميل |
| حذف الكل | `DELETE /api/customer/notifications` | حذف إشعارات العميل فقط |
| رفع مرفق | `POST /api/customer/uploads` | Multipart، صور وPDF وفيديو ضمن الحجم المسموح |

## قاعدة البيانات

أضيفت Migration `2026_08_14_000008_create_support_communication_tables.php` التي تنشئ `messages` و`complaints` و`admin_notifications` و`faqs` و`chatbot_conversations` و`chatbot_messages`، ثم Migration `2026_08_14_000010_add_ai_metadata_to_chatbot_messages.php` التي تحفظ `intent` و`confidence` و`handoff` و`metadata`. تم الحفاظ على العلاقات مع الطلبات والخدمات والتجار والعملاء وعدم السماح للمستخدم بالوصول إلى محادثة أو شكوى لا تخصه.

## ملفات Flutter الرئيسية

| المسار | الوظيفة |
|---|---|
| `flutter/lib/features/chat/` | نموذج، خدمة، Controller، وشاشة Chat |
| `flutter/lib/features/chatbot/` | نموذج، خدمة، Controller، وشاشة ChatBot |
| `flutter/lib/features/complaints/` | نموذج، خدمة، Controller، وشاشة Complaint |
| `flutter/lib/features/notifications/` | نموذج، خدمة، Controller، وشاشة Notifications |
| `flutter/lib/core/network/api_client.dart` | دعم JSON وMultipart مع Sanctum Bearer |
| `flutter/lib/aurexsafe_integration_example.dart` | ربط المسارات وتمرير معرفات deep link |

تمت إضافة `file_picker` إلى `pubspec.yaml` لدعم اختيار الصور والملفات من الجهاز.

## Python AI Service

يوجد المصدر في `python/chatbot_ai/` ويعمل عبر FastAPI. لا يتصل به Flutter مباشرة؛ Laravel يستدعي `POST /v1/chatbot/respond` بمفتاح خدمة داخلي. يدعم العقد `reply` و`intent` و`card_type` و`cards` و`handoff` و`confidence`. يمكن تشغيله محليًا بنمط `AI_MOCK_MODE=true`، أو ربطه بمزود OpenAI-compatible عبر إعدادات Python server-side فقط. تفاصيل المعمارية موجودة في `CHATBOT_PYTHON_ARCHITECTURE_AR.md`.

## التشغيل

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
mkdir -p database
touch database/database.sqlite
php artisan migrate --seed
php artisan storage:link
php artisan serve
```

ثم في مشروع Flutter:

```bash
cd flutter
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

لرفع المرفقات يجب أن يكون `storage:link` منفذًا وأن يكون القرص العام مضبوطًا في `.env` حسب بيئة التشغيل.

## الاختبارات والتحقق

نجحت اختبارات Laravel بعدد **11 اختبارًا و109 assertions**، ويغطي اختبار الدعم فتح Chat، إرسال رسالة، استدعاء ChatBot مع intent والبطاقات، إنشاء شكوى، إشعارات الإدارة والعميل، قراءة الإشعار، وتحديد الكل كمقروء. كما نجحت اختبارات Python بعدد **3 اختبارات**، وPHP lint، وتحليل Tree-sitter Dart، وتدقيق imports والرموز والمسارات لـ **20 ملف Dart** خاص بالدفعة.

بيئة التنفيذ الحالية لا تحتوي على Flutter SDK، ولذلك لم يتم تشغيل `flutter pub get` أو `flutter analyze` مباشرة. تم تشغيل محلل Dart مستقل فعليًا وتدقيق العقود والمسارات، ويجب تنفيذ أمرَي Flutter في بيئة التطوير قبل الدمج النهائي.
