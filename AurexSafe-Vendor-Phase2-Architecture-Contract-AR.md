# المرحلة الثانية — المعمارية والعقود المشتركة لتطبيق AurexSafe Vendor

## 1. هدف الوثيقة

هذه الوثيقة تثبت العقد الفني الذي سيُبنى عليه تطبيق التاجر قبل تنفيذ شاشات Flutter أو migrations جديدة. الهدف هو منع بناء واجهة منفصلة عن Backend، ومنع تكرار منطق Customer وAdmin، وضمان أن التاجر يعمل داخل نفس منظومة AurexSafe مع عزل كامل للصلاحيات والبيانات.

## 2. المعمارية المعتمدة

```text
┌──────────────────┐       HTTPS / JSON        ┌─────────────────────────────┐
│  Flutter Vendor  │ ────────────────────────▶ │     Laravel REST API        │
│  Flutter Customer│ ────────────────────────▶ │ Auth + RBAC + Domain Logic   │
│  Flutter Admin   │ ────────────────────────▶ │ Validation + Audit + Events  │
└──────────────────┘                           └──────────────┬──────────────┘
                                                             │
                                      ┌──────────────────────┼──────────────────────┐
                                      ▼                      ▼                      ▼
                               Database / ORM          File Storage          Python AI
                               users/vendors           Images/Documents      Chatbot
                               orders/messages         Product Assets        Internal only
```

التطبيقات الثلاثة لا تتصل ببعضها مباشرة ولا تتصل بقاعدة البيانات. Laravel هو نقطة التحكم الوحيدة في المصادقة، والصلاحيات، وملكية البيانات، وانتقالات الحالات، والإشعارات، والتدقيق. خدمة Python لا تُستدعى من Flutter، بل يستدعيها Laravel بعد تجهيز سياق محدود والتحقق من المستخدم.

## 3. حدود المسؤوليات

| الطبقة | مسؤوليتها | ما لا تقوم به |
|---|---|---|
| Flutter Vendor | عرض البيانات، النماذج، التحقق الأولي، التنقل، التخزين الآمن للتوكن، وإظهار الحالات | لا تحدد `vendor_id`، ولا تعتمد حالة Approved محليًا، ولا تنفذ عمليات مالية مباشرة |
| Laravel API | المصادقة، RBAC، تحديد التاجر من التوكن، التحقق، قواعد العمل، الاستعلامات، الأحداث، الإشعارات، والتدقيق | لا يعتمد على قيمة ملكية يرسلها التطبيق |
| Database | حفظ الحساب والمتجر والمنتجات والخدمات والطلبات والرسائل والقيود والعلاقات | لا تُستخدم مباشرة من Flutter أو Python |
| Python AI | تحليل السؤال وإرجاع رد منظم ومحدود بالسياق | لا يغير حالة طلب، ولا يعتمد منتجًا، ولا يعدل محفظة أو عمولة، ولا يتجاوز Laravel |
| Admin | اعتماد التاجر والمنتجات والخدمات، إدارة الحالات، العمولة، النزاعات، والسحب | لا يُستبدل بمنطق داخل تطبيق Vendor |

## 4. الهوية والصلاحيات

### 4.1 هوية الحساب

سيبقى جدول `users` هو مصدر هوية الدخول، وسيبقى `vendors` هو مصدر بيانات المتجر. العلاقة الرسمية هي:

```text
users.id = vendors.user_id
users.role = vendor
vendors.id = products.vendor_id
vendors.id = services.vendor_id
vendors.id = orders.vendor_id عند الحاجة
vendors.id = service_requests.vendor_id
```

عند إنشاء حساب Vendor يجب إنشاء `users` و`vendors` داخل transaction واحدة. إذا فشل إنشاء المتجر أو فشل التحقق، يجب rollback وعدم ترك مستخدم Vendor بلا متجر.

### 4.2 الصلاحيات

سيستخدم Vendor guard الحالي `auth:sanctum` مع middleware `role:vendor`. لا نحتاج دورًا منفصلًا لكل شاشة في النسخة الأولى؛ ملكية البيانات تُفرض داخل Controller/Query Policy، وتكون الصلاحيات التشغيلية الأساسية:

