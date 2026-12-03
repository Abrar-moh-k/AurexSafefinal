"""Generates Figma-importable SVG frames for the AurexSafe screens.

Each frame is a standalone 1:1 SVG (390x844 phones, 1440x900 web) drawn with the
real palette from the Flutter token files, so it imports into Figma as editable
vectors and matches what the apps actually render. RTL is baked in.

Run:  python3 design/generate_figma_frames.py
"""
import json
import pathlib

OUT = pathlib.Path(__file__).parent / "figma-frames"
OUT.mkdir(parents=True, exist_ok=True)

FONT = "Cairo, Poppins, -apple-system, Segoe UI, sans-serif"

PALETTE = {
    "delivery": {
        "bg": "#FAFAFA", "surface": "#FFFFFF", "ink": "#262629", "muted": "#7A7A86",
        "primary": "#262629", "accent": "#D6CCFA", "accent_tint": "#EEEAFC",
        "success": "#B6F2CF", "danger": "#C62828", "border": "#ECEAF2",
    },
    "customer": {
        "bg": "#FAFAFC", "surface": "#FFFFFF", "ink": "#181A20", "muted": "#6E7485",
        "primary": "#FF6A00", "accent": "#FFB36B", "accent_tint": "#FFF3E8",
        "success": "#10B981", "danger": "#C62828", "border": "#ECEEF2",
    },
    "vendor": {
        "bg": "#FAF8F5", "surface": "#FFFFFF", "ink": "#151726", "muted": "#5E6478",
        "primary": "#5B2EFF", "accent": "#D99B26", "accent_tint": "#E8E0FF",
        "success": "#10B981", "danger": "#EF4444", "border": "#E6E2DC",
    },
    "admin": {
        "bg": "#F5F6FA", "surface": "#FFFFFF", "ink": "#1C1E26", "muted": "#646B82",
        "primary": "#3259E8", "accent": "#5B7CFA", "accent_tint": "#DCE5FF",
        "success": "#1E9E6A", "danger": "#D93848", "border": "#E1E5F0",
    },
}


def esc(text):
    return (text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"))


class Frame:
    """Tiny SVG builder — everything is emitted RTL so mirrors read correctly."""

    def __init__(self, name, width, height, theme):
        self.name, self.w, self.h = name, width, height
        self.c = PALETTE[theme]
        self.parts = []
        self.defs = []

    # ---------------------------------------------------------------- helpers
    def rect(self, x, y, w, h, fill="none", r=0, stroke=None, opacity=1.0, dash=None):
        extra = f' stroke="{stroke}" stroke-width="1"' if stroke else ""
        if dash:
            extra += f' stroke-dasharray="{dash}"'
        op = f' opacity="{opacity}"' if opacity != 1.0 else ""
        self.parts.append(
            f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}"{extra}{op}/>'
        )

    def text(self, x, y, content, size=14, fill=None, weight=400, anchor="start", opacity=1.0, family=FONT):
        fill = fill or self.c["ink"]
        op = f' opacity="{opacity}"' if opacity != 1.0 else ""
        self.parts.append(
            f'<text x="{x}" y="{y}" font-family="{family}" font-size="{size}" font-weight="{weight}" '
            f'fill="{fill}" text-anchor="{anchor}" direction="rtl"{op}>{esc(content)}</text>'
        )

    def circle(self, cx, cy, r, fill="none", stroke=None, opacity=1.0):
        extra = f' stroke="{stroke}" stroke-width="1.5"' if stroke else ""
        op = f' opacity="{opacity}"' if opacity != 1.0 else ""
        self.parts.append(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{fill}"{extra}{op}/>')

    def pill(self, x, y, label, fill, color=None, size=11):
        width = 14 + len(label) * (size * 0.58)
        self.rect(x, y, width, size + 12, fill=fill, r=(size + 12) / 2)
        self.text(x + width / 2, y + size + 3.5, label, size=size, fill=color or self.c["ink"],
                  weight=700, anchor="middle")
        return width

    def card(self, x, y, w, h, r=18, fill=None, stroke=None):
        self.rect(x, y, w, h, fill=fill or self.c["surface"], r=r, stroke=stroke or self.c["border"])

    def status_bar(self):
        self.rect(0, 0, self.w, 44, fill=self.c["bg"])
        self.text(self.w - 24, 27, "9:41", size=13, weight=700, anchor="end")
        self.text(24, 27, "▮▮▮  ⌁", size=12, fill=self.c["muted"])

    def app_bar(self, title, subtitle=None, back=True, avatar=False):
        y = 44
        self.rect(0, y, self.w, 60 if not subtitle else 74, fill=self.c["surface"])
        self.rect(0, y + (60 if not subtitle else 74) - 1, self.w, 1, fill=self.c["border"])
        if back:
            self.text(self.w - 26, y + 38, "›", size=26, fill=self.c["ink"])
        self.text(self.w - 52, y + 36, title, size=18, weight=800, anchor="end")
        if subtitle:
            self.text(self.w - 52, y + 58, subtitle, size=12, fill=self.c["muted"], anchor="end")
        if avatar:
            self.circle(32, y + 32, 17, fill=self.c["accent_tint"])
        return y + (60 if not subtitle else 74)

    def home_indicator(self):
        self.rect(self.w / 2 - 67, self.h - 22, 134, 5, fill=self.c["ink"], r=3, opacity=0.25)

    def bottom_nav(self, items, active=0):
        top = self.h - 78
        self.rect(0, top, self.w, 78, fill=self.c["surface"])
        self.rect(0, top, self.w, 1, fill=self.c["border"])
        step = self.w / len(items)
        for i, label in enumerate(items):
            cx = self.w - step * (i + 0.5)  # RTL: first item on the right
            color = self.c["primary"] if i == active else self.c["muted"]
            self.rect(cx - 13, top + 16, 26, 20, fill=color, r=6,
                      opacity=1.0 if i == active else 0.45)
            self.text(cx, top + 56, label, size=10.5, fill=color, anchor="middle",
                      weight=800 if i == active else 500)
        self.home_indicator()

    def save(self):
        body = "\n".join(f"  {p}" for p in self.parts)
        defs = f"<defs>{''.join(self.defs)}</defs>" if self.defs else ""
        svg = (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}" '
            f'viewBox="0 0 {self.w} {self.h}" role="img" aria-label="{esc(self.name)}">\n'
            f'  <title>{esc(self.name)}</title>\n'
            f'  <rect width="{self.w}" height="{self.h}" fill="{self.c["bg"]}"/>\n'
            f'{defs}\n{body}\n</svg>\n'
        )
        path = OUT / f"{self.name}.svg"
        path.write_text(svg, encoding="utf-8")
        return path


