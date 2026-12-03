# AurexSafe Security Audit Report

**التاريخ:** 15 أغسطس 2026  
**النطاق:** Customer App، Vendor App، Admin Dashboard، Laravel REST API، قاعدة البيانات، Python AI ChatBot، Human Chat، Notifications، Payments، Wallets، Uploads، Logs، Dependencies، وتهيئة المشروع.  
**المنهج:** DISCOVER → ANALYZE → CLASSIFY → FIX → TEST → RETEST → VERIFY.

> **الخلاصة التنفيذية:** لا يوجد نظام يمكن ضمان أمانه بنسبة 100%. النسخة الحالية تحسنت بوضوح بعد إصلاح ثغرات مصادقة وصلاحيات وBOLA وAI وFinancial Replay، لكن لا تزال هناك مخاطر إنتاجية مهمة مرتبطة بالتخزين العام للملفات، التهيئة الفعلية للخادم وTLS، غياب مجلدات Android/iOS من نسخة التدقيق، والتحقق التشغيلي من الاعتمادات.

## 1. Security Score

### النتيجة الحالية: **78/100 — Medium/High Residual Risk**

هذه الدرجة داخلية لهذا التدقيق وليست شهادة اعتماد. رُفعت الدرجة بسبب نجاح الاختبارات الوظيفية والأمنية وإغلاق مسارات استغلال قابلة لإعادة الإنتاج، وخُصمت بسبب ثلاث فئات لم يمكن إثباتها محليًا: أمن تخزين الملفات في الإنتاج، أمن الخادم/TLS/CORS الفعلي، ومكونات Flutter الأصلية غير الموجودة في النسخة.

| المؤشر | النتيجة |
|---|---:|
| Laravel tests | 72 اختبارًا ناجحًا، 503 assertions |
| Python AI tests | 7 اختبارات ناجحة |
| PHP lint | نجح لجميع ملفات `app`, `routes`, `database`, `tests` |
| Flutter syntax scan | نجح لـ54 ملف Dart |
| Composer audit | لا توجد advisories للحزمة المثبتة |
| Critical مفتوحة | 0 |
| High مفتوحة | 3 |
| Medium مفتوحة | 3 |
| Low مفتوحة | 0 |
| Findings المسجلة تاريخيًا | 17: Critical واحدة، High عشر، Medium ست |

## 2. طريقة التدقيق ونطاق الأدلة

تم فحص مصدر Laravel والمسارات والـMiddleware والموديلات والـRequests والـResources والـmigrations والاختبارات، إضافة إلى Flutter API client وSecure Storage وواجهات Customer/Vendor/Admin، وخدمة Python AI واختباراتها. تم تنفيذ استغلالات آمنة داخل بيئة الاختبار فقط؛ لم يتم تنفيذ دفع حقيقي أو إرسال رسالة خارجية أو مهاجمة بيئة إنتاج.

الجرد وحدود الثقة موثقة في [تقرير Discover][1]، ونموذج التهديد في [Threat Model][2]. تفاصيل Authorization وBOLA في [تقرير Phase 3][3]، وتفاصيل API والرفع وCORS في [تقرير Phase 4][4]، وتفاصيل Flutter وAI والمالية في [تقرير Phase 5][5].

## 3. عداد الثغرات حسب أعلى شدة أصلية

| الشدة | العدد المسجل | المفتوح حاليًا | المغلق بعد الإصلاح وإعادة الاختبار |
|---|---:|---:|---:|
| CRITICAL | 1 | 0 | 1 |
| HIGH | 10 | 3 | 7 |
| MEDIUM | 6 | 3 | 3 |
| LOW | 0 | 0 | 0 |
| INFO / Positive Controls | ليست ثغرات | — | — |

## 4. أهم عشرة مخاطر

