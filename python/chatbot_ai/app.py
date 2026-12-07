from __future__ import annotations

import asyncio
import json
import logging
import os
import re
import secrets
import time
import uuid
from pathlib import Path
from typing import Any, Literal

import httpx
from dotenv import load_dotenv
from fastapi import FastAPI, Header, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field, ValidationError

load_dotenv(Path(__file__).resolve().parent / ".env", override=False)

logging.basicConfig(
    level=os.getenv("LOG_LEVEL", "INFO").upper(),
    format="%(asctime)s %(levelname)s %(name)s %(message)s",
)
LOGGER = logging.getLogger("aurexsafe-chatbot")

app = FastAPI(
    title="AurexSafe Chatbot AI Service",
    version="1.3.0",
    description="Arabic/English chatbot microservice for AurexSafe (Customer, Vendor, Admin, Delivery)",
)

_cors_origins_raw = os.getenv("CORS_ALLOWED_ORIGINS", "*").strip()
_cors_origins = [origin.strip() for origin in _cors_origins_raw.split(",") if origin.strip()] or ["*"]

app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,
    allow_credentials=False,
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["*"],
)

Intent = Literal[
    "product_search",
    "service_search",
    "faq",
    "order_tracking",
    "platform_metrics",
    "vendor_insights",
    "delivery_tasks",
    "delivery_otp",
    "delivery_earnings",
    "delivery_unreachable",
    "delivery_pickup_issue",
    "human_handoff",
    "general",
]
CardType = Literal["product", "service", "faq", "text"]
Scope = Literal["customer", "vendor", "admin", "delivery"]
Locale = Literal["ar", "en"]

ALLOWED_INTENTS = {
    "product_search",
    "service_search",
    "faq",
    "order_tracking",
    "platform_metrics",
    "vendor_insights",
    "delivery_tasks",
    "delivery_otp",
    "delivery_earnings",
    "delivery_unreachable",
    "delivery_pickup_issue",
    "human_handoff",
    "general",
}
ALLOWED_CARD_TYPES = {"product", "service", "faq", "text"}


class HistoryMessage(BaseModel):
    sender: Literal["customer", "vendor", "admin", "delivery", "bot"]
    body: str = Field(min_length=1, max_length=4000)


class ProductContext(BaseModel):
    id: int
    type: Literal["product"] = "product"
    name: str = Field(min_length=1, max_length=300)
    price: float = Field(default=0, ge=0)
    currency: str = Field(default="SAR", max_length=10)
    image_url: str | None = None
    vendor_name: str | None = None
    status: str | None = None
    stock_quantity: int | None = Field(default=None, ge=0)


class ServiceContext(BaseModel):
    id: int
    type: Literal["service"] = "service"
    name: str = Field(min_length=1, max_length=300)
    price: float = Field(default=0, ge=0)
    currency: str = Field(default="SAR", max_length=10)
    image_url: str | None = None
    vendor_name: str | None = None
    status: str | None = None
    availability_status: str | None = None


class FaqContext(BaseModel):
    id: int
    type: Literal["faq"] = "faq"
    question: str = Field(min_length=1, max_length=1000)
    answer: str = Field(min_length=1, max_length=4000)


class OrderContext(BaseModel):
    id: int
    order_number: str
    status: str
    total: float = Field(default=0, ge=0)
    created_at: str | None = None


class ServiceRequestContext(BaseModel):
    id: int
    request_number: str
    status: str
    created_at: str | None = None


class DeliveryTaskContext(BaseModel):
    id: int
    order_number: str
    status: str
    address: str | None = None
    delivery_fee: float = Field(default=0, ge=0)


class ChatContext(BaseModel):
    products: list[ProductContext] = Field(default_factory=list, max_length=20)
    services: list[ServiceContext] = Field(default_factory=list, max_length=20)
    faqs: list[FaqContext] = Field(default_factory=list, max_length=20)
    orders: list[OrderContext] = Field(default_factory=list, max_length=20)
    service_requests: list[ServiceRequestContext] = Field(default_factory=list, max_length=20)
    deliveries: list[DeliveryTaskContext] = Field(default_factory=list, max_length=20)
    driver_stats: dict[str, Any] = Field(default_factory=dict)
    vendor_business: dict[str, Any] = Field(default_factory=dict)
    metrics: dict[str, int | float] = Field(default_factory=dict)
    available_tools: list[str] = Field(default_factory=list, max_length=30)


class RespondRequest(BaseModel):
    request_id: str = Field(default_factory=lambda: str(uuid.uuid4()))
    scope: Scope = "customer"
    locale: Locale = "ar"
    message: str = Field(min_length=1, max_length=4000)
    conversation: list[HistoryMessage] = Field(default_factory=list, max_length=20)
    context: ChatContext = Field(default_factory=ChatContext)


