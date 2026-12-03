# AurexSafe Flutter Navigation Contract

تم اعتماد قاعدة تنقّل موحّدة لتطبيق Customer: لا تُسلَّم أي شاشة بدون تحديد مصدرها، مساراتها التالية، وحالة الرجوع منها. جميع أسماء المسارات محفوظة في `flutter/lib/core/routes/app_routes.dart`.

## التدفق الحالي

```text
Splash
  ├── Token valid → Home
  └── Token invalid → Login

Login
  ├── Success → Home
  ├── Create New Account → Register
  └── Forgot Password → Forgot Password

Forgot Password
  ├── Valid email → Reset link sent; email link opens Reset Password
  └── Back → Login

Reset Password
  ├── Valid token and new password → Login
  ├── Invalid/expired token → Error on current screen
  └── Back → Login

Register
  ├── Success → Login
  ├── Already have an account → Login
  └── Back → Login

Home
  ├── Categories → Categories
  ├── Search → Search
  ├── Featured Product → Product Details
  ├── Featured Service → Service Details
  └── Bottom Navigation → Categories / ChatBot / Cart / Profile

Categories
  ├── Search icon → Search
  └── Select category → Search filtered by category

Search
  ├── Product result → Product Details
  ├── Service result → Service Details
  └── Bottom Navigation → Home / Categories / Chat / Profile
```

## جدول الربط

| الشاشة | مصدر الدخول | الإجراء | الوجهة |
|---|---|---|---|
| Splash | App launch | Token valid | `Home` |
| Splash | App launch | Token missing/invalid | `Login` |
| Login | Splash أو Register | Login success | `Home` |
| Login | Customer Login | Create New Account | `Register` |
| Login | Customer Login | Forgot Password | `Forgot Password` |
| Forgot Password | Login | Reset link sent | `Reset Password` through email link |
| Forgot Password | Login | Back | `Login` |
| Reset Password | Forgot Password email link | Password updated | `Login` |
| Reset Password | Forgot Password email link | Invalid token | Current screen with error |
| Reset Password | Forgot Password email link | Back | `Login` |
| Register | Login | Registration success | `Login` |
| Register | Login | Already have an account | `Login` |
| Register | Login | Back | `Login` |
| Home | Login/Splash | Categories | `Categories` |
| Home | Login/Splash | Search | `Search` |
| Home | Login/Splash | Product card | `Product Details` |
| Home | Login/Splash | Service card | `Service Details` |
| Categories | Home/Bottom Navigation | Select category | `Search` with `categoryId` |
| Categories | Categories | Search icon | `Search` |
| Search | Home/Categories | Product result | `Product Details` |
| Search | Home/Categories | Service result | `Service Details` |

## قاعدة التنفيذ للمراحل القادمة

عند إنشاء أي شاشة جديدة، يجب أن تحتوي على navigation callbacks حقيقية للمسارات التالية في مخططها، وأن تُسجل في `MaterialApp.routes` أو نظام التوجيه المعتمد في المشروع. لا يتم استعمال شاشة placeholder كوجهة نهائية في التسليم إلا للشاشات التي لم يأت دور تنفيذها بعد، وتُستبدل لاحقًا بالشاشة الفعلية دون تغيير عقد المسار.

Home وCategories وSearch أصبحت شاشات فعلية مرتبطة بالـAPI وقابلة للتحديث، بينما Product Details وService Details وNotifications وChat وChatBot وCart وProfile مسجلة كوجهات مؤقتة حتى تنفيذ حزمها التالية.


## تدفق الطلب المنفذ

```text
Cart
  └── متابعة الشراء → Checkout

Checkout
  ├── تحميل Cart + Profile من Laravel API → عرض البيانات الديناميكية
  ├── تعديل عنوان التوصيل والدفع عند الاستلام
  ├── تأكيد الطلب بنجاح → Order Tracking
  └── فشل التحقق أو الإنشاء → رسالة خطأ على الشاشة مع البقاء في Checkout

Order Tracking
  ├── تحميل تفاصيل الطلب من Laravel API → رقم الطلب، المنتجات، المجموع، العنوان، والتاجر
  ├── تحديث الحالة → GET /api/customer/orders/{id}/status
  ├── الدردشة مع التاجر → Chat placeholder الحالي مع orderId
  ├── تقديم شكوى → Complaint placeholder الحالي مع orderId وorderNumber
  └── رجوع → Checkout أو الشاشة السابقة
```

## جدول تدفق الطلب

| الشاشة | مصدر الدخول | الإجراء | الوجهة أو واجهة API |
|---|---|---|---|
| Cart | Home/Bottom Navigation | متابعة الشراء | `Checkout` مع `cartId` |
| Checkout | Cart | تحميل بيانات السلة والملف الشخصي | `GET /api/customer/cart` و`GET /api/customer/profile` بالتوازي |
| Checkout | Cart | تأكيد الطلب | `POST /api/customer/orders` |
| Checkout | Checkout API | إنشاء ناجح | `Order Tracking` مع `orderId` |
| Checkout | Checkout API | فشل التحقق أو الشبكة | نفس الشاشة مع رسالة خطأ وإتاحة إعادة المحاولة |
| Order Tracking | Checkout | تحميل التفاصيل | `GET /api/customer/orders/{id}` |
| Order Tracking | Order Tracking | تحديث الحالة | `GET /api/customer/orders/{id}/status` |
| Order Tracking | Order Tracking | الدردشة مع التاجر | `Chat` placeholder مع `orderId` |
| Order Tracking | Order Tracking | تقديم شكوى | `Complaint` placeholder مع `orderId` و`orderNumber` |