# --------------------------------------------------------------------- Delivery
def delivery_shift_home():
    f = Frame("delivery-01-home-shift", 390, 844, "delivery")
    f.status_bar()
    y = f.app_bar("مهام اليوم", "الوردية الصباحية • 08:00 – 14:00", back=False, avatar=True)
    # shift toggle card
    f.card(20, y + 16, 350, 96, r=20, fill=f.c["ink"])
    f.text(346, y + 48, "الوردية مفتوحة", size=17, fill="#FFFFFF", weight=800, anchor="end")
    f.text(346, y + 72, "متاح لاستقبال المهام", size=12, fill=f.c["accent"], anchor="end")
    f.rect(272, y + 40, 62, 32, fill=f.c["success"], r=16)
    f.circle(318, y + 56, 13, fill="#FFFFFF")
    # KPI row
    kpis = [("مكتملة", "12", f.c["success"]), ("قيد التنفيذ", "2", f.c["accent"]), ("الأرباح", "184.50", "#FFFFFF")]
    for i, (label, value, color) in enumerate(kpis):
        x = 20 + i * 118
        f.card(x, y + 124, 110, 78, r=16)
        f.text(x + 95, y + 158, value, size=20, weight=800, anchor="end", fill=color if color != "#FFFFFF" else f.c["ink"])
        f.text(x + 95, y + 180, label, size=11, fill=f.c["muted"], anchor="end")
    # task cards
    f.text(370, y + 236, "المهام المسندة", size=15, weight=800, anchor="end")
    tasks = [
        ("#AX-2841", "حي النرجس • 3.2 كم", "out for delivery", f.c["accent"], "متوجه للعميل"),
        ("#AX-2838", "شارع التخصصي • 1.8 كم", "picked up", f.c["success"], "تم الاستلام"),
    ]
    ty = y + 252
    for code, place, _, tint, state in tasks:
        f.card(20, ty, 350, 104, r=18)
        f.rect(288, ty + 16, 66, 24, fill=tint, r=12)
        f.text(321, ty + 32, state, size=10.5, weight=700, anchor="middle")
        f.text(346, ty + 44, code, size=15, weight=800, anchor="end")
        f.text(346, ty + 66, place, size=12, fill=f.c["muted"], anchor="end")
        f.rect(36, ty + 62, 84, 30, fill=f.c["ink"], r=15)
        f.text(78, ty + 81, "التفاصيل", size=11.5, fill="#FFFFFF", weight=700, anchor="middle")
        ty += 116
    f.bottom_nav(["الرئيسية", "المهام", "المحفظة", "الإشعارات", "حسابي"])
    return f.save()