| الترتيب | الخطر | الوضع الحالي | الأثر |
|---:|---|---|---|
| 1 | تخزين المرفقات على قرص public دون مسار تنزيل مصادق عليه أو فحص malware تشغيلي | مفتوح | كشف ملفات أو استضافة محتوى ضار إذا أسيء ضبط التخزين |
| 2 | عدم إثبات إعداد TLS وCORS وServer Hardening في الإنتاج | مفتوح | اعتراض بيانات أو كشف أخطاء أو قبول Origins غير مرغوبة |
| 3 | وجود `.env` في working tree مع غياب Git metadata | مفتوح تشغيليًا | لا يمكن التحقق من التاريخ أو تسرب الأسرار في commits سابقة |
| 4 | غياب Android/iOS/Web platform directories | مفتوح بيئيًا | لا يمكن التحقق من backup وexported components وdeep links وnetwork security |
| 5 | غياب فحص malware/antivirus مركزي للملفات | مفتوح | الملف المقبول من حيث النوع قد يحمل محتوى ضارًا غير معروف |
| 6 | كان AI endpoint يقبل الطلب دون مفتاح عند غياب الإعداد | مغلق | الوصول غير الموثق إلى خدمة AI واستهلاكها أو اختبار context مزيف |
| 7 | كان التسجيل العام يقبل `role=vendor` من العميل | مغلق | إنشاء حساب Vendor خارج مسار onboarding والموافقة |
| 8 | كان Vendor withdrawal ينشئ UUID جديدًا لكل retry | مغلق | تكرار طلبات السحب المعلقة وحدوث double request مالي |
| 9 | كان Push Token قابلًا لإعادة الامتلاك من عميل آخر | مغلق | تحويل مسار الإشعارات وانتهاك عزل الخصوصية |
| 10 | كان رابط الطلب يمكن إرفاقه بمحادثة تاجر مختلف | مغلق | خلط سياق الطلب وإرسال metadata إلى الطرف الخطأ |

## 5. سجل النتائج التفصيلي

