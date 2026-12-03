# AurexSafe Customer Browse Batch

تم تنفيذ دفعة مترابطة من تطبيق العميل تشمل **Home وCategories وSearch**، مع Laravel REST API وقاعدة بيانات قابلة للزرع ببيانات تجريبية. الهدف من هذه الدفعة أن تكون قابلة للدمج والتجربة، وليست مجرد شاشات ثابتة.

## التدفق

```text
Login
  ↓
Home
  ├── Categories → Search results by category
  ├── Search → Product Details / Service Details
  ├── Featured Product → Product Details placeholder
  ├── Featured Service → Service Details placeholder
  ├── ChatBot → ChatBot placeholder
  ├── Cart → Cart placeholder
  ├── Notifications → Notifications placeholder
  ├── Chat → Chat placeholder
  └── Profile → Profile placeholder
```

تم تسجيل المسارات اللاحقة في `AppRoutes` حتى لا تنكسر روابط Home. الشاشات التفصيلية غير منفذة في هذه الدفعة فقط، ولذلك تبقى placeholders إلى حين تنفيذ حزمها الفعلية.

## Laravel endpoints

| Endpoint | الاستخدام |
|---|---|
| `GET /api/customer/home` | يعيد profile والتصنيفات والمنتجات والخدمات المعتمدة وعدد الإشعارات والمحادثات غير المقروءة |
| `GET /api/customer/profile` | يعيد بيانات العميل المسجل |
| `GET /api/customer/categories` | يعيد التصنيفات النشطة مع أعداد المنتجات والخدمات المعتمدة |
| `GET /api/customer/categories?q=cctv` | يبحث داخل التصنيفات |
| `GET /api/customer/search?q=helmet` | بحث عام في المنتجات والخدمات والتجار |
| `GET /api/customer/search?q=camera&type=product` | بحث في المنتجات فقط |
| `GET /api/customer/search?category_id=3` | عرض عناصر تصنيف محدد حتى دون كلمة بحث |
| `GET /api/customer/notifications/unread-count` | عدد الإشعارات غير المقروءة |
| `GET /api/customer/chat/unread-count` | عدد الرسائل غير المقروءة |

جميع مسارات التصفح محمية بـ Sanctum و`role:customer`، وتُرجع البيانات من قاعدة البيانات وليس من قوائم ثابتة داخل Flutter.

## قاعدة البيانات

أُضيفت الجداول التالية في migration واحدة:

| الجدول | الغرض |
|---|---|
| `vendors` | بيانات المتجر وملكيته |
| `categories` | التصنيفات النشطة وترتيبها وأيقونتها |
| `products` | المنتجات والأسعار والصور والتقييمات والحالة |
| `services` | الخدمات والأسعار ووحدة التسعير والتقييمات والحالة |
| `customer_notifications` | عداد إشعارات العميل |
| `chat_threads` | عداد المحادثات غير المقروءة |

تظهر للعميل المنتجات والخدمات ذات `status = approved` والتصنيفات ذات `status = active` فقط.

## Flutter files

```text
flutter/lib/features/home/
├── controllers/home_controller.dart
├── models/home_data.dart
├── screens/home_screen.dart
├── services/home_service.dart
└── widgets/
    ├── catalog_card.dart
    └── customer_bottom_navigation.dart

flutter/lib/features/categories/
├── controllers/categories_controller.dart
├── screens/categories_screen.dart
└── services/categories_service.dart

flutter/lib/features/search/
├── controllers/search_controller.dart
├── screens/search_screen.dart
└── services/search_service.dart
```

تمت إضافة models مشتركة في `flutter/lib/models`، وإضافة `pubspec.yaml` و`lib/main.dart` حتى يمكن تشغيل الحزمة داخل مشروع Flutter بعد تنفيذ `flutter pub get`.

## تشغيل Laravel

من مجلد `backend`:

```bash
cp .env.example .env
php artisan key:generate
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

للتجربة على Android Emulator يكون عنوان Flutter الافتراضي:

```text
http://10.0.2.2:8000/api
```

ولجهاز حقيقي يجب تغيير `API_BASE_URL` إلى عنوان LAN الخاص بالحاسوب الذي يشغل Laravel.

## تشغيل Flutter

من مجلد `flutter`:

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

قبل التشغيل يجب وضع شعار AurexSafe في:

```text
flutter/assets/branding/aurexsafe_logo.png
```

وهو موجود داخل حزمة الدمج الحالية.

## حالات التشغيل المدعومة

تعرض Home حالات Loading وError وEmpty، وتدعم Pull to Refresh. تعرض Categories شبكة ديناميكية وبحثًا داخليًا. تعرض Search حالات Initial وLoading وResults وNo Results وNetwork Error، وتدعم النوع والفرز والنتائج المقسمة إلى صفحات.

لم يتم تنفيذ Product Details وService Details وNotifications وChat وChatBot وCart وProfile في هذه الدفعة؛ تم تسجيل وجهاتها فقط حتى يبقى الربط صحيحًا إلى أن تُنفذ كل شاشة في حزمة مستقلة.