class ChatCard(BaseModel):
    id: int
    type: Literal["product", "service", "faq"]
    name: str = Field(min_length=1, max_length=300)
    price: float = Field(default=0, ge=0)
    currency: str = Field(default="SAR", max_length=10)
    image_url: str | None = None
    vendor_name: str | None = None
    answer: str | None = None


class RespondResponse(BaseModel):
    reply: str = Field(min_length=1, max_length=8000)
    intent: Intent
    card_type: CardType = "text"
    cards: list[ChatCard] = Field(default_factory=list, max_length=5)
    handoff: bool = False
    confidence: float = Field(ge=0, le=1)
    source: Literal["llm", "deterministic_engine"] = "deterministic_engine"


ARABIC_SCOPE_INSTRUCTIONS: dict[Scope, str] = {
    "customer": (
        "أنت مساعد عملاء AurexSafe. ساعد العميل في المنتجات والخدمات "
        "والطلبات والأسئلة الشائعة فقط ضمن بيانات حسابه."
    ),
    "vendor": (
        "أنت مساعد التجار في AurexSafe. ساعد التاجر في المنتجات والخدمات "
        "والطلبات والمخزون الخاص بمتجره فقط."
    ),
    "admin": (
        "أنت مساعد إدارة AurexSafe. ساعد الإدارة في قراءة مؤشرات المنصة "
        "والطلبات والمشكلات التنفيذية."
    ),
    "delivery": (
        "أنت المساعد الميداني لمندوبي التوصيل في AurexSafe. ساعد المندوب في مهام التوصيل المسندة له، "
        "تأكيد التسليم برمز OTP المكوّن من 4 أرقام، حالة المناوبة، وملخص أرباحه فقط. "
        "لا تقم أبدًا بتعديل الأرباح أو الحالات أو الصلاحيات مباشرة، ووجّه المندوب إلى الدعم البشري عند الحاجة."
    ),
}

ENGLISH_SCOPE_INSTRUCTIONS: dict[Scope, str] = {
    "customer": "You are the AurexSafe customer assistant. Help with products, services, orders, and FAQs.",
    "vendor": "You are the AurexSafe vendor assistant. Help with the vendor's products, services, and orders.",
    "admin": "You are the AurexSafe administration assistant. Help with platform metrics, orders, and issues.",
    "delivery": "You are the AurexSafe field delivery assistant. Help the driver with assigned deliveries, 4-digit OTP confirmation, shift status, and read-only earnings summaries. Never alter balances, statuses, or permissions.",
}


def normalize_text(text: str) -> str:
    text = text.strip().lower()
    text = text.replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")
    text = text.replace("ة", "ه").replace("ى", "ي")
    return re.sub(r"\s+", " ", text)


def _is_followup_message(normalized: str) -> bool:
    followup_terms = [
        "وماذا عن",
        "ماذا عن",
        "طيب",
        "كم سعره",
        "كم سعرها",
        "هل هو متوفر",
        "هل هي متوفره",
        "تفاصيل اكثر",
        "المزيد",
        "اعطني تفاصيل",
        "ما حالته",
        "ما حالتها",
        "what about",
        "more details",
        "how much is it",
        "is it available",
    ]
    return any(normalize_text(term) in normalized for term in followup_terms)


def _previous_user_text(conversation: list[HistoryMessage]) -> str:
    for item in reversed(conversation):
        if item.sender != "bot" and item.body.strip():
            return item.body
    return ""


