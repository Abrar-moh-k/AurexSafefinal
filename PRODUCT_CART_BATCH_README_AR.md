# AurexSafe Customer — Product Details وShopping Cart

تم تنفيذ دفعة مترابطة من تطبيق العميل تشمل **Product Details** و**Shopping Cart**، مع ربطها ببيانات المنتجات والتجار والتصنيفات والسلة في Laravel، وربطها فعليًا مع Home وCategories وSearch.

## التدفق

```text
Home / Categories / Search
          ↓
Product Details
      ├── Add To Cart → Shopping Cart
      ├── Buy Now → Checkout placeholder
      ├── Related Product → Product Details
      └── Vendor Store → Vendor Store placeholder

Shopping Cart
      ├── Continue Shopping → Search
      └── Proceed To Checkout → Checkout placeholder
```

السلة مخصصة للمنتجات فقط. الخدمات لا تدخل في Cart، وسيتم تنفيذ مسار `Service Details → Request Service` في حزمة الخدمات المستقلة.

## Laravel API

| Endpoint | الوظيفة |
|---|---|
| `GET /api/customer/products/{id}` | تفاصيل منتج مع التاجر والتصنيف والمنتجات المشابهة |
| `GET /api/customer/cart` | جلب سلة العميل وحساب الملخص |
| `POST /api/customer/cart` | إضافة منتج مع التحقق من الموافقة والمخزون |
| `PUT /api/customer/cart/{item}` | تعديل كمية عنصر في السلة مع فحص المخزون |
| `DELETE /api/customer/cart/{item}` | حذف عنصر من سلة العميل |
| `POST /api/customer/cart/apply-coupon` | تطبيق الكوبون التجريبي `SAFE10` |

جميع المسارات محمية بـ Sanctum و`role:customer`. لا يعتمد الـBackend على `customer_id` القادم من التطبيق؛ بل يحدد العميل من Bearer Token.

## قاعدة البيانات

أُضيفت migration `2026_08_14_000005_add_product_inventory_and_create_carts.php` وتحتوي على:

| الجدول/التغيير | الاستخدام |
|---|---|
| `products.stock_quantity` | التحقق من الكمية المتوفرة |
| `products.sku` | رقم المنتج في شاشة التفاصيل |
| `products.images` | معرض صور المنتج |
| `products.specifications` | المواصفات الديناميكية |
| `carts` | سلة واحدة لكل عميل |
| `cart_items` | المنتجات والكميات والأسعار وقت الإضافة |

يتم حفظ `unit_price` داخل `cart_items`، مع تحديثه إلى السعر الحالي عند تعديل الكمية، ويُحسب `subtotal` و`shipping` و`tax` و`discount` و`total` من الـBackend.

## Flutter files

```text
flutter/lib/features/product_details/
├── controllers/product_details_controller.dart
├── models/product_details.dart
├── screens/product_details_screen.dart
└── services/product_details_service.dart

flutter/lib/features/cart/
├── controllers/cart_controller.dart
├── models/cart_model.dart
├── screens/cart_screen.dart
└── services/cart_service.dart
```

كما تم توسيع `ApiClient` لدعم GET وPOST وPUT وDELETE، وتحديث `AppRoutes` وملف `aurexsafe_integration_example.dart` لفتح الشاشات الفعلية.

## بيانات التجربة

بعد تشغيل `php artisan migrate:fresh --seed`، يتوفر المنتج:

```text
Powder Fire Extinguisher 6kg
SKU: FE-ABC-6KG
Price: 45 SAR
Stock: 20
```

والكوبون التجريبي:

```text
SAFE10
```

## حالات السلة

تدعم الشاشة الحالات التالية: سلة فارغة، تحميل، خطأ شبكة، تعديل الكمية، حذف عنصر، كمية تتجاوز المخزون، تطبيق كوبون، ملخص الطلب، والانتقال إلى Checkout. إذا تجاوزت الكمية `stock_quantity`، يعيد Laravel استجابة `422` ولا يسمح بإتمام التعديل.

## التشغيل

من Laravel:

```bash
composer install
cp .env.example .env
php artisan key:generate
mkdir -p database
touch database/database.sqlite
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000
```

من Flutter:

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

سيتم تنفيذ شاشة Checkout في الحزمة التالية، ولذلك فهي الآن وجهة مسجلة ومحددة وليست جزءًا من هذه الدفعة.
