# AurexSafe ChatBot — Python AI Architecture

تم اعتماد أن **ChatBot ليس منطقًا داخل Laravel**، بل خدمة ذكاء اصطناعي مستقلة مكتوبة بلغة Python. يبقى Flutter واجهة العميل، ويبقى Laravel هو الـBackend العام الذي يدير المصادقة والصلاحيات وسجل المحادثات والبيانات التجارية، بينما تتولى Python فهم النية وصياغة الرد المنظم.

## توزيع المسؤوليات

| الطبقة | المسؤوليات |
|---|---|
| Flutter Customer | عرض المحادثة، إرسال رسالة العميل، عرض الرد، عرض بطاقات المنتجات والخدمات، فتح تفاصيل المنتج أو الخدمة، والتحويل إلى Chat مع التاجر عند الحاجة |
| Laravel API | Sanctum authentication، التحقق من ملكية العميل، rate limiting، إنشاء سجل المحادثة والرسالة، تجهيز السياق التجاري، استدعاء Python، حفظ رد البوت، وإرجاع عقد موحد لـFlutter |
| Python AI Service | تحليل النية، فهم اللغة العربية، اختيار مسار البحث، صياغة رد مناسب، تحديد نوع البطاقات، واقتراح التحويل إلى دعم بشري |
| Database | حفظ `chatbot_conversations` و`chatbot_messages` ومراجع المنتجات أو الخدمات، دون حفظ مفاتيح الذكاء الاصطناعي في تطبيق العميل |

## التدفق المعتمد

```text
Flutter
  │ POST /api/customer/chatbot
  ▼
Laravel API
  ├── يتحقق من Sanctum والعميل
  ├── يحفظ رسالة العميل
  ├── يجهز سياق المنتجات والخدمات وFAQ
  └── يستدعي Python داخليًا
          │ POST /v1/chatbot/respond
          ▼
      Python AI Service
          ├── intent classification
          ├── Arabic response generation
          ├── structured cards
          └── human handoff decision
          │
          ▼
Laravel API
  ├── يحفظ رد البوت
  ├── يضع reference_type وreference_id عند الحاجة
  └── يعيد JSON موحدًا إلى Flutter
```

## عقد Python الداخلي

يرسل Laravel إلى Python طلبًا داخليًا مثل:

```json
{
  "request_id": "uuid",
  "locale": "ar",
  "message": "أريد كاميرات مراقبة للمنزل",
  "conversation": [
    {"sender": "customer", "body": "أريد كاميرات مراقبة للمنزل"}
  ],
  "context": {
    "products": [],
    "services": [],
    "faqs": []
  }
}
```

ويعيد Python استجابة منظمة لا تعتمد Flutter على نص حر لتحليلها:

```json
{
  "reply": "وجدت لك منتجات مناسبة، اختر منتجًا لعرض التفاصيل.",
  "intent": "product_search",
  "card_type": "product",
  "cards": [
    {
      "id": 12,
      "type": "product",
      "name": "كاميرا مراقبة داخلية",
      "price": 120,
      "currency": "SAR",
      "image_url": "https://example.test/product.jpg",
      "vendor_name": "AurexSafe Store"
    }
  ],
  "handoff": false,
  "confidence": 0.94
}
```

## النوايا الأساسية

يدعم الإصدار الأول نوايا البحث عن منتج، البحث عن خدمة، سؤال FAQ، متابعة الطلب، سؤال عن الحساب أو استخدام التطبيق، طلب التواصل مع تاجر، ورسالة غير مفهومة. يجب أن يعيد Python `intent` و`confidence` دائمًا، وأن يستخدم fallback آمنًا عندما تكون الثقة منخفضة أو تكون الخدمة غير متاحة.

## الأمان والتشغيل

لا يتصل Flutter بخدمة Python مباشرة. خدمة Python لا تكون public، ويستدعيها Laravel عبر شبكة داخلية أو مفتاح خدمة محفوظ في server environment. لا يرسل Laravel كلمة مرور العميل أو Sanctum token إلى Python؛ يرسل هوية داخلية محدودة وسياقًا تجاريًا ضروريًا فقط. يجب وضع مهلة قصيرة للطلب، rate limit على endpoint العميل، وتسجيل `request_id` دون تسجيل الرسائل الحساسة في logs.

تُبنى الخدمة باستخدام FastAPI وPydantic، ويُحمل مزود نموذج الذكاء الاصطناعي من environment variables في Python فقط. عند تعطل Python، يعيد Laravel رد fallback محدودًا أو يحول العميل إلى Chat مع التاجر بدل إظهار خطأ تقني.

## قاعدة مهمة

الخدمة الحالية التي كانت تنفذ keyword matching داخل Laravel تعتبر **fallback مؤقتًا** وليست ChatBot النهائي. عند تنفيذ Python integration يجب نقل قرار النية وصياغة الرد إلى Python، مع إبقاء Laravel مسؤولًا عن البيانات والصلاحيات والتخزين وواجهة Flutter.