def delivery_documents():
    f = Frame("delivery-02-documents", 390, 844, "delivery")
    f.status_bar()
    y = f.app_bar("الوثائق والتوثيق", "يجب اعتماد الوثائق لتلقي المهام")
    f.card(20, y + 16, 350, 84, r=18, fill=f.c["danger"] + "14", stroke=f.c["danger"] + "33")
    f.text(346, y + 48, "وثيقة واحدة مرفوضة", size=14, weight=800, anchor="end", fill=f.c["danger"])
    f.text(346, y + 68, "أعد رفعها لتعود إلى قائمة المتاحين", size=11.5, fill=f.c["muted"], anchor="end")
    docs = [
        ("الهوية الوطنية", "معتمدة", f.c["success"]),
        ("رخصة القيادة", "قيد المراجعة", f.c["accent"]),
        ("ملكية المركبة", "مرفوضة — الصورة غير واضحة", f.c["danger"]),
        ("تأمين المركبة", "تنتهي خلال 12 يوم", f.c["accent"]),
    ]
    dy = y + 116
    for label, state, color in docs:
        f.card(20, dy, 350, 74, r=16)
        f.circle(44, dy + 37, 18, fill=color + "22")
        f.circle(44, dy + 37, 6, fill=color)
        f.text(330, dy + 32, label, size=13.5, weight=700, anchor="end")
        f.text(330, dy + 52, state, size=11, fill=color, anchor="end")
        f.rect(276, dy + 24, 44, 26, fill=f.c["accent_tint"], r=13)
        f.text(298, dy + 41, "عرض", size=10.5, weight=700, anchor="middle")
        dy += 84
    f.rect(20, dy + 8, 350, 46, fill=f.c["ink"], r=16)
    f.text(195, dy + 37, "رفع وثيقة جديدة", size=13.5, fill="#FFFFFF", weight=800, anchor="middle")
    f.home_indicator()
    return f.save()


def delivery_wallet():
    f = Frame("delivery-03-wallet-payout", 390, 844, "delivery")
    f.status_bar()
    y = f.app_bar("المحفظة والأرباح")
    f.card(20, y + 16, 350, 132, r=22, fill=f.c["ink"])
    f.text(346, y + 50, "الرصيد القابل للسحب", size=12, fill=f.c["accent"], anchor="end")
    f.text(346, y + 88, "1,248.75 ر.س", size=30, weight=800, anchor="end", fill="#FFFFFF")
    f.text(346, y + 112, "منها 42.50 ر.س نقدًا محصّلًا", size=11, fill=f.c["muted"], anchor="end")
    f.rect(36, y + 66, 108, 38, fill=f.c["accent"], r=19)
    f.text(90, y + 90, "طلب تحويل", size=12, fill=f.c["ink"], weight=800, anchor="middle")
    rows = [("الحد الأدنى للتحويل", "20.00 ر.س"), ("رسوم التحويل (1%)", "12.49 ر.س"),
            ("الصافي المتوقع", "1,236.26 ر.س")]
    ry = y + 166
    for label, value in rows:
        f.card(20, ry, 350, 54, r=14)
        f.text(346, ry + 33, label, size=12.5, anchor="end", fill=f.c["muted"])
        f.text(34, ry + 33, value, size=12.5, weight=700)
        ry += 62
    f.text(370, ry + 26, "آخر التحويلات", size=14, weight=800, anchor="end")
    f.card(20, ry + 38, 350, 96, r=16)
    f.pill(300, ry + 52, "تم التحويل", f.c["success"] + "55")
    f.text(346, ry + 74, "تحويل #PO-9921", size=13, weight=700, anchor="end")
    f.text(346, ry + 96, "950.00 ر.س • 18 نوفمبر", size=11.5, fill=f.c["muted"], anchor="end")
    f.text(346, ry + 118, "قيمة الرسوم 9.50 ر.س", size=11, fill=f.c["muted"], anchor="end")
    f.bottom_nav(["الرئيسية", "المهام", "المحفظة", "الإشعارات", "حسابي"], active=2)
    return f.save()