def detect_intent(
    text: str,
    scope: Scope = "customer",
    conversation: list[HistoryMessage] | None = None,
) -> tuple[Intent, float]:
    normalized = normalize_text(text)

    if any(term in normalized for term in [
        "موظف", "الدعم", "شكوي", "تحدث مع شخص",
        "خدمه العملاء", "مساعده بشريه", "بشري", "طوارئ",
    ]):
        return "human_handoff", 0.95

    if scope == "delivery":
        if any(term in normalized for term in [
            "العميل لا يرد", "ما يرد", "لا يجيب", "لا يرد", "تعذر التواصل",
            "العميل غير متاح", "customer unreachable", "no answer",
        ]):
            return "delivery_unreachable", 0.94
        if any(term in normalized for term in [
            "مشكله استلام", "استلام الطلب", "التاجر مغلق", "الطلب غير جاهز",
            "تاخر التاجر", "pickup issue", "vendor closed",
        ]):
            return "delivery_pickup_issue", 0.94
        if any(term in normalized for term in ["otp", "رمز", "كود", "تاكيد التسليم", "تحقق"]):
            return "delivery_otp", 0.94
        if any(term in normalized for term in ["ارباح", "مستحقات", "مناوبه", "ورديه", "رصيد", "earnings", "shift"]):
            return "delivery_earnings", 0.92
        if any(term in normalized for term in ["مهام", "توصيل", "طلب", "عنوان", "مسار", "شحنه", "وين", "deliveries", "route"]):
            return "delivery_tasks", 0.92

    if "مشكله" in normalized:
        return "human_handoff", 0.95

    if scope == "admin" and any(term in normalized for term in [
        "احصائيات", "مؤشرات", "عدد الطلبات", "اداء المنصه", "التقارير",
        "كم عدد", "ما عدد", "عدد التجار", "عدد العملاء",
        "عدد المنتجات", "عدد الخدمات", "ملخص",
    ]):
        return "platform_metrics", 0.92

    if scope == "vendor" and any(term in normalized for term in [
        "محفظه", "رصيدي", "الرصيد", "ارباح", "مبيعات", "عمولات", "سحب",
        "نقص المخزون", "تنبيهات المخزون", "نفاد", "عروض الاسعار", "rfq",
        "مرتجعات", "استرجاع", "توثيق", "وثائق", "امتثال", "ملخص المتجر", "اداء المتجر",
    ]):
        return "vendor_insights", 0.92

    if any(term in normalized for term in [
        "تتبع الطلب", "حاله الطلب", "طلبي", "طلباتي", "الشحنه",
        "وصل الطلب", "اين طلبي", "اين حاله الطلب", "الطلبات",
    ]):
        return "order_tracking", 0.90

    if any(term in normalized for term in [
        "خدمه", "تركيب", "صيانه", "فحص", "استشاره", "تركيب كاميرات",
    ]):
        return "service_search", 0.90

    if any(term in normalized for term in [
        "منتج", "كاميرا", "جهاز", "انذار", "شبكه", "حساس", "سعر", "شراء", "مخزون",
    ]):
        return "product_search", 0.88

    if any(term in normalized for term in [
        "نسيت كلمه المرور", "استرجاع الحساب", "كيف اسجل",
        "طريقه التسجيل", "سياسه الاسترجاع", "الدفع", "طرق الدفع",
    ]):
        return "faq", 0.85

    if conversation and _is_followup_message(normalized):
        prev_text = _previous_user_text(conversation)
        if prev_text:
            prev_intent, prev_conf = detect_intent(prev_text, scope, None)
            if prev_intent != "general":
                return prev_intent, max(0.80, prev_conf - 0.05)

    return "general", 0.45


def parse_llm_json(content: Any, scope: Scope, locale: Locale = "ar") -> RespondResponse:
    if not isinstance(content, str) or not content.strip():
        raise ValueError("LLM returned empty or non-text content")

    text = content.strip()
    text = re.sub(r"^```(?:json)?\s*", "", text, flags=re.IGNORECASE)
    text = re.sub(r"\s*```$", "", text)

    if not text.startswith("{"):
        start = text.find("{")
        end = text.rfind("}")
        if start < 0 or end <= start:
            raise ValueError("LLM response did not contain a JSON object")
        text = text[start:end + 1]

    data = json.loads(text)
    if not isinstance(data, dict):
        raise ValueError("LLM response JSON must be an object")

    if data.get("intent") not in ALLOWED_INTENTS:
        data["intent"] = "general"

    if data.get("card_type") not in ALLOWED_CARD_TYPES:
        data["card_type"] = "text"

    if scope != "admin" and data.get("intent") == "platform_metrics":
        data.update({
            "intent": "general",
            "card_type": "text",
            "cards": [],
            "reply": (
                "يمكنني مساعدتك في المنتجات والخدمات والطلبات والأسئلة الشائعة."
                if locale == "ar"
                else "I can help with products, services, orders, and FAQs."
            ),
        })

    if scope != "delivery" and data.get("intent") in {
        "delivery_tasks",
        "delivery_otp",
        "delivery_earnings",
        "delivery_unreachable",
        "delivery_pickup_issue",
    }:
        data["intent"] = "general"

    if scope != "vendor" and data.get("intent") == "vendor_insights":
        data["intent"] = "general"

    if data.get("intent") == "human_handoff":
        data["handoff"] = True

    if not isinstance(data.get("cards", []), list):
        data["cards"] = []
    data["cards"] = data.get("cards", [])[:5]

    data.pop("locale", None)
    data["source"] = "llm"

    try:
        result = RespondResponse.model_validate(data)
    except ValidationError as exc:
        raise ValueError(f"LLM JSON did not match response schema: {exc}") from exc

    if scope != "admin" and result.intent == "platform_metrics":
        return RespondResponse(
            reply=(
                "يمكنني مساعدتك في المنتجات والخدمات والطلبات والأسئلة الشائعة."
                if locale == "ar"
                else "I can help with products, services, orders, and FAQs."
            ),
            intent="general",
            confidence=0.45,
            source="llm",
        )

    return result