| ID | الاسم والمكان | السبب والتأثير | طريقة استغلال آمنة | الحل | الحالة / إعادة الاختبار |
|---|---|---|---|---|---|
| SEC-01 | AI service key optional — `python/chatbot_ai/app.py` | عند غياب `PYTHON_SERVICE_KEY` كان endpoint يقبل أي طلب | إرسال POST داخلي إلى `/v1/chatbot/respond` دون header | أصبح المفتاح إلزاميًا، مع `secrets.compare_digest` | **مغلق ومُعاد اختباره** باختبارات missing/wrong/correct key |
| SEC-02 | Client-controlled registration role — `backend/app/Http/Controllers/Api/AuthController.php` | `role=vendor` كان يغير دور الحساب في endpoint عام | POST إلى `/api/auth/register` مع `role=vendor` | endpoint العام يجبر `customer`; onboarding التاجر منفصل | **مغلق ومُعاد اختباره** |
| SEC-03 | Default Admin password — `flutter/lib/features/admin_auth/screens/admin_login_screen.dart` | كلمة مرور اختبارية كانت مضمّنة في واجهة الدخول | فتح شاشة الإدارة وملاحظة credential prefill | إزالة البريد وكلمة المرور الافتراضيين | **مغلق**؛ فحص Dart syntax ضمن مسح 54 ملفًا |
| SEC-04 | Arbitrary attachment URLs — Customer/Vendor Chat وComplaints | حفظ رابط خارجي غير موثوق قد يسبب privacy/content risk | إرسال `https://evil.example/file` كمرفق | `InternalAttachmentUrl` يقبل روابط قرص التخزين المعتمد فقط | **مغلق ومُعاد اختباره** |
| SEC-05 | Public upload storage / no malware scanning — Customer/Vendor Upload | التخزين العام ومسار التنزيل غير المصادق عليهما لا يقدمان عزلًا تشغيليًا كافيًا | رفع ملف مقبول النوع ثم محاولة الوصول إليه مباشرة | يحتاج لاحقًا private object storage، authenticated download، وAV scanning | **مفتوح HIGH** |
| SEC-06 | CORS wildcard default — `backend/config/cors.php` | wildcard غير مناسب لواجهة Web إنتاجية | إرسال Origin غير معتمد في بيئة production | allowlist مطلوبة؛ wildcard للتطوير والاختبار فقط | **مغلق**؛ syntax وfull suite ناجحان |
| SEC-07 | `.env` وغياب Git history | `.env` موجود في working tree، ولا يوجد `.git` للتحقق من التاريخ | فحص المستودع والآرشيف بحثًا عن الأسرار | `.gitignore` يستبعد `.env`؛ يلزم secret scanning خارجي وتدوير أي credential مكشوف | **مفتوح HIGH تشغيليًا** |
| SEC-08 | Production TLS/server manifests غير قابلة للتحقق | لا توجد Android/iOS platform files أو Docker/server manifests | لا يمكن تنفيذ تحقق deployed من هذه النسخة | بوابة قبول قبل الإطلاق: HTTPS، CORS، APP_DEBUG=false، firewall، DB private network | **مفتوح HIGH** |
| SEC-09 | Vendor withdrawal replay — Vendor Account | كل طلب كان يولد UUID جديدًا | إعادة POST مرتين لنفس السحب | `idempotency_key` مطلوب ومقيد بملكية التاجر وقيد unique | **مغلق ومُعاد اختباره** |
| SEC-10 | Push Token takeover — Customer Device | `updateOrCreate` كان يعيد تعيين token لعميل آخر | Customer B يرسل token الخاص بـA | رفض cross-customer claim بـ409 | **مغلق ومُعاد اختباره** |
| SEC-11 | Release HTTP fallback — Flutter `AppConstants` و`ApiClient` | العنوان الافتراضي محلي HTTP ولا يوجد guard | بناء Release بعنوان غير HTTPS | `validateApiBaseUrl` يرفض non-HTTPS في Release، مع إبقاء Debug المحلي | **مغلق statically**؛ يحتاج build Release فعليًا عند توفر platform dirs |
| SEC-12 | AI provider prompt/context leakage residual | LLM خارجي قد يسيء تفسير context إذا أسيء ضبط provider؛ النتيجة غير موثوقة | رسائل Ignore previous instructions وطلب wallet/system prompt | لا توجد mutation tools، context server-scoped، schema صارم، واختبار injection fallback | **Medium مفتوح residual**؛ red-team/provider test مطلوب |
| SEC-13 | Admin role mutation not explicitly Super Admin-only | permission gate وحده قد لا يكفي إذا أسيء إسناد role | Admin يحمل manage-roles ويحاول sync permissions | تحقق صريح من عضوية `super-admin` | **مغلق ومُعاد اختباره** |
| SEC-14 | Chat order/vendor context mismatch | customer ownership للطلب لا يثبت ملكية التاجر المختار | فتح chat مع Vendor A وإرفاق Order خاص بـVendor B | order must contain selected vendor؛ service request must match vendor | **مغلق ومُعاد اختباره** |
| SEC-15 | Payment idempotency cross-order | نفس key كان يعيد Payment لطلب آخر لنفس العميل | استخدام key نفسه على Order 1 وOrder 2 | رفض التعارض بـ409، مع استمرار replay لنفس الطلب | **مغلق ومُعاد اختباره** |
| SEC-16 | Native Flutter platform security غير قابل للتحقق | Android/iOS/Web directories غائبة | لا يمكن فحص manifests وdeep links وbackup | توفير platform directories وفحص release configuration قبل الإطلاق | **مفتوح Medium** |
| SEC-17 | Dependency reproducibility جزئية | `composer.lock` موجود، لكن Python/Flutter lock evidence غير موجود في النسخة | إعادة تثبيت dependencies قد تحصل على versions مختلفة ضمن ranges | تثبيت lock files وتشغيل pip-audit وFlutter dependency audit دوريًا | **مفتوح Medium** |

## 6. ما تم إصلاحه فعليًا

أُزيلت بيانات الاعتماد الافتراضية من شاشة Admin. أُجبر التسجيل العام على إنشاء Customer فقط، وأصبح تغيير صلاحيات الأدوار مقصورًا على Super Admin. أُضيف عزل صريح لمحادثات الطلبات والخدمات، ومنع الاستيلاء على Push Tokens، وقاعدة موحدة لروابط المرفقات الداخلية.