def delivery_settings():
    f = Frame("delivery-04-settings", 390, 844, "delivery")
    f.status_bar()
    y = f.app_bar("الإعدادات", "المظهر والإشعارات والخصوصية")
    f.text(370, y + 40, "المظهر", size=13, weight=800, anchor="end", fill=f.c["muted"])
    seg = ["فاتح", "داكن", "النظام"]
    for i, label in enumerate(seg):
        x = 20 + i * 118
        active = i == 1
        f.rect(x, y + 52, 110, 40, fill=f.c["ink"] if active else f.c["surface"], r=14,
               stroke=None if active else f.c["border"])
        f.text(x + 55, y + 78, label, size=12.5, anchor="middle",
               fill="#FFFFFF" if active else f.c["ink"], weight=700)
    f.text(370, y + 126, "حجم الخط", size=13, weight=800, anchor="end", fill=f.c["muted"])
    sizes = [("صغير", 11), ("افتراضي", 13), ("كبير", 15.5), ("أكبر", 18)]
    for i, (label, size) in enumerate(sizes):
        x = 20 + i * 88
        active = i == 1
        f.rect(x, y + 138, 80, 54, fill=f.c["accent_tint"] if active else f.c["surface"], r=14,
               stroke=f.c["ink"] if active else f.c["border"])
        f.text(x + 40, y + 172, "أ", size=size, anchor="middle", weight=800)
        f.text(x + 40, y + 186, label, size=9.5, anchor="middle", fill=f.c["muted"])
    items = [("الإشعارات والتنبيهات", "مفعّلة"), ("الخصوصية والشروط", ""),
             ("الأجهزة والجلسات", "3 أجهزة"), ("مركز الدعم", ""), ("حذف الحساب", "")]
    iy = y + 216
    f.card(20, iy, 350, len(items) * 56 + 8, r=18)
    for idx, (label, meta) in enumerate(items):
        row = iy + 8 + idx * 56
        f.text(346, row + 32, label, size=13, anchor="end",
               weight=700, fill=f.c["danger"] if "حذف" in label else f.c["ink"])
        if meta:
            f.text(346, row + 50, meta, size=10.5, fill=f.c["muted"], anchor="end")
        f.text(28, row + 34, "‹", size=18, fill=f.c["muted"])
        if idx < len(items) - 1:
            f.rect(34, row + 55, 322, 1, fill=f.c["border"])
    f.bottom_nav(["الرئيسية", "المهام", "المحفظة", "الإشعارات", "حسابي"], active=4)
    return f.save()


# --------------------------------------------------------------------- Customer
def customer_sessions():
    f = Frame("customer-01-sessions", 390, 844, "customer")
    f.status_bar()
    y = f.app_bar("الأجهزة والجلسات", "أنهِ أي جلسة لا تعرفها")
    sessions = [("iPhone 15 • الرياض", "iOS • هذا الجهاز", True, "الآن"),
                ("Samsung S23 • صنعاء", "Android • آخر نشاط", False, "قبل ساعتين"),
                ("Chrome • Windows", "Web • آخر نشاط", False, "أمس")]
    sy = y + 18
    for device, meta, current, when in sessions:
        f.card(20, sy, 350, 96, r=18)
        f.circle(44, sy + 40, 20, fill=f.c["accent_tint"])
        f.circle(44, sy + 40, 8, fill=f.c["primary"])
        f.text(330, sy + 34, device, size=13.5, weight=700, anchor="end")
        f.text(330, sy + 54, meta, size=11, fill=f.c["muted"], anchor="end")
        f.text(330, sy + 76, when, size=10.5, fill=f.c["muted"], anchor="end")
        if current:
            f.pill(252, sy + 62, "هذا الجهاز", f.c["success"] + "55", size=10)
        else:
            f.rect(262, sy + 60, 68, 26, fill=f.c["danger"] + "14", r=13)
            f.text(296, sy + 77, "إنهاء", size=10.5, fill=f.c["danger"], weight=700, anchor="middle")
        sy += 108
    f.rect(20, sy + 10, 350, 48, fill=f.c["surface"], r=16, stroke=f.c["border"])
    f.text(195, sy + 41, "تسجيل الخروج من الأجهزة الأخرى", size=12.5, weight=700, anchor="middle")
    f.rect(20, sy + 68, 350, 48, fill=f.c["danger"] + "12", r=16)
    f.text(195, sy + 99, "تسجيل الخروج من جميع الأجهزة", size=12.5, weight=800,
           anchor="middle", fill=f.c["danger"])
    f.home_indicator()
    return f.save()


def customer_settings():
    f = Frame("customer-02-settings", 390, 844, "customer")
    f.status_bar()
    y = f.app_bar("الإعدادات")
    f.text(370, y + 38, "المظهر", size=12.5, weight=800, anchor="end", fill=f.c["muted"])
    for i, (label, active) in enumerate([("فاتح", True), ("داكن", False), ("النظام", False)]):
        x = 20 + i * 118
        f.rect(x, y + 50, 110, 70, fill=f.c["accent_tint"] if active else f.c["surface"], r=16,
               stroke=f.c["primary"] if active else f.c["border"])
        f.rect(x + 32, y + 62, 46, 30, fill=f.c["surface"] if active else f.c["border"], r=8)
        if active:
            f.rect(x + 33, y + 63, 44, 12, fill=f.c["primary"], r=6)
        f.text(x + 55, y + 110, label, size=11, anchor="middle", weight=700)
    f.text(370, y + 152, "حجم الخط", size=12.5, weight=800, anchor="end", fill=f.c["muted"])
    f.card(20, y + 164, 350, 72, r=16)
    f.rect(34, y + 204, 322, 6, fill=f.c["accent_tint"], r=3)
    f.rect(34, y + 204, 190, 6, fill=f.c["primary"], r=3)
    f.circle(224, y + 207, 11, fill=f.c["surface"], stroke=f.c["primary"])
    f.text(346, y + 190, "افتراضي", size=11.5, weight=700, anchor="end")
    items = [("تعديل الملف الشخصي", ""), ("الإشعارات", "مفعّلة"), ("الخصوصية", ""),
             ("الشروط والأحكام", ""), ("الأجهزة والجلسات", "3"), ("تغيير كلمة المرور", "")]
    iy = y + 254
    f.card(20, iy, 350, len(items) * 54 + 8, r=18)
    for idx, (label, meta) in enumerate(items):
        row = iy + 8 + idx * 54
        f.text(346, row + 31, label, size=12.5, anchor="end", weight=600)
        if meta:
            f.text(346, row + 47, meta, size=10, fill=f.c["muted"], anchor="end")
        f.text(28, row + 33, "‹", size=18, fill=f.c["muted"])
        if idx < len(items) - 1:
            f.rect(34, row + 53, 322, 1, fill=f.c["border"])
    f.bottom_nav(["الرئيسية", "الطلبات", "السلة", "الدعم", "حسابي"], active=4)
    return f.save()