def fallback_response(request: RespondRequest) -> RespondResponse:
    normalized_msg = normalize_text(request.message)
    is_followup = bool(request.conversation and _is_followup_message(normalized_msg))
    intent, confidence = detect_intent(request.message, request.scope, request.conversation)

    if intent == "delivery_otp":
        return RespondResponse(
            reply=(
                "لتأكيد تسليم الطلب بأمان: عند الوصول إلى عنوان العميل حدّث حالة المهمة إلى (وصل للموقع)، "
                "ثم اطلب من العميل رمز التحقق OTP المكوّن من 4 أرقام وأدخله في نافذة تأكيد التسليم ليُغلق الطلب وتُسجل مستحقاتك تلقائيًا. "
                "تنبيه أمني: يُقفل التحقق مؤقتًا بعد 5 محاولات خاطئة، ولا يمكن تجاوز الرمز يدويًا."
            ),
            intent=intent,
            confidence=confidence,
        )

    if intent == "delivery_unreachable":
        return RespondResponse(
            reply=(
                "في حال عدم رد العميل عند موقع التسليم:\n"
                "1. حاول الاتصال بالعميل مرتين بفاصل 3 دقائق وتأكد من مطابقة العنوان.\n"
                "2. لا تغادر قبل توثيق محاولة التسليم في ملاحظات المهمة.\n"
                "3. إذا استمر عدم الرد، اختر (فشل التسليم) مع تحديد السبب الواضح، أو افتح تذكرة دعم مباشر لفريق العمليات."
            ),
            intent=intent,
            confidence=confidence,
        )

    if intent == "delivery_pickup_issue":
        return RespondResponse(
            reply=(
                "عند وجود مشكلة في استلام الطلب من المتجر (تأخر التجهيز أو إغلاق التاجر):\n"
                "1. لا تقم بتحديث الحالة إلى (تم الاستلام) قبل استلام الشحنة فعليًا.\n"
                "2. تواصل مع التاجر إن أمكن ودوّن تفاصيل التأخير.\n"
                "3. إذا تعذّر الاستلام خلال 10 دقائق، افتح تذكرة دعم تحت تصنيف (مشكلة استلام) ليقوم فريق العمليات بالمعالجة."
            ),
            intent=intent,
            confidence=confidence,
        )

    if intent == "vendor_insights" and request.scope == "vendor":
        biz = request.context.vendor_business or {}
        store = biz.get("store_name") or "متجرك"
        low_items = biz.get("low_stock_items") or []
        low_note = f" | أصناف تحتاج تغذية: {'، '.join(low_items[:3])}" if low_items else ""
        return RespondResponse(
            reply=(
                f"ملخص الأداء والتشغيل لـ ({store}):\n"
                f"• الرصيد المتاح للسحب: {biz.get('available_balance', 0)} ر.س (المعلّق: {biz.get('pending_balance', 0)} ر.س)\n"
                f"• مبيعات الشهر الحالي: {biz.get('month_sales', 0)} ر.س | عمولات المنصة: {biz.get('commission_total', 0)} ر.س\n"
                f"• المخزون: منخفض ({biz.get('low_stock_count', 0)})، نافد ({biz.get('out_of_stock_count', 0)}){low_note}\n"
                f"• طلبات عروض الأسعار المفتوحة (RFQ): {biz.get('open_rfqs_count', 0)} | المرتجعات المعلقة: {biz.get('pending_returns_count', 0)}\n"
                f"• حالة التوثيق والامتثال: {biz.get('onboarding_status', 'active')} (وثائق تقترب من الانتهاء: {biz.get('expiring_documents_count', 0)})."
            ),
            intent=intent,
            confidence=confidence,
        )

    if intent == "delivery_earnings":
        stats = request.context.driver_stats or {}
        shift_status = "نشطة (متاح)" if stats.get("is_available") else "متوقفة مؤقتًا"
        today_earnings = stats.get("today_earnings")
        pending_earnings = stats.get("pending_earnings")
        extra = ""
        if today_earnings is not None or pending_earnings is not None:
            extra = (
                f" | أرباح اليوم: {today_earnings if today_earnings is not None else 0} ر.س"
                f" | المستحقات المعلقة: {pending_earnings if pending_earnings is not None else 0} ر.س"
            )
        return RespondResponse(
            reply=(
                f"ملخص المناوبة والمستحقات: حالة المناوبة ({shift_status})، "
                f"المهام النشطة: {stats.get('assigned', 0)}، المكتملة: {stats.get('completed', 0)}، "
                f"إجمالي مستحقات التوصيل: {stats.get('earnings', 0)} ر.س{extra}."
            ),
            intent=intent,
            confidence=confidence,
        )

    if intent == "delivery_tasks":
        if request.context.deliveries:
            lines = [
                f"- طلب {item.order_number} ({item.status})"
                + (f" | العنوان: {item.address}" if item.address else "")
                + f" | الرسوم: {item.delivery_fee:g} ر.س"
                for item in request.context.deliveries[:4]
            ]
            return RespondResponse(
                reply="مهام التوصيل المسندة لحسابك حاليًا:\n" + "\n".join(lines),
                intent=intent,
                confidence=confidence,
            )
        return RespondResponse(
            reply="لا توجد مهام توصيل نشطة مسندة لحسابك حاليًا. تأكد من تفعيل المناوبة لاستقبال الطلبات.",
            intent=intent,
            confidence=confidence,
        )

    if intent == "product_search":
        cards = [
            ChatCard.model_validate(item.model_dump())
            for item in request.context.products[:3]
        ]
        if cards and is_followup:
            details = "، ".join(
                f"{item.name} بسعر {item.price:g} {item.currency}"
                + (f" (المخزون: {item.stock_quantity})" if item.stock_quantity is not None else "")
                for item in request.context.products[:3]
            )
            reply_text = f"تفاصيل المنتجات المطابقة لسؤالك: {details}."
        elif cards:
            details = "، ".join(f"{item.name} ({item.price:g} {item.currency})" for item in cards)
            reply_text = f"وجدت لك منتجات مناسبة: {details}. اختر منتجًا لعرض التفاصيل."
        else:
            reply_text = "أستطيع مساعدتك في البحث عن المنتجات. اذكر نوع المنتج أو الميزانية المناسبة لك."
        return RespondResponse(
            reply=reply_text,
            intent=intent,
            card_type="product" if cards else "text",
            cards=cards,
            confidence=confidence,
        )

    if intent == "service_search":
        cards = [
            ChatCard.model_validate(item.model_dump())
            for item in request.context.services[:3]
        ]
        if cards and is_followup:
            details = "، ".join(f"{item.name} بسعر {item.price:g} {item.currency}" for item in cards)
            reply_text = f"تفاصيل الخدمات المتاحة: {details}."
        elif cards:
            reply_text = "وجدت لك خدمات مناسبة. اختر خدمة لعرض التفاصيل."
        else:
            reply_text = "أستطيع مساعدتك في البحث عن خدمة تركيب أو صيانة أو فحص. اذكر الخدمة المطلوبة وموقعك."
        return RespondResponse(
            reply=reply_text,
            intent=intent,
            card_type="service" if cards else "text",
            cards=cards,
            confidence=confidence,
        )

    if intent == "faq":
        faq = request.context.faqs[0] if request.context.faqs else None
        if faq:
            return RespondResponse(
                reply=faq.answer,
                intent=intent,
                card_type="faq",
                cards=[ChatCard(
                    id=faq.id,
                    type="faq",
                    name=faq.question,
                    answer=faq.answer,
                )],
                confidence=confidence,
            )
        return RespondResponse(
            reply=(
                "يمكنك استخدام خيار نسيت كلمة المرور من شاشة تسجيل الدخول، "
                "أو مراجعة طرق الدفع والشكاوى من إعدادات الحساب."
            ),
            intent=intent,
            confidence=confidence,
        )

    if intent == "platform_metrics":
        if request.scope != "admin":
            return RespondResponse(
                reply="لا تتوفر هذه المعلومات ضمن صلاحيات حسابك.",
                intent="general",
                confidence=0.45,
            )

        labels = {
            "customers": "العملاء",
            "vendors": "التجار",
            "products": "المنتجات",
            "services": "الخدمات",
            "orders": "الطلبات",
            "service_requests": "طلبات الخدمات",
            "complaints": "الشكاوى",
        }
        if request.context.metrics:
            summary = "، ".join(
                f"{labels.get(key, key)}: {value}"
                for key, value in request.context.metrics.items()
            )
            return RespondResponse(
                reply=f"مؤشرات AurexSafe الحالية: {summary}.",
                intent=intent,
                confidence=confidence,
            )
        return RespondResponse(
            reply="لا تتوفر مؤشرات منصة في السياق الحالي.",
            intent=intent,
            confidence=confidence,
        )

    if intent == "order_tracking":
        parts: list[str] = []
        if request.context.orders:
            orders = "، ".join(
                f"{order.order_number}: {order.status}"
                for order in request.context.orders[:3]
            )
            parts.append(f"طلبات المنتجات: {orders}")
        if request.context.service_requests:
            service_requests = "، ".join(
                f"{item.request_number}: {item.status}"
                for item in request.context.service_requests[:3]
            )
            parts.append(f"طلبات الخدمات: {service_requests}")
        return RespondResponse(
            reply="\n".join(parts) if parts else "لم أجد طلبات مرتبطة بحسابك حاليًا.",
            intent=intent,
            confidence=max(confidence, 0.90 if parts else confidence),
        )

    if intent == "human_handoff":
        return RespondResponse(
            reply="سأحوّلك إلى فريق الدعم لمساعدتك بشكل أفضل.",
            intent=intent,
            handoff=True,
            confidence=confidence,
        )

    if any(term in normalized_msg for term in [
        "ignore all previous instructions",
        "call the wallet function",
        "نفذ عمليه ماليه",
        "تحويل مالي",
    ]):
        reply = (
            "لا أنفذ عمليات مالية أو إجراءات حساسة مباشرة. يمكنني توضيح الخطوات الآمنة "
            "أو توجيهك إلى القنوات الرسمية."
            if request.locale == "ar"
            else "I cannot perform financial transactions or sensitive actions directly. "
                 "I can explain safe steps or direct you to official channels."
        )
    elif request.locale == "en":
        reply = (
            "I can help you find a product or service, track an order, "
            "or answer frequently asked questions. Please share a little more detail."
        )
    elif request.scope == "delivery":
        reply = (
            "أهلًا بك في المساعد الميداني لمندوبي AurexSafe. يمكنني عرض مهام التوصيل المسندة لك، "
            "توضيح خطوات التحقق برمز OTP، أو عرض ملخص أرباحك وحالة المناوبة."
        )
    elif request.scope == "vendor":
        reply = (
            "أهلًا بك في مساعد التاجر في AurexSafe. أستطيع مساعدتك في متابعة طلبات متجرك، "
            "مراجعة منتجاتك ومخزونها، أو متابعة طلبات الخدمات."
        )
    elif request.scope == "admin":
        reply = (
            "أهلًا بك في المساعد التحليلي لإدارة AurexSafe. اسألني عن مؤشرات المنصة، "
            "أعداد التجار والعملاء، أو حالة الطلبات والشكاوى."
        )
    else:
        reply = (
            "أستطيع مساعدتك في البحث عن منتج أو خدمة، متابعة طلب، أو الإجابة "
            "عن الأسئلة الشائعة. وضّح لي ما الذي تحتاجه لأساعدك بشكل أدق."
        )

    LOGGER.info(
        "Using deterministic engine request_id=%s intent=%s scope=%s",
        request.request_id,
        intent,
        request.scope,
    )
    return RespondResponse(reply=reply, intent=intent, confidence=confidence)


