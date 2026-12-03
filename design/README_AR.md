# تسليم التصميم — AurexSafe (ملفات جاهزة للاستيراد إلى Figma)

لا يمكن لهذه الجلسة إنشاء ملف Figma مباشرة (الموصّل للقراءة والتعليق فقط)، لذلك التسليم هنا ملفات حقيقية تُستورد إلى Figma وتصبح طبقات متجهية قابلة للتحرير — لا صور مسطّحة.

## المحتوى

| الملف | المقاس | يمثّل |
|---|---|---|
| `figma-frames/delivery-01-home-shift.svg` | 390×844 | لوحة المندوب: مفتاح الوردية، مؤشرات اليوم، المهام المسندة |
| `figma-frames/delivery-02-documents.svg` | 390×844 | الوثائق والتوثيق: حالة كل وثيقة، سبب الرفض، إعادة الرفع |
| `figma-frames/delivery-03-wallet-payout.svg` | 390×844 | المحفظة: القابل للسحب، الرسوم 1%، أقل مبلغ 20 ر.س، سجل التحويلات |
| `figma-frames/delivery-04-settings.svg` | 390×844 | الإعدادات: المظهر، حجم الخط بأربع درجات، الخصوصية، الأجهزة |
| `figma-frames/customer-01-sessions.svg` | 390×844 | الأجهزة والجلسات: الجلسة الحالية، إنهاء جلسة، الخروج من الكل |
| `figma-frames/customer-02-settings.svg` | 390×844 | إعدادات العميل: المظهر، شريط حجم الخط، بنود الحساب |
| `figma-frames/customer-03-legal.svg` | 390×844 | سياسة الخصوصية: بنود قابلة للفتح + تنبيه «بانتظار بيانات المشغّل» |
| `figma-frames/vendor-01-onboarding-hub.svg` | 390×844 | اعتماد المنشأة: نسبة الاكتمال والخطوات التسع |
| `figma-frames/vendor-02-documents-vault.svg` | 390×844 | خزنة الوثائق: مرفوعة/قيد المراجعة/مطلوبة/اختيارية |
| `figma-frames/admin-02-permission-matrix.svg` | 1440×900 | مصفوفة الصلاحيات: وحدات×أدوار، دور Super Admin مقفل للعرض، تأكيد للصلاحيات الحساسة |
| `figma-frames/admin-01-delivery-ops.svg` | 1440×900 | مركز عمليات التوصيل: قائمة RTL، تبويبات، مؤشرات، جدول مناوبات |
| `figma-frames/aurexsafe-design-tokens.json` | — | ألوان وأنواع الخطوط للشاشات الأربع |

## كيف تستوردها

**الإطارات:** في Figma اسحب ملفات SVG إلى مساحة العمل (أو `File → Place image`). كل ملف يستورد كإطار واحد بطبقات متجهية ونصوص قابلة للتعديل. يُنصح باستيرادها كلها في صفحة واحدة ثم تسمية الإطارات بأسماء الملفات.

**المتغيّرات:** ثبّت إضافة *Tokens Studio for Figma*، ثم `Import → From file` واختر `aurexsafe-design-tokens.json`، ثم `Create variables`. ستحصل على مجموعات `delivery` / `customer` / `vendor` / `admin` بألوانها الحقيقية المستخرجة من `app_theme.dart` و`app_constants.dart`.

## الهوية المطبَّقة (كما في الكود)

- **Delivery**: Matte Charcoal `#262629` · Soft Lilac `#D6CCFA` · Pale Lavender `#EEEAFC` · Mint `#B6F2CF` · خط Poppins.
- **Customer**: Vibrant Orange `#FF6A00` · Deep `#E05A00` · Peach `#FFB36B` · Tint `#FFF3E8` · خط Cairo.
- **Vendor**: Electric Violet `#5B2EFF` · Deep Indigo `#141146` · Gold `#D99B26` · Canvas `#FAF8F5`.
- **Admin**: Royal Blue `#3259E8` · Charcoal `#1C1E26` · Slate `#F5F6FA`.

الاتجاه RTL مفروض في كل إطارات الموبايل والويب.

## إعادة التوليد

```bash
python3 design/generate_figma_frames.py
```

الملف `generate_figma_frames.py` هو المصدر — عدّل المقاسات أو الألوان أو النصوص ثم أعد التوليد. هذا يضمن أن التصميم يبقى مشتقًا من رموز التطبيق لا من صورة منفصلة عنه.