| الصلاحية المنطقية | التطبيق |
|---|---|
| `vendor.authenticated` | الحساب يحمل توكن Sanctum صالحًا ودور `vendor` |
| `vendor.active` | يسمح بالعمليات التشغيلية مثل المنتجات والطلبات |
| `vendor.profile.manage` | تعديل بيانات المتجر المسموح بها |
| `vendor.catalog.manage` | إضافة وتعديل وإخفاء منتجات وخدماته فقط |
| `vendor.orders.manage` | قراءة طلباته وتحديث الحالات المسموحة |
| `vendor.chat.use` | قراءة وإرسال رسائل محادثاته فقط |
| `vendor.finance.view` | قراءة الأرباح والمحفظة والعمولات |
| `vendor.withdrawal.request` | إنشاء طلب سحب وفق الرصيد والسياسة |

الحساب `pending` يستطيع قراءة حالة الطلب أو استكمال بياناته فقط، ولا يستطيع نشر منتجات أو قبول طلبات. الحساب `rejected` يرى سبب الرفض ومسار إعادة التقديم. الحساب `suspended` أو `blocked` يمنع من العمليات ويُسجل سبب الحالة.

## 5. عقد الاستجابة الموحد

### 5.1 نجاح العملية

```json
{
  "success": true,
  "message": "تم تنفيذ العملية بنجاح.",
  "data": {},
  "meta": {},
  "request_id": "uuid"
}
```

`meta` اختياري ويُستخدم للصفحات والإحصائيات. `request_id` يُعاد من Middleware التتبع، ويظهر في سجلات Laravel ورسائل الأخطاء عند الحاجة.

### 5.2 خطأ التحقق

```json
{
  "success": false,
  "message": "يرجى التحقق من البيانات المدخلة.",
  "errors": {
    "email": ["البريد الإلكتروني مستخدم أو غير صحيح."],
    "password": ["كلمة المرور لا تحقق الشروط المطلوبة."]
  },
  "request_id": "uuid"
}
```

### 5.3 أخطاء الصلاحية والحالة

```json
{
  "success": false,
  "message": "لا يسمح لحسابك بتنفيذ هذه العملية في حالته الحالية.",
  "code": "VENDOR_NOT_ACTIVE",
  "status": "pending",
  "request_id": "uuid"
}
```

سيستخدم Flutter `statusCode` و`code` لتحديد التوجيه، وليس تحليل نص الرسالة العربية لتحديد منطق العمل.

## 6. عقد المصادقة والتسجيل المعتمد

### 6.1 تسجيل التاجر

```http
POST /api/vendor/register
Content-Type: application/json
```

الحقول المقترحة:

```json
{
  "owner_name": "أحمد محمد",
  "email": "vendor@example.com",
  "phone": "+967777000111",
  "store_name": "Safe Tech Store",
  "store_description": "متجر متخصص في منتجات الأمن والسلامة التقنية",
  "business_type": "security_devices",
  "city": "صنعاء",
  "address": "العنوان التفصيلي",
  "password": "StrongPassword123!",
  "password_confirmation": "StrongPassword123!",
  "terms_accepted": true
}
```

الاستجابة لا تعطي صلاحية تشغيل كاملة مباشرة:

```json
{
  "success": true,
  "message": "تم إرسال طلب إنشاء حساب التاجر للمراجعة.",
  "data": {
    "vendor": {
      "id": 15,
      "status": "pending",
      "status_label": "بانتظار موافقة الإدارة",
      "store_name": "Safe Tech Store"
    },
    "next_action": "wait_for_admin_review"
  }
}
```

الوثائق وصورة الشعار لا تُرسل ضمن JSON كبير. ستُرفع عبر endpoint آمن مستقل بعد إنشاء الطلب أو عبر multipart في خطوة منفصلة، مع نوع وحجم وامتداد مسموح.

### 6.2 دخول التاجر

```http
POST /api/vendor/login
```

```json
{
  "email": "vendor@example.com",
  "password": "StrongPassword123!"
}
```

الحالات الناتجة:

| حالة الحساب | HTTP | سلوك Flutter |
|---|---:|---|
| بيانات صحيحة والحساب `active` | 200 | حفظ التوكن والانتقال إلى Dashboard |
| الحساب `pending` | 403 أو استجابة حالة موحدة | فتح شاشة انتظار الموافقة |
| الحساب `rejected` | 403 | فتح سبب الرفض وإعادة التقديم |
| الحساب `suspended` | 403 | فتح شاشة الإيقاف والدعم |
| الحساب `blocked` | 403 | منع الدخول وإظهار رسالة أمان |
| بيانات الدخول خاطئة | 401 | عرض خطأ عام دون كشف وجود البريد |

التوكن يُحفظ في `flutter_secure_storage` بمفتاح خاص بالتاجر مثل `aurexsafe_vendor_access_token`، ولا يُخلط مع توكن العميل أو الإدارة.

### 6.3 حالة الجلسة

```http
GET /api/vendor/me
POST /api/vendor/logout
POST /api/vendor/logout-all
```

`GET /api/vendor/me` يعيد المستخدم والمتجر والحالة والإجراءات المتاحة، حتى تستطيع Flutter بناء الواجهة حسب البيانات وليس حسب افتراضات محلية.

### 6.4 استعادة كلمة المرور

سيُعاد استخدام جدول Laravel القياسي `password_reset_tokens` أو يتم توسيعه بعقد موحد بدل إنشاء جدول Vendor منفصل بلا حاجة. الواجهة ستستخدم OTP أو رمزًا مؤقتًا، لكن التخزين سيكون عبر hash للرمز، مع مدة صلاحية قصيرة، ومحاولات محدودة، وإبطال الرمز بعد الاستخدام.

```http
POST /api/vendor/forgot-password
POST /api/vendor/verify-reset-code
POST /api/vendor/reset-password
```

لا يعاد التوكن في الاستجابة النصية أو السجلات، ولا يتم تأكيد وجود البريد عند طلب الاستعادة لتقليل تسريب معلومات الحساب.

## 7. عقد المجالات التشغيلية

### 7.1 Dashboard

```http
GET /api/vendor/dashboard
```

يعيد إحصائيات التاجر الحالي فقط:

```json
{
  "success": true,
  "data": {
    "vendor": {},
    "stats": {
      "products_count": 0,
      "services_count": 0,
      "new_orders_count": 0,
      "pending_service_requests_count": 0,
      "gross_sales": 0,
      "available_balance": 0
    },
    "recent_orders": [],
    "recent_service_requests": [],
    "recent_notifications": []
  }
}
```

لا يكون هذا endpoint بوابة ضخمة لكل بيانات التطبيق؛ البيانات التفصيلية لها endpoints مستقلة.

### 7.2 المنتجات

```http
GET    /api/vendor/products
POST   /api/vendor/products
GET    /api/vendor/products/{product}
PUT    /api/vendor/products/{product}
DELETE /api/vendor/products/{product}
POST   /api/vendor/products/{product}/submit
POST   /api/vendor/products/{product}/visibility
```

قواعد العمل:

- `vendor_id` يؤخذ من المستخدم المصادق عليه.
- المنتج الجديد يبدأ `pending` أو `draft` حسب قرار UX، ولا يمكن للتاجر إرساله `approved`.
- المنتج المرفوض يحتفظ بسبب الرفض ويستطيع التاجر تعديله وإعادة إرساله.
- تعديل السعر أو الوصف أو الصور لمنتج معتمد يعيده إلى المراجعة حسب سياسة Admin.
- الحذف المفضل هو soft delete أو إخفاء المنتج مع الحفاظ على تاريخ الطلبات.

### 7.3 الخدمات

```http
GET    /api/vendor/services
POST   /api/vendor/services
GET    /api/vendor/services/{service}
PUT    /api/vendor/services/{service}
DELETE /api/vendor/services/{service}
POST   /api/vendor/services/{service}/submit
POST   /api/vendor/services/{service}/availability
```

الخدمة ترتبط بـ`vendor_id` و`category_id`، وتبدأ بالمراجعة، ويعاد سبب الرفض في Resource موحد. تعديل البيانات المؤثرة على العميل يعيدها إلى `pending`.

### 7.4 الطلبات

```http
GET /api/vendor/orders
GET /api/vendor/orders/{order}
PUT /api/vendor/orders/{order}/status
```

الانتقالات الأساسية المقترحة:

```text
pending → accepted → preparing → shipped → delivered
pending → rejected
accepted/preparing → cancelled وفق السياسة
أي نزاع → disputes عبر Admin وليس قرارًا حرًا من Flutter
```

سيعيد API الإجراءات المسموحة في كل طلب:

```json
{
  "status": "accepted",
  "available_actions": ["prepare", "cancel"]
}
```

### 7.5 طلبات الخدمات

```http
GET /api/vendor/service-requests
GET /api/vendor/service-requests/{serviceRequest}
PUT /api/vendor/service-requests/{serviceRequest}/status
```

سيتم الحفاظ على Controller الحالي كنواة، مع نقله إلى عقد Resource وTransition موحد، ومنع التاجر من تعديل طلب لا يخصه.

### 7.6 الإشعارات

```http
GET    /api/vendor/notifications
GET    /api/vendor/notifications/{notification}
PUT    /api/vendor/notifications/{notification}/read
PUT    /api/vendor/notifications/read-all
GET    /api/vendor/notifications/unread-count
```

كل إشعار يحتوي على `type` و`reference_id` و`reference_type` أو `deep_link` حتى يستطيع Flutter الانتقال مباشرة إلى Order Details أو Service Details أو Product Details أو Chat.

## 8. عقد المحادثة والشات بوت

### 8.1 محادثة العميل والتاجر

سيتم دعم المسارات التالية:

```http
GET  /api/vendor/chat
GET  /api/vendor/chat/{thread}
POST /api/vendor/chat/{thread}/messages
PUT  /api/vendor/chat/{thread}/read
```

كل استعلام يجب أن يتحقق من أن التاجر عضو في المحادثة. لا يُسمح بإرسال رسالة إلى عميل خارج محادثة مرتبطة بتاجر أو طلب أو طلب خدمة وفق قواعد النظام.

### 8.2 Vendor Chatbot

سيُضاف مسار Laravel وسيط:

```http
GET  /api/vendor/chatbot/history
POST /api/vendor/chatbot
```

طلب Laravel إلى Python سيكون بهذا الشكل:

```json
{
  "request_id": "uuid",
  "locale": "ar",
  "actor": {
    "type": "vendor",
    "user_id": 7,
    "vendor_id": 15
  },
  "message": "ما سبب بقاء المنتج قيد المراجعة؟",
  "conversation": [],
  "context": {
    "vendor": {
      "store_name": "Safe Tech Store",
      "status": "active"
    },
    "orders": [],
    "service_requests": [],
    "products": [],
    "services": [],
    "faqs": []
  }
}
```

سيتم تعديل Pydantic contract ليقبل نوع Actor وسياق Vendor محدودًا، مع إبقاء Python خلف مفتاح خدمة داخلي. لن يُرسل إلى AI ما لا يحتاجه السؤال، ولن تُرسل كلمات المرور أو التوكنات أو بيانات الدفع الحساسة أو وثائق الهوية.

الاستجابة تبقى منظمة:

```json
{
  "reply": "المنتج ينتظر مراجعة الإدارة...",
  "intent": "catalog_review_help",
  "card_type": "text",
  "cards": [],
  "handoff": false,
  "confidence": 0.91,
  "suggested_actions": [
    {"label": "فتح المنتجات المعلقة", "deep_link": "vendor://products?status=pending"}
  ]
}
```

`intent` لا يمنح صلاحية تنفيذ. إذا احتاج التاجر إلى إجراء، يعيد AI رابطًا إرشاديًا فقط، ثم تنفذ Flutter العملية عبر API المحمي.

## 9. نموذج Flutter المقترح

```text
flutter/lib/
├── vendor_main.dart
├── core/
│   ├── network/
│   ├── storage/
│   ├── theme/
│   ├── routing/
│   └── widgets/
└── features/vendor/
    ├── auth/
    ├── shell/
    ├── dashboard/
    ├── products/
    ├── services/
    ├── orders/
    ├── service_requests/
    ├── notifications/
    ├── chat/
    ├── chatbot/
    ├── profile/
    ├── settings/
    └── finance/
```