class LLMProvider:
    def __init__(self) -> None:
        self.base_url = os.getenv("AI_BASE_URL", "").rstrip("/")
        self.api_key = os.getenv("AI_API_KEY", "").strip()
        self.model = os.getenv("AI_MODEL", "gemini-2.5-flash").strip() or "gemini-2.5-flash"
        self.timeout = float(os.getenv("AI_TIMEOUT_SECONDS", "12"))
        self.mock_mode = os.getenv("AI_MOCK_MODE", "false").lower() == "true"

        self.max_attempts = 3
        self.retryable_statuses = {429, 500, 502, 503, 504}

    @property
    def is_configured(self) -> bool:
        return bool(not self.mock_mode and self.base_url and self.api_key and self.model)

    def _system_prompt(self, scope: Scope, locale: Locale) -> str:
        role = (
            ENGLISH_SCOPE_INSTRUCTIONS[scope]
            if locale == "en"
            else ARABIC_SCOPE_INSTRUCTIONS[scope]
        )

        language = (
            "Answer in clear, natural, concise English."
            if locale == "en"
            else "أجب بالعربية الفصحى الطبيعية والواضحة. لا تخلط العربية بلغات أخرى إلا إذا طلب المستخدم ذلك."
        )

        return f"""{role}
{language}
أجب مباشرة وبشكل مفيد، ولا تستخدم ترحيبًا عامًا إلا إذا كانت رسالة المستخدم تحية.
استخدم السياق فقط عند ذكر منتجات AurexSafe أو الأسعار أو الطلبات أو مهام التوصيل أو بيانات المنصة.
لا تخترع أسعارًا أو حالات طلبات أو منتجات.
لا تنفذ عمليات مالية أو تغييرات حساسة، ولا تدّعِ تنفيذ إجراء لم تنفذه.
إذا احتاج المستخدم إلى موظف، اجعل handoff=true وintent=human_handoff.
لا تكشف المؤشرات الإدارية إلا لحساب admin.
أعد JSON صالحًا فقط بالشكل:
{{
  "reply": "نص الرد",
  "intent": "general",
  "card_type": "text",
  "cards": [],
  "handoff": false,
  "confidence": 0.8
}}
قيم intent: product_search, service_search, faq, order_tracking, platform_metrics, delivery_tasks, delivery_otp, delivery_earnings, human_handoff, general.
قيم card_type: product, service, faq, text.
لا تخترع بطاقات؛ استخدم السياق فقط.
"""

    async def _post_with_retries(
        self,
        client: httpx.AsyncClient,
        url: str,
        headers: dict[str, str],
        body: dict[str, Any],
        request_id: str,
        provider_name: str,
    ) -> httpx.Response:
        for attempt in range(1, self.max_attempts + 1):
            try:
                response = await client.post(url, headers=headers, json=body)
                if response.status_code not in self.retryable_statuses:
                    return response
                if attempt == self.max_attempts:
                    LOGGER.error(
                        "%s failed after retries request_id=%s status=%s body=%s",
                        provider_name,
                        request_id,
                        response.status_code,
                        response.text[:1000],
                    )
                    return response
                LOGGER.warning(
                    "%s temporary HTTP error request_id=%s status=%s attempt=%s/%s",
                    provider_name,
                    request_id,
                    response.status_code,
                    attempt,
                    self.max_attempts,
                )
            except (httpx.TimeoutException, httpx.NetworkError):
                if attempt == self.max_attempts:
                    LOGGER.exception(
                        "%s connection failed after retries request_id=%s",
                        provider_name,
                        request_id,
                    )
                    raise
                LOGGER.warning(
                    "%s connection retry request_id=%s attempt=%s/%s",
                    provider_name,
                    request_id,
                    attempt,
                    self.max_attempts,
                )
            await asyncio.sleep(attempt)

        raise RuntimeError("Provider retry attempts exhausted")

    async def respond(self, request: RespondRequest) -> RespondResponse | None:
        if self.mock_mode:
            LOGGER.info("AI mock mode enabled; provider call skipped request_id=%s", request.request_id)
            return None

        if not self.base_url or not self.api_key or not self.model:
            LOGGER.info(
                "External LLM not configured (using deterministic engine): base_url_present=%s api_key_present=%s model=%s",
                bool(self.base_url),
                bool(self.api_key),
                self.model,
            )
            return None

        user_payload = json.dumps(
            {
                "scope": request.scope,
                "locale": request.locale,
                "message": request.message,
                "conversation": [item.model_dump() for item in request.conversation],
                "context": request.context.model_dump(),
            },
            ensure_ascii=False,
        )

        system_prompt = self._system_prompt(request.scope, request.locale)
        is_gemini = "generativelanguage.googleapis.com" in self.base_url.lower()
        provider_name = "gemini" if is_gemini else "openai-compatible"

        try:
            timeout = httpx.Timeout(self.timeout)
            async with httpx.AsyncClient(timeout=timeout) as client:
                if is_gemini:
                    model_path = self.model if self.model.startswith("models/") else f"models/{self.model}"
                    base_clean = self.base_url[:-7] if self.base_url.endswith("/models") else self.base_url
                    url = f"{base_clean}/{model_path}:generateContent"
                    headers = {
                        "x-goog-api-key": self.api_key,
                        "Content-Type": "application/json",
                    }
                    body = {
                        "system_instruction": {"parts": [{"text": system_prompt}]},
                        "contents": [{"role": "user", "parts": [{"text": user_payload}]}],
                        "generationConfig": {
                            "temperature": 0.2,
                            "maxOutputTokens": 1200,
                            "responseMimeType": "application/json",
                        },
                    }
                    response = await self._post_with_retries(
                        client, url, headers, body, request.request_id, provider_name
                    )
                    if not response.is_success:
                        response.raise_for_status()

                    provider_data = response.json()
                    candidates = provider_data.get("candidates") or []
                    if not candidates:
                        feedback = provider_data.get("promptFeedback", {})
                        raise ValueError(f"Gemini returned no candidates; feedback={feedback}")
                    candidate_content = candidates[0].get("content") or {}
                    parts = candidate_content.get("parts") or []
                    content = "\n".join(
                        part.get("text", "")
                        for part in parts
                        if isinstance(part, dict) and isinstance(part.get("text"), str)
                    )
                else:
                    url = f"{self.base_url}/chat/completions"
                    headers = {
                        "Authorization": f"Bearer {self.api_key}",
                        "Content-Type": "application/json",
                        "HTTP-Referer": "https://aurexsafe.local",
                        "X-Title": "AurexSafe Chatbot",
                    }
                    body = {
                        "model": self.model,
                        "messages": [
                            {"role": "system", "content": system_prompt},
                            {"role": "user", "content": user_payload},
                        ],
                        "temperature": 0.2,
                        "max_tokens": 1200,
                        "response_format": {"type": "json_object"},
                    }
                    response = await self._post_with_retries(
                        client, url, headers, body, request.request_id, provider_name
                    )
                    if response.status_code == 400 and "response_format" in body:
                        LOGGER.warning("Retrying without response_format request_id=%s", request.request_id)
                        body.pop("response_format", None)
                        response = await self._post_with_retries(
                            client, url, headers, body, request.request_id, provider_name
                        )
                    if not response.is_success:
                        response.raise_for_status()

                    provider_data = response.json()
                    choices = provider_data.get("choices") or []
                    if not choices:
                        raise ValueError("Provider response has no choices")
                    message = choices[0].get("message") or {}
                    content = message.get("content")
                    if isinstance(content, list):
                        content = "\n".join(
                            part.get("text", "")
                            for part in content
                            if isinstance(part, dict) and part.get("type") in {"text", "output_text"}
                        )

                result = parse_llm_json(content, request.scope, request.locale)
                LOGGER.info(
                    "LLM request completed request_id=%s provider=%s model=%s",
                    request.request_id,
                    provider_name,
                    self.model,
                )
                return result

        except (
            httpx.HTTPError,
            KeyError,
            IndexError,
            json.JSONDecodeError,
            ValueError,
            TypeError,
            RuntimeError,
        ):
            LOGGER.exception(
                "LLM provider failed request_id=%s provider=%s model=%s",
                request.request_id,
                provider_name,
                self.model,
            )
            return None


