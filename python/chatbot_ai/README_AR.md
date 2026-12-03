# AurexSafe ChatBot AI Service

خدمة مستقلة مكتوبة بلغة Python وFastAPI. لا يتصل بها Flutter مباشرة؛ يستدعيها Laravel داخليًا بعد التحقق من العميل وتجهيز سياق المنتجات والخدمات والأسئلة الشائعة.

## التشغيل المحلي

```bash
cd python/chatbot_ai
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
export PYTHON_SERVICE_KEY=change-this-in-private-env
export AI_MOCK_MODE=true
uvicorn app:app --host 127.0.0.1 --port 8010
```

في بيئة الإنتاج يستبدل `AI_MOCK_MODE` بـ`false` وتضبط `AI_BASE_URL` و`AI_API_KEY` و`AI_MODEL` داخل بيئة Python فقط. لا تضع مفاتيح النموذج في Flutter أو Laravel `.env` إذا كان Laravel يستدعي Python بمفتاح خدمة داخلي فقط.

## endpoints

| المسار | الوظيفة |
|---|---|
| `GET /health` | فحص توفر الخدمة |
| `POST /v1/chatbot/respond` | تحليل الرسالة وإرجاع JSON منظم |

يعيد endpoint الرد `reply` و`intent` و`card_type` و`cards` و`handoff` و`confidence`. يدعم الإصدار الأول نوايا البحث عن منتج، البحث عن خدمة، FAQ، متابعة الطلب، التحويل للدعم، والاستفسار العام.

## مزود النموذج

يستخدم التطبيق عقد OpenAI-compatible قابلًا للتبديل. عند استخدام نماذج GPT-5 يستعمل الكود `max_completion_tokens`، وعند استخدام مزود متوافق آخر يستعمل `max_tokens`. الاستجابة مطلوبة بصيغة JSON Schema صارمة حتى لا يضطر Flutter لتحليل نص حر.

## الاختبارات

```bash
python3 -m py_compile app.py test_app.py
python3 -m unittest -v
```