تم تنفيذ Checkout وOrder Tracking كشاشتين فعليتين مرتبطتين بعقود Laravel API. أما Chat وComplaint فهما وجهتان مؤقتتان مقصودتان إلى أن يتم تنفيذ دفعاتهما، مع تمرير معرف الطلب حتى لا يتغير عقد التنقل لاحقًا.


## تدفق الخدمات المنفذ

```text
Home / Categories / Search
  └── اختيار خدمة → Service Details

Service Details
  ├── تحميل تفاصيل الخدمة والخدمات المشابهة من Laravel API
  ├── الدردشة مع التاجر → Chat placeholder مع vendorId
  └── طلب الخدمة → Request Service

Request Service
  ├── كتابة تفاصيل الطلب
  ├── اختيار التاريخ والفترة المتاحة
  ├── إرسال الطلب → POST /api/customer/service-requests
  └── إنشاء ناجح → Service Request Tracking مع requestId

Service Request Tracking
  ├── تحميل التفاصيل → GET /api/customer/service-requests/{id}
  ├── تحديث الحالة → GET /api/customer/service-requests/{id}/status
  ├── الدردشة مع التاجر → Chat placeholder
  ├── تقديم شكوى → Complaint placeholder
  └── عند اكتمال الخدمة → PUT /api/customer/service-requests/{id}/confirm
```

## جدول مسارات الخدمات

| الشاشة | الإجراء | الواجهة أو الوجهة |
|---|---|---|
| Service Details | فتح الخدمة | `GET /api/customer/services/{id}` |
| Service Details | فتح خدمة مشابهة | `Service Details` مع `serviceId` جديد |
| Service Details | طلب الخدمة | `Request Service` مع `serviceId` |
| Request Service | إرسال التفاصيل والموعد | `POST /api/customer/service-requests` |
| Request Service | إنشاء ناجح | `Service Request Tracking` مع `requestId` |
| Service Request Tracking | تحميل التفاصيل | `GET /api/customer/service-requests/{id}` |
| Service Request Tracking | تحديث الحالة | `GET /api/customer/service-requests/{id}/status` |
| Service Request Tracking | تأكيد الاستلام | `PUT /api/customer/service-requests/{id}/confirm` |
| Service Request Tracking | الدردشة | `Chat` placeholder مع `vendorId` و`serviceRequestId` |
| Service Request Tracking | الشكوى | `Complaint` placeholder مع `serviceRequestId` و`requestNumber` |

تظل الخدمات منفصلة عن Shopping Cart؛ لا يتم إضافة Service إلى السلة، بل يتم إنشاء Service Request مستقل يحتوي على الوصف والموعد وحالة التنفيذ والتأكيد النهائي.


## تدفق التواصل والدعم المنفذ

```text
Home / Product Details / Service Details / Order Tracking / Service Tracking
  ├── Chat → فتح أو إنشاء محادثة مع التاجر
  ├── ChatBot → مساعد AurexSafe وبطاقات منتجات وخدمات
  ├── Complaint → شكوى مرتبطة اختياريًا بطلب منتج أو خدمة
  └── Notifications → مركز الإشعارات والانتقال العميق
```

| المرجع | الشاشة المقصودة |
|---|---|
| `order` | `Order Tracking` مع `orderId` |
| `service_request` | `Service Request Tracking` مع `requestId` |
| `chat` | `Chat` مع `threadId` و`vendorId` عند توفرهما |
| `complaint` | `Complaint` مع `complaintId` أو مرجع الطلب |

يُحفظ Chat في `chat_threads` و`messages`، ويُحفظ ChatBot في `chatbot_conversations` و`chatbot_messages`. أما الشكاوى فتُحفظ في `complaints` مع `admin_notifications` و`customer_notifications`. جميع هذه الوظائف منفصلة عن Shopping Cart، وتعمل من خلال Backend موحد وصلاحيات Sanctum.


## تدفق الحساب والإعدادات المنفذ

```text
Bottom Navigation → Profile
  ├── تعديل الملف الشخصي → PUT /api/customer/profile
  ├── تغيير الصورة → POST /api/customer/profile/image
  ├── الإشعارات → Notifications
  ├── الشكاوى → Complaint
  ├── الإعدادات → Settings
  └── تسجيل الخروج → Customer Login

Settings
  ├── تغيير كلمة المرور → POST /api/customer/settings/change-password
  ├── إشعارات الطلبات والخدمات والعروض والمحادثات → PUT /api/customer/settings
  ├── اللغة والوضع الداكن → PUT /api/customer/settings
  ├── تسجيل الخروج من جميع الأجهزة → POST /api/customer/settings/logout-all
  └── حذف الحساب بعد تأكيد كلمة المرور → DELETE /api/customer/account
```

تعتمد شاشة Profile على `GET /api/customer/profile` الذي يعيد بيانات العميل، إحصاءات طلبات المنتجات والخدمات والشكاوى والمفضلة، وعدد الإشعارات غير المقروءة. وتعتمد Settings على `GET /api/customer/settings` مع فصل التفضيلات داخل جدول `user_settings` عن البيانات الأساسية للمستخدم.


## ChatBot Python AI Service

```text
Flutter ChatBot
  ↓ POST /api/customer/chatbot
Laravel: Auth + Context + Persistence
  ↓ internal POST /v1/chatbot/respond
Python AI Service
  ↓ reply + intent + cards + confidence + handoff
Laravel
  ↓ JSON موحد
Flutter: عرض الرد أو فتح Product/Service Details أو Complaint
```

لا يتصل Flutter بخدمة Python مباشرة. Laravel هو نقطة الدخول الوحيدة ويضمن هوية العميل، ويجهز السياق التجاري، ويحفظ رسائل العميل والبوت وmetadata الخاصة بالنية والثقة والبطاقات. عند `handoff=true` يظهر للعميل مسار تقديم الشكوى أو الدعم.