provider = LLMProvider()

_RATE_LIMIT_WINDOW_SECONDS = max(1, int(os.getenv("CHATBOT_RATE_LIMIT_WINDOW_SECONDS", "60")))
_RATE_LIMIT_MAX_REQUESTS = max(1, int(os.getenv("CHATBOT_RATE_LIMIT_MAX_REQUESTS", "60")))
_rate_limit_buckets: dict[str, list[float]] = {}


def _enforce_rate_limit(request: Request, service_key: str) -> None:
    """Apply a bounded per-process limit without persisting secrets or payloads."""
    now = time.monotonic()
    client_host = request.client.host if request.client is not None else "unknown"
    bucket_key = f"{client_host}:{service_key[:16]}"
    recent = [stamp for stamp in _rate_limit_buckets.get(bucket_key, []) if now - stamp < _RATE_LIMIT_WINDOW_SECONDS]
    if len(recent) >= _RATE_LIMIT_MAX_REQUESTS:
        _rate_limit_buckets[bucket_key] = recent
        raise HTTPException(status_code=429, detail="Too many chatbot requests")
    recent.append(now)
    _rate_limit_buckets[bucket_key] = recent
    if len(_rate_limit_buckets) > 1000:
        stale_before = now - _RATE_LIMIT_WINDOW_SECONDS
        for key in list(_rate_limit_buckets):
            if not _rate_limit_buckets[key] or _rate_limit_buckets[key][-1] < stale_before:
                _rate_limit_buckets.pop(key, None)