def customer_legal():
    f = Frame("customer-03-legal", 390, 844, "customer")
    f.status_bar()
    y = f.app_bar("سياسة الخصوصية", "آخر تحديث: 22 نوفمبر 2026")
    intro = ("نجمع الحد الأدنى من البيانات اللازمة لتشغيل الطلب: الاسم، وسيلة التواصل، "
             "عنوان التسليم، وسجل الطلبات. لا نبيع بياناتك ولا نشاركها مع أطراف "
             "تسويقية.")
    f.card(20, y + 16, 350, 116, r=18)
    words, line, lines = intro.split(), "", []
    for word in words:
        if len(line) + len(word) > 46:
            lines.append(line)
            line = word
        else:
            line = f"{line} {word}".strip()
    lines.append(line)
    for i, text in enumerate(lines[:4]):
        f.text(350, y + 46 + i * 22, text, size=12, fill=f.c["muted"], anchor="end")
    sections = [("1. البيانات التي نجمعها", True), ("2. كيف نستخدم البيانات", False),
                ("3. مشاركة البيانات مع التجار والمندوبين", False),
                ("4. مدة الاحتفاظ", False), ("5. حقوقك وحذف الحساب", False),
                ("6. التواصل مع مسؤول الخصوصية", False)]
    sy = y + 148
    for title, open_ in sections:
        f.rect(20, sy, 350, 56 if not open_ else 132, fill=f.c["surface"], r=14, stroke=f.c["border"])
        f.text(346, sy + 33, title, size=12.5, weight=700, anchor="end")
        f.text(32, sy + 33, "▾" if open_ else "‸", size=14, fill=f.c["muted"])
        if open_:
            body = ("بيانات الحساب، وسيلة التواصل، العناوين، سجل الطلبات والمدفوعات، "
                    "ومعرّفات الجهاز اللازمة لإرسال إشعارات الطلب فقط.")
            f.text(346, sy + 60, body[:52], size=11, fill=f.c["muted"], anchor="end")
            f.text(346, sy + 80, body[52:], size=11, fill=f.c["muted"], anchor="end")
            f.text(346, sy + 108, "لم يتم إدخال بيانات المشغّل بعد", size=10.5,
                   fill=f.c["primary"], anchor="end", weight=700)
        sy += 64 if not open_ else 140
    f.home_indicator()
    return f.save()


# ----------------------------------------------------------------------- Vendor
def vendor_onboarding_hub():
    f = Frame("vendor-01-onboarding-hub", 390, 844, "vendor")
    f.status_bar()
    y = f.app_bar("اعتماد المنشأة", "التوثيق التجاري KYB", back=False)
    f.card(20, y + 14, 350, 132, r=22, fill=f.c["primary"])
    f.text(346, y + 48, "نسبة الاكتمال", size=11.5, fill="#FFFFFF", anchor="end", opacity=0.85)
    f.text(346, y + 82, "62%", size=32, weight=800, fill="#FFFFFF", anchor="end")
    f.rect(36, y + 98, 318, 8, fill="#FFFFFF", r=4, opacity=0.25)
    f.rect(36, y + 98, 197, 8, fill=f.c["accent"], r=4)
    f.text(346, y + 130, "9 خطوات • الخطوة 6 من 9", size=11, fill="#FFFFFF",
           anchor="end", opacity=0.85)
    steps = [("1. التحقق من التواصل", True), ("2. نوع الكيان والنشاط", True),
             ("3. البيانات القانونية", True), ("4. الممثل النظامي", True),
             ("5. خزنة الوثائق", True), ("6. الهوية التجارية", False),
             ("7. السياسات والتشغيل", False), ("8. الحساب البنكي", False),
             ("9. المراجعة والإرسال", False)]
    sy = y + 162
    for label, done in steps:
        f.rect(20, sy, 350, 46, fill=f.c["surface"], r=12, stroke=f.c["border"])
        f.circle(344, sy + 23, 11, fill=f.c["success"] + "33" if done else f.c["accent_tint"])
        f.text(344, sy + 27, "✓" if done else "•", size=11, anchor="middle",
               fill=f.c["success"] if done else f.c["muted"], weight=800)
        f.text(322, sy + 28, label, size=12, anchor="end",
               weight=700 if not done else 500, fill=f.c["ink"] if not done else f.c["muted"])
        f.text(32, sy + 28, "‹", size=16, fill=f.c["muted"])
        sy += 54
    return f.save()