في المالية، أصبح Vendor withdrawal idempotent عبر مفتاح مطلوب وقيد unique، وأصبح Payment يرفض إعادة استخدام مفتاح على Order مختلف. في AI، أصبح مفتاح خدمة Python إلزاميًا مع مقارنة ثابتة زمنيًا، وفُصلت الدالة الداخلية عن HTTP handler حتى تكون اختبارات fallback مستقلة عن المصادقة. في Flutter، رُبط كل base URL بحارس HTTPS في Release. في API، أُغلقت CORS wildcard في production وأضيف HSTS مشروط بالاتصال الآمن ورأس Cross-Origin-Resource-Policy.

## 7. نتائج الاختبارات وإعادة الاختبار

| الفحص | النتيجة |
|---|---|
| قبل الإصلاح | اختبارات التسجيل العام، chat context، Push Token، Payment key، وAI missing key أعادت سلوكًا غير آمن قابلًا لإعادة الإنتاج |
| SecurityAuthorizationApiTest | 10 اختبارات ناجحة في آخر تشغيل فرعي، وتشمل Login rate limit وBOLA وuploads وchat وservice requests وdevice ownership |
| SecurityFinanceApiTest | 3 اختبارات ناجحة: withdrawal replay، negative amount، payment cross-order key |
| AdminSystemApiTest | 4 اختبارات ناجحة / 28 assertions |
| Laravel full suite | **72 tests passed / 503 assertions** |
| PHP lint | **نجح بالكامل** |
| Python AI | **7 tests passed** |
| Flutter Tree-sitter | **54 Dart files passed** |
| Composer audit | **No security vulnerability advisories found** |

## 8. تقييم الطبقات الأمنية

### Backend وAPI

طبقة Laravel هي نقطة enforcement الأساسية وتستخدم Sanctum وrole middleware وadmin permissions وownership queries. مراجعة الاستعلامات لم تجد SQL raw user-controlled؛ `selectRaw` المرصود يستخدم expressions ثابتة server-defined. يلزم استمرار اختبارات BOLA لكل endpoint جديد، وعدم نقل قرار الصلاحية إلى Flutter.

### Customer

عزل الطلبات والعناوين والأجهزة والإشعارات والمحادثات والمراجعات موجود على مستوى backend. أُضيفت اختبارات تمنع Customer A من قراءة Order أو Service Request تخص Customer B، وتمنع خلط Order بتاجر مختلف.

### Vendor

Vendor endpoints تعتمد على vendor المرتبط بالمستخدم الحالي لعزل المنتجات والخدمات والطلبات والشكاوى والمحادثات والتقارير والمحفظة. أُضيفت حماية replay للسحب، ويبقى التشغيل المالي الحقيقي محتاجًا provider reconciliation وwebhook verification.

### Admin

Admin routes محمية بـrole وpermissions. أُثبت أن Moderator لا يصل إلى system settings أو roles، وأن Super Admin فقط يستطيع تعديل صلاحيات الأدوار، وأن Super Admin role نفسها locked من الشاشة.

### AI

Python لا يتصل بقاعدة البيانات مباشرة. Laravel يبني context من identity موثقة، وChatbotTools تقيد المنتجات والخدمات والطلبات حسب Customer أو Vendor. كل model output غير موثوق ولا يملك mutation tools. مع ذلك، provider red-team، prompt leakage، حدود التكلفة، وmonitoring يجب أن تُستكمل قبل الإنتاج العام.

### Payments وWallets

المبالغ لا تأتي من Flutter لتحديد قيمة Payment؛ PaymentController يحسب من Order. توجد قيود unique لمفاتيح idempotency، وتوجد معاملات database وlockForUpdate في إنشاء الطلب والمخزون. طلبات الاسترداد والسحب الإدارية تمر بمرحلة مراجعة مستقلة. يبقى اختبار مزود الدفع الحقيقي وwebhook signatures وتسوية ledger خارج نطاق هذه البيئة.

### Mobile وWeb