لن يتم نسخ ApiClient أو TokenStorage. ستُستخدم الطبقات المشتركة، مع TokenStorage بمفتاح Vendor مستقل، وModels typed، وControllers أو Notifiers منفصلة لكل feature. كل شاشة ستحتوي على حالات loading وsuccess وempty وerror وretry.

## 10. الهوية والتنقل

سيتم الحفاظ على بنية الصور المرجعية مع تطبيق الهوية الرسمية للمشروع:

| العنصر | القرار |
|---|---|
| الاتجاه | RTL عربي، مع دعم النصوص الإنجليزية داخل SKU والبريد دون كسر الاتجاه |
| اللون الأساسي | `#0F4C81` |
| لون الإجراء | `#F39C12` |
| الخلفية | أبيض ورمادي فاتح للسطوح |
| الخط | Poppins حسب إعداد المشروع |
| المصادقة | Splash → Login/Register/Forgot/Reset → حالة الحساب |
| التطبيق النشط | Dashboard، الطلبات، المنتجات، الخدمات، المحادثات، الحساب |
| التنقل العميق | عبر نوع الإشعار و`deep_link` لا عبر فهارس ثابتة |

## 11. خطة Migrations المنطقية قبل التنفيذ

لن تُنشأ migrations عشوائية. سيتم تقسيمها إلى وحدات:

1. توسيع `vendors` ببيانات المتجر الضرورية، مع فهارس وقيود مناسبة.
2. إضافة بيانات قبول الشروط وبيانات مراجعة التسجيل عند الحاجة.
3. توحيد أو توسيع رمز استعادة كلمة المرور مع hash وانتهاء وصرف لمرة واحدة.
4. إضافة إعدادات Vendor فقط إذا لم تكفِ الجداول الحالية.
5. إضافة الحقول اللازمة لتتبع حالات الطلبات والرسائل إن كانت غير موجودة.
6. إضافة أي metadata للشات بوت مع عدم حفظ الأسرار أو السياق الحساس.

كل migration ستُختبر على `migrate:fresh --seed`، وستُضاف اختبارات Feature قبل اعتمادها.

## 12. قرار المرحلة الثانية

تم تثبيت المعمارية التالية كمرجع تنفيذ:

- Laravel هو الوسيط الوحيد بين التطبيقات والبيانات.
- المستخدم والتاجر كيانان مرتبطان داخل transaction.
- كل Vendor endpoint محمي بـ`auth:sanctum` و`role:vendor` وملكية المورد.
- كل منتج أو خدمة جديدة تمر بالمراجعة قبل الظهور للعميل.
- الشات بين العميل والتاجر منفصل عن Chatbot، وكلاهما يمر عبر Laravel.
- Python AI يقدّم إرشادًا منظمًا ولا ينفذ عمليات حساسة.
- Flutter يستخدم APIs typed وعقد أخطاء موحدًا وdeep links تعتمد على المعرفات لا الفهارس.

## 13. بوابة الانتقال إلى المرحلة الثالثة

قبل الانتقال إلى تنفيذ التسجيل والمصادقة، يجب اعتماد هذه القرارات التنفيذية:

| القرار المطلوب | الاقتراح المعتمد في الوثيقة |
|---|---|
| هل يستطيع التاجر تسجيل الدخول قبل الموافقة؟ | لا؛ يرى شاشة حالة الطلب فقط |
| هل إنشاء User وVendor يتم معًا؟ | نعم، داخل transaction واحدة |
| هل يظهر المنتج أو الخدمة قبل اعتماد Admin؟ | لا |
| هل يتصل Flutter بPython مباشرة؟ | لا؛ Laravel وسيط إلزامي |
| هل يملك Chatbot صلاحية تنفيذ العمليات؟ | لا، إرشاد وdeep links فقط |
| هل يكون لكل تطبيق توكن مستقل؟ | نعم، مفاتيح تخزين مستقلة مع نفس Sanctum backend |
| هل يستخدم Reset Password جدولًا مستقلًا؟ | لا مبدئيًا؛ إعادة استخدام/توحيد نظام Laravel الحالي مع OTP آمن |

بعد تثبيت هذه العقود، تكون المرحلة التالية هي تنفيذ **Vendor Authentication وRegistration وForgot/Reset Password وAccount Status** مع اختبارات Backend أولًا ثم شاشات Flutter المطابقة للصور المرجعية.