def vendor_documents():
    f = Frame("vendor-02-documents-vault", 390, 844, "vendor")
    f.status_bar()
    y = f.app_bar("خزنة الوثائق", "مطلوب للاعتماد: 5 وثائق")
    docs = [("السجل التجاري", "مرفوعة • تنتهي 2027/03/12", f.c["success"]),
            ("الرخصة التجارية", "قيد المراجعة", f.c["accent"]),
            ("الشهادة الضريبية", "مطلوبة", f.c["muted"]),
            ("هوية المالك", "مرفوعة", f.c["success"]),
            ("إثبات العنوان", "مطلوبة", f.c["muted"]),
            ("خطاب التفويض", "اختيارية", f.c["muted"])]
    dy = y + 18
    for label, state, color in docs:
        f.card(20, dy, 350, 78, r=16)
        f.rect(34, dy + 20, 38, 38, fill=f.c["accent_tint"], r=10)
        f.text(53, dy + 46, "▤", size=17, anchor="middle", fill=f.c["primary"])
        f.text(330, dy + 34, label, size=13, weight=700, anchor="end")
        f.text(330, dy + 54, state, size=11, fill=color, anchor="end")
        if "مطلوبة" in state:
            f.rect(258, dy + 24, 62, 28, fill=f.c["primary"], r=14)
            f.text(289, dy + 43, "رفع", size=10.5, fill="#FFFFFF", weight=700, anchor="middle")
        dy += 86
    f.home_indicator()
    return f.save()


