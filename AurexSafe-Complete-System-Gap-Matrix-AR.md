# مصفوفة تنفيذ متطلبات AurexSafe Complete System

## القرار المعماري

المشروع الحالي يحقق المبدأ الأساسي المطلوب: **Customer وVendor وAdmin يستخدمون Laravel API واحدًا وقاعدة بيانات واحدة ومصادقة Sanctum مشتركة** مع اختلاف الأدوار والنطاقات. لا توجد حاجة لإعادة بناء المشروع من الصفر أو إنشاء ثلاثة Backends.

## KEEP / FIX / IMPROVE / ADD / REFACTOR

| المجال | القرار | الوضع الحالي | الإجراء المعتمد |
|---|---|---|---|
| Laravel Backend المركزي | KEEP | موجود ويخدم Customer وAdmin وVendor | الحفاظ على المسارات الحالية وتوسيعها فقط عند الحاجة |
| قاعدة البيانات | KEEP | migrations موحدة تشمل marketplace والمالية والدعم وAI | عدم إنشاء جداول مكررة، ومراجعة العلاقات قبل أي migration |
| Customer App | KEEP / IMPROVE | وظائف العميل الأساسية وAPI منفذة | الحفاظ على الموجود وإكمال ما يحتاج توثيقًا أو اختبارًا إضافيًا |
| Vendor Auth وCatalog وOperations | KEEP | منفذة ديناميكيًا مع ملكية ومراجعة | إضافة الإشعارات والمحادثة والتقارير المتقدمة |
| Admin Dashboard وRBAC | KEEP | منفذة مع أدوار وصلاحيات وFinance Hardening | ربط إدارة AI والتقارير والتدقيق عند الحاجة |
| AI Chatbot | REFACTOR / IMPROVE | Python AI وLaravel bridge وVendor scope موجودة | توحيد الأدوات المسموحة، إضافة أدوات قراءة محكومة، ومنع أي تنفيذ مباشر حساس |
| Human Chat | ADD / IMPROVE | جداول ChatThread وMessage وبعض Customer API موجودة | إكمال Vendor endpoints والواجهة والتحديث اللحظي تدريجيًا |
| Notifications | ADD / IMPROVE | جداول وإشعارات Backend موجودة | إضافة Vendor notification API/UI ثم FCM/APNs في بيئة حقيقية |
| Reports | ADD | Vendor Reports مضافة وتعمل ديناميكيًا | توحيد عقود Customer وAdmin عند الحاجة وإضافة queued export لاحقًا |
| File Uploads | IMPROVE | Customer upload موجود، Vendor upload يحتاج عقدًا موحدًا | إضافة تحقق MIME والحجم والتخزين الآمن وربط الصور بالكتالوج |
| Flutter Architecture | IMPROVE | modules تفصل models/services/controllers/screens | منع HTTP المباشر داخل الشاشة الجديدة وتوحيد repositories تدريجيًا |
| VS Code وScripts | ADD | دليل تشغيل موجود، إعدادات التشغيل الموحدة ناقصة | إنشاء launch/tasks وPowerShell scripts متوافقة مع المشروع الحقيقي |
| API Documentation | ADD | تقارير مراحل وعقود جزئية موجودة | إنشاء `docs/api.md` وarchitecture/database/auth/chatbot/testing |
| Testing | IMPROVE | 54 Laravel test وPython وTree-sitter ناجحة | إضافة اختبارات صلاحيات وAI tools وVendor chat/notifications |

## متطلبات مكتملة أو قريبة من الاكتمال

المصادقة والأدوار وملكية البيانات والمنتجات والخدمات والطلبات وطلبات الخدمات والمحفظة وطلبات السحب والتقارير الأساسية والمساعد الذكي الأساسي تعمل عبر Backend ديناميكي. كما أن الحسابات لا تعتمد على Mock Data في مسارات Vendor التي تم تنفيذها، وتوجد حماية RBAC في Laravel وليس في Flutter فقط.

## متطلبات تحتاج تنفيذًا إضافيًا

أهم الفجوات المتبقية هي إكمال Vendor Notifications UI مع تسجيل أجهزة FCM/APNs، وإكمال Customer–Vendor Human Chat من جانب Vendor مع polling أو WebSocket، وتوحيد AI Tools بدل الاعتماد على fallback intent وحده، وإضافة رفع صور وملفات Vendor بStorage آمن، وإنشاء توثيق API وVS Code Scripts.

## قيود صريحة

لا يمكن اعتبار FCM/APNs أو WebSocket أو مزود دفع فعلي مكتملًا داخل بيئة محلية لا تحتوي على credentials أو خدمة إنتاجية. سيُنفذ ما يمكن اختباره محليًا، وسيتم توثيق ما يحتاج إعدادًا خارجيًا بدل ادعاء اكتماله.