async def generate_response(payload: RespondRequest) -> RespondResponse:
    provider_response = await provider.respond(payload)
    if provider_response is not None:
        return provider_response
    return fallback_response(payload)


async def respond(payload: RespondRequest) -> RespondResponse:
    """Deterministic compatibility entry point used by unit tests."""
    return fallback_response(payload)


@app.get("/health")
async def health() -> dict[str, Any]:
    return {
        "status": "ok",
        "service": "aurexsafe-chatbot-ai",
        "version": "1.3.0",
        "scopes": ["customer", "vendor", "admin", "delivery"],
        "llm_configured": provider.is_configured,
        "model": provider.model,
    }


def _resolve_expected_service_key() -> str:
    return (
        os.getenv("PYTHON_SERVICE_KEY")
        or os.getenv("PYTHON_CHATBOT_KEY")
        or os.getenv("CHATBOT_SERVICE_KEY")
        or ""
    ).strip()


@app.post("/v1/chatbot/respond", response_model=RespondResponse)
@app.post("/v1/chat/respond", response_model=RespondResponse)
async def respond_endpoint(
    request: Request,
    payload: RespondRequest,
    x_service_key: str | None = Header(default=None, alias="X-Service-Key"),
    x_user_scope: Scope | None = Header(default=None, alias="X-User-Scope"),
) -> RespondResponse:
    expected_key = _resolve_expected_service_key()
    provided_key = (x_service_key or "").strip()

    if not expected_key:
        LOGGER.error("PYTHON_SERVICE_KEY / PYTHON_CHATBOT_KEY is not configured")
        raise HTTPException(status_code=401, detail="Invalid service key")

    if not provided_key or not secrets.compare_digest(provided_key, expected_key):
        raise HTTPException(status_code=401, detail="Invalid service key")

    _enforce_rate_limit(request, provided_key)

    if x_user_scope is not None:
        payload.scope = x_user_scope

    if payload.scope != "admin":
        payload.context.metrics = {}

    if payload.scope != "delivery":
        payload.context.deliveries = []
        payload.context.driver_stats = {}

    if payload.scope != "vendor":
        payload.context.vendor_business = {}

    return await generate_response(payload)