# ------------------------------------------------------------------------ Admin
def admin_delivery_ops():
    f = Frame("admin-01-delivery-ops", 1440, 900, "admin")
    # sidebar (RTL: right side)
    f.rect(1180, 0, 260, 900, fill="#FFFFFF")
    f.rect(1180, 0, 1, 900, fill=f.c["border"])
    f.text(1416, 52, "AurexSafe", size=17, weight=800, anchor="end")
    f.text(1416, 72, "مركز التحكم", size=10.5, fill=f.c["muted"], anchor="end")
    nav = ["لوحة التحكم", "إدارة المستخدمين", "إدارة التجار", "طلبات المنتجات",
           "إدارة التوصيل والمندوبين", "مركز عمليات التوصيل", "تحويلات أرباح المندوبين",
           "المدفوعات", "سجل التدقيق", "إعدادات النظام"]
    ny = 118
    for label in nav:
        active = label == "مركز عمليات التوصيل"
        if active:
            f.rect(1192, ny - 20, 236, 38, fill=f.c["accent_tint"], r=10)
        f.rect(1400, ny - 8, 16, 16, fill=f.c["primary"] if active else f.c["muted"], r=4,
               opacity=1.0 if active else 0.4)
        f.text(1388, ny + 5, label, size=12.5, anchor="end",
               weight=700 if active else 500, fill=f.c["primary"] if active else f.c["ink"])
        ny += 46
    # top bar
    f.rect(260, 0, 920, 68, fill="#FFFFFF")
    f.rect(260, 67, 920, 1, fill=f.c["border"])
    f.text(1156, 42, "مركز عمليات التوصيل", size=19, weight=800, anchor="end")
    f.circle(300, 34, 16, fill=f.c["accent_tint"])
    f.rect(900, 20, 96, 30, fill=f.c["primary"], r=15)
    f.text(948, 40, "تحديث", size=11.5, fill="#FFFFFF", weight=700, anchor="middle")
    # tabs
    tabs = ["المناوبات", "الوثائق", "الأمان", "الدعم", "التحويلات", "المكافآت"]
    tx = 1140
    for i, label in enumerate(tabs):
        active = i == 0
        width = 44 + len(label) * 7
        f.text(tx - width / 2, 105, label, size=12.5, anchor="middle",
               weight=800 if active else 500, fill=f.c["primary"] if active else f.c["muted"])
        if active:
            f.rect(tx - width / 2, 116, width, 3, fill=f.c["primary"], r=2)
        tx -= width + 12
    # KPI cards
    kpis = [("مناوبات جارية", "3"), ("متاحة للإسناد", "12"), ("وثائق بانتظارك", "7"),
            ("بلاغات أمان مفتوحة", "2")]
    for i, (label, value) in enumerate(kpis):
        x = 280 + i * 224
        f.card(x, 146, 208, 92, r=16)
        f.text(x + 188, 186, value, size=26, weight=800, anchor="end")
        f.text(x + 188, 212, label, size=11.5, fill=f.c["muted"], anchor="end")
    # shift table
    f.card(280, 258, 872, 470, r=18)
    f.text(1132, 292, "جدول المناوبات", size=15, weight=800, anchor="end")
    headers = ["المنطقة", "البداية", "النهاية", "المندوب", "الحالة", "إجراء"]
    colx = [1120, 980, 860, 700, 520, 340]
    for label, x in zip(headers, colx):
        f.text(x, 330, label, size=11, fill=f.c["muted"], anchor="end", weight=700)
    f.rect(296, 344, 840, 1, fill=f.c["border"])
    rows = [("شمال الرياض", "08:00", "14:00", "خالد العمري", "قيد التنفيذ"),
            ("شرق الرياض", "09:00", "15:00", "غير محجوزة", "متاحة"),
            ("وسط الرياض", "14:00", "20:00", "سعد الحربي", "محجوزة"),
            ("جنوب الرياض", "16:00", "22:00", "غير محجوزة", "متاحة"),
            ("غرب الرياض", "20:00", "02:00", "ماجد القحطاني", "مكتملة")]
    ry = 376
    for zone, start, end, driver, status in rows:
        f.text(1120, ry, zone, size=12.5, anchor="end")
        f.text(980, ry, start, size=12, anchor="end", fill=f.c["muted"])
        f.text(860, ry, end, size=12, anchor="end", fill=f.c["muted"])
        f.text(700, ry, driver, size=12, anchor="end")
        color = {"قيد التنفيذ": f.c["success"], "محجوزة": f.c["primary"],
                 "متاحة": f.c["accent"], "مكتملة": f.c["muted"]}[status]
        f.pill(465, ry - 13, status, color + "22", color=color, size=10)
        f.rect(340, ry - 14, 58, 24, fill=f.c["surface"], r=12, stroke=f.c["border"])
        f.text(369, ry + 2, "حذف", size=10, anchor="middle", fill=f.c["danger"], weight=700)
        f.rect(296, ry + 16, 840, 1, fill=f.c["border"])
        ry += 58
    f.text(1132, 694, "٣ مناوبات جارية • ١٢ متاحة للإسناد", size=11, fill=f.c["muted"], anchor="end")
    # side panel: payout summary
    f.card(280, 748, 424, 120, r=18)
    f.text(684, 782, "تحويلات بانتظار الصرف", size=12.5, weight=800, anchor="end")
    f.text(684, 816, "3,420.75 ر.س", size=22, weight=800, anchor="end", fill=f.c["primary"])
    f.text(684, 840, "4 طلبات • رسوم 1%", size=11, fill=f.c["muted"], anchor="end")
    f.card(724, 748, 428, 120, r=18)
    f.text(1132, 782, "الوثائق بانتظار المراجعة", size=12.5, weight=800, anchor="end")
    f.text(1132, 816, "7 وثائق", size=22, weight=800, anchor="end", fill=f.c["accent"])
    f.text(1132, 840, "أقدمها منذ 6 ساعات", size=11, fill=f.c["muted"], anchor="end")
    return f.save()