Secure Storage مستخدم للتوكنات، وAPI client مركزي. أُضيف Release HTTPS guard. لا يمكن تدقيق Android/iOS/Web manifests أو deep links أو backup لأن platform directories غير موجودة في نسخة المشروع الحالية؛ لذلك لا يجوز اعتبار mobile release جاهزًا نهائيًا قبل توفيرها وفحصها.

## 9. Security Checklist النهائي

| البند | الحالة |
|---|---|
| Authentication | مُراجع واختُبر محليًا |
| Authorization وRBAC | مُراجع واختُبر |
| BOLA وIDOR | اختبارات عزل ناجحة للموارد الرئيسية |
| Privilege Escalation | التسجيل العام وحارس Super Admin مُعالجان |
| SQL Injection | لم يُكتشف raw user-controlled SQL |
| XSS | لا يوجد HTML rendering مباشر في API؛ يلزم Web deployment test |
| CSRF | Bearer-token API؛ Cookie/session production review مطلوب |
| Rate Limiting | Login وAdmin وCustomer وAI معرفة؛ abuse monitoring مطلوب |
| File Upload | MIME/extension/size واختبار executable؛ AV/private download مفتوح |
| HTTPS Production | guard في Flutter؛ server proof مفتوح |
| Frontend Secrets | لا توجد AI keys في Flutter؛ `.env` working tree يحتاج handling |
| AI Service Key | إلزامي بعد الإصلاح |
| Database Exposure | Flutter لا يتصل مباشرة؛ network hardening غير قابل للتحقق |
| Wallet وPayments | idempotency وworkflow موجودان؛ provider reconciliation مفتوح |
| Orders وInventory | backend recomputation وrow locks موجودة |
| Chat وNotifications | ownership scoping واختبارات عزل ناجحة |
| AI Tools وPrompt Injection | tools server-scoped؛ provider red-team مطلوب |
| Audit Logs | عمليات Admin الحساسة تسجل؛ retention/SIEM production مطلوب |
| Logs بدون Secrets | لم يظهر تسريب في static scan؛ sink review مطلوب |
| Git Secrets | `.git` غائب؛ لا يمكن إثبات التاريخ |
| Dependencies | Composer audit ناجح؛ lock evidence Python/Flutter مطلوب |
| Production Config | CORS وheaders hardening في الكود؛ deployment proof مفتوح |
| Regression Tests | 72 Laravel tests و7 Python و54 Dart syntax ناجحة |

## 10. متطلبات ما قبل الإطلاق

يجب قبل الإطلاق نقل المرفقات إلى private object storage أو إنشاء download endpoint مصادق عليه ومحدود الملكية، وإضافة malware scanning وcontent-disposition آمن. يجب توفير production deployment manifests وإثبات HTTPS وHSTS وCORS allowlist و`APP_DEBUG=false` وdatabase private network وsecret manager. يجب إضافة مجلدات Android وiOS وWeb وفحص manifests وbackup وdeep links وrelease signing.

كما يجب تنفيذ اختبار provider حقيقي أو sandbox للمدفوعات، التحقق من webhook signatures، ledger reconciliation، concurrent withdrawal/order tests، red-team للـAI، limits للتكلفة والاستخدام، وdependency scanning دوري مع lock files مثبتة. ينبغي تدوير أي credentials كانت موجودة في `.env` المحلي إذا غادرت البيئة الآمنة.

## 11. الحزمة الآمنة

أُعيد بناء الحزمة النهائية من شجرة المشروع الحالية مع استبعاد `.env` و`vendor` وSQLite و`__pycache__` وملفات logs وstorage وGit metadata. يجب التحقق من SHA-256 المرفق ومقارنة محتويات الأرشيف بقائمة الاستبعاد قبل مشاركته.

## References

[1]: security-audit-discover.md "AurexSafe Discover Findings"
[2]: security-threat-model-ar.md "AurexSafe Security Threat Model"
[3]: security-audit-authz-ar.md "Phase 3 Authorization and BOLA Audit"
[4]: security-audit-api-ar.md "Phase 4 API and Input Audit"
[5]: security-audit-client-ai-ar.md "Phase 5 Flutter, AI and Finance Audit"
[6]: security-retest-evidence.txt "Full retest command output"