def admin_permission_matrix():
    f = Frame("admin-02-permission-matrix", 1440, 900, "admin")
    # sidebar (RTL: right)
    f.rect(1180, 0, 260, 900, fill="#FFFFFF")
    f.rect(1180, 0, 1, 900, fill=f.c["border"])
    f.text(1416, 52, "AurexSafe", size=17, weight=800, anchor="end")
    f.text(1416, 72, "مركز التحكم", size=10.5, fill=f.c["muted"], anchor="end")
    nav = ["لوحة التحكم", "إدارة المستخدمين", "إدارة التجار", "المدفوعات", "سجل التدقيق",
           "الأدوار والصلاحيات", "مصفوفة الصلاحيات", "إعدادات النظام"]
    ny = 120
    for label in nav:
        active = label == "مصفوفة الصلاحيات"
        if active:
            f.rect(1192, ny - 20, 236, 38, fill=f.c["accent_tint"], r=10)
        f.rect(1400, ny - 8, 16, 16, fill=f.c["primary"] if active else f.c["muted"], r=4,
               opacity=1.0 if active else 0.4)
        f.text(1388, ny + 5, label, size=12.5, anchor="end",
               weight=700 if active else 500, fill=f.c["primary"] if active else f.c["ink"])
        ny += 46
    # top bar
    f.rect(260, 0, 920, 68, fill="#FFFFFF")
    f.rect(260, 67, 920, 1, fill=f.c["border"])
    f.text(1156, 42, "مصفوفة الصلاحيات", size=19, weight=800, anchor="end")
    f.circle(300, 34, 16, fill=f.c["accent_tint"])
    f.rect(880, 20, 116, 30, fill=f.c["primary"], r=15)
    f.text(938, 40, "تحديث", size=11.5, fill="#FFFFFF", weight=700, anchor="middle")
    # summary strip
    f.card(280, 92, 872, 74, r=16)
    f.text(1132, 122, "٢١ صلاحية · ٧ أدوار", size=15, weight=800, anchor="end")
    f.text(1132, 146, "كل تعديل يُحفظ فورًا ويُسجّل في سجل التدقيق", size=11.5,
           fill=f.c["muted"], anchor="end")
    f.pill(300, 108, "حساسة", f.c["danger"] + "22", color=f.c["danger"], size=10)
    # matrix card
    f.card(280, 182, 872, 600, r=18)
    f.text(1132, 216, "المالية · ٤ صلاحيات", size=15, weight=800, anchor="end")
    f.text(300, 216, "حساسة", size=10.5, fill=f.c["danger"], weight=800)
    roles = ["Super Admin", "Admin", "Finance", "Audit Viewer"]
    colx = [1060, 890, 720, 550]
    f.text(1132, 254, "الصلاحية", size=11.5, fill=f.c["muted"], anchor="end", weight=700)
    for name, x in zip(roles, colx):
        if name == "Super Admin":
            f.rect(x - 14, 240, 12, 12, fill="none", stroke=f.c["muted"], r=2)
        f.text(x, 254, name, size=11, fill=f.c["muted"], anchor="end", weight=700)
    f.rect(296, 268, 840, 1, fill=f.c["border"])
    rows = [("إنشاء طلبات الاسترداد", "manage-refunds", [True, True, True, False]),
            ("اعتماد الاستردادات", "approve-refunds", [True, False, True, False]),
            ("إنشاء طلبات السحب", "manage-withdrawals", [True, True, True, False]),
            ("اعتماد السحوبات", "approve-withdrawals", [True, False, True, False])]
    ry = 306
    for name, slug, grants in rows:
        f.text(1132, ry, name, size=12.5, anchor="end", weight=600)
        f.text(1132, ry + 16, slug, size=10, fill=f.c["muted"], anchor="end")
        for x, granted in zip(colx, grants):
            locked = x == colx[0]
            f.rect(x - 13, ry - 1, 13, 13, r=3,
                   fill=f.c["primary"] if granted else "none",
                   stroke=None if granted else f.c["border"])
            if locked:
                f.rect(x - 13, ry - 1, 13, 13, r=3, fill="none", stroke=f.c["muted"], dash="2 2")
        f.rect(296, ry + 30, 840, 1, fill=f.c["border"])
        ry += 66
    # collapsed modules
    mods = [("التوصيل", "٤"), ("المستخدمون", "٣"), ("الإعدادات", "٢")]
    my = 592
    for label, count in mods:
        f.card(296, my, 840, 44, r=12)
        f.text(1120, my + 27, label, size=12.5, anchor="end", weight=700)
        f.text(660, my + 27, count + " صلاحية", size=11, fill=f.c["muted"], anchor="end")
        f.text(312, my + 27, "›", size=16, fill=f.c["muted"])
        my += 54
    # footnote
    f.text(1132, 812, "الدور المقفل (Super Admin) للعرض فقط — يرفض الخادم أي تعديل عليه",
           size=11, fill=f.c["muted"], anchor="end")
    return f.save()


def main():
    frames = [
        delivery_shift_home(), delivery_documents(), delivery_wallet(), delivery_settings(),
        customer_sessions(), customer_settings(), customer_legal(),
        vendor_onboarding_hub(), vendor_documents(), admin_delivery_ops(),
        admin_permission_matrix(),
    ]

    tokens = {
        "name": "AurexSafe",
        "version": "2026.11",
        "description": "Design tokens shared by the four AurexSafe surfaces. Import with Tokens Studio (Figma) → Create variables.",
        "tokens": {
            brand: {
                "color": {
                    key: {"value": value, "type": "color"}
                    for key, value in palette.items()
                },
                "fontFamily": {"value": FONT.split(",")[0], "type": "fontFamily"},
            }
            for brand, palette in PALETTE.items()
        },
    }
    (OUT / "aurexsafe-design-tokens.json").write_text(
        json.dumps(tokens, indent=2, ensure_ascii=False), encoding="utf-8"
    )

    print(f"generated {len(frames)} frames")
    for frame in frames:
        print(" ", frame.name, f"{frame.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
