#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
بناء ملف PDF: «دليل التطبيقات والشاشات — AurexSafe» بالعربية.

المتطلبات:
    pip install fpdf2 uharfbuzz
التشغيل:
    python3 build_pdf.py [مسار ملف الإخراج]
"""
from __future__ import annotations

import os
import re
import sys

from fpdf import FPDF
from fpdf.enums import MethodReturnValue

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import content_ar as C  # noqa: E402

PAGE_W, PAGE_H = 210.0, 297.0
LM = 15.0
W = PAGE_W - 2 * LM
TOP = 20.0
BOTTOM = 16.0
TRIGGER = PAGE_H - BOTTOM

INK = (26, 30, 44)
MUTED = (112, 118, 132)
LINE = (224, 228, 236)
NAVY = (14, 19, 38)
TEAL = (16, 122, 112)
WHITE = (255, 255, 255)

APPS = [
    dict(data=C.CUSTOMER, dir="Customer", short="العميل", routes="66 مسارًا", platform="جوال + ويب"),
    dict(data=C.VENDOR, dir="Vendor", short="التاجر", routes="89 مسارًا", platform="جوال / لوحي"),
    dict(data=C.ADMIN, dir="Admin", short="الإدارة", routes="133 مسارًا", platform="لوحة ويب"),
    dict(data=C.DELIVERY, dir="Delivery", short="المندوب", routes="67 مسارًا", platform="جوال"),
]


def tint(c, k=0.88):
    return tuple(int(round(v + (255 - v) * k)) for v in c)


# مقاطع لاتينية (مسارات، أسماء كلاسات، أرقام إصدارات…) تُحاط بعلامات اتجاه
# حتى تبقى ترتيبها صحيحًا داخل السطر العربي ولا تنقلب علامات الترقيم في آخرها.
_LATIN_RUN = re.compile(
    r"[A-Za-z0-9_][A-Za-z0-9 _\-./{}()\[\]:?=&,%|+@#'\"…]*[A-Za-z0-9_)\]}…]|[A-Za-z0-9_]"
)
_HAS_LATIN = re.compile(r"[A-Za-z/_]")


def T(text: str) -> str:
    if not text or "\u200F" in text or "{nb}" in text:
        return text

    def wrap(m):
        run = m.group(0)
        if not _HAS_LATIN.search(run):
            return run
        return "\u200F" + run + "\u200E\u200F"

    return _LATIN_RUN.sub(wrap, text)


def md(text: str) -> str:
    """نص مع تنسيق غامق للعنوان، مع الرجوع للنص العادي إذا احتوى '__'."""
    return text if "__" not in text else text.replace("**", "")


def screens_word(n: int) -> str:
    if n == 1:
        return "شاشة واحدة"
    if n == 2:
        return "شاشتان"
    if 3 <= n <= 10:
        return f"{n} شاشات"
    return f"{n} شاشة"


def find_fonts() -> str:
    cands = [
        os.environ.get("AUREX_FONT_DIR", ""),
        os.path.join(HERE, "fonts"),
        "/tmp/aurex/final/flutter/Customer/assets/fonts/static",
    ]
    for c in cands:
        if c and os.path.exists(os.path.join(c, "Cairo-Regular.ttf")):
            return c
    raise SystemExit("لم يُعثر على خط Cairo — حدّد AUREX_FONT_DIR")


class Guide(FPDF):
    def __init__(self, font_dir: str):
        super().__init__(orientation="P", unit="mm", format="A4")
        self.set_margins(LM, TOP, LM)
        self.set_auto_page_break(True, BOTTOM)
        self.add_font("Cairo", "", os.path.join(font_dir, "Cairo-Regular.ttf"))
        self.add_font("Cairo", "B", os.path.join(font_dir, "Cairo-Bold.ttf"))
        self.set_text_shaping(True, direction="rtl", script="Arab", language="ar")
        self.alias_nb_pages()
        self.chapter = ""
        self._toc_plan: list = []
        self._toc_call = 0

    # ------------------------------------------------------------ text helpers
    def cell(self, w=None, h=None, text="", *args, **kwargs):
        return super().cell(w, h, T(text), *args, **kwargs)

    def multi_cell(self, w, h=None, text="", *args, **kwargs):
        return super().multi_cell(w, h, T(text), *args, **kwargs)

    # ------------------------------------------------------------ header / footer
    def header(self):
        if self.page_no() == 1:
            return
        self.set_font("Cairo", "", 7.5)
        self.set_text_color(*MUTED)
        self.set_xy(LM, 8.5)
        self.cell(W, 5, "AurexSafe — دليل التطبيقات والشاشات", align="R")
        self.set_xy(LM, 8.5)
        self.cell(W, 5, self.chapter, align="L")
        self.set_draw_color(*LINE)
        self.set_line_width(0.2)
        self.line(LM, 15, PAGE_W - LM, 15)
        self.set_y(TOP)

    def redraw_header(self):
        """يعيد رسم ترويسة الصفحة الحالية بعد تغيّر اسم الفصل."""
        self.set_fill_color(*WHITE)
        self.rect(LM - 1, 6.5, W + 2, 9.5, style="F")
        self.header()

    def footer(self):
        if self.page_no() == 1:
            return
        self.set_draw_color(*LINE)
        self.set_line_width(0.2)
        self.line(LM, PAGE_H - 14, PAGE_W - LM, PAGE_H - 14)
        self.set_xy(LM, PAGE_H - 12.5)
        self.set_font("Cairo", "", 8)
        self.set_text_color(*MUTED)
        self.cell(W, 5, f"صفحة {self.page_no()} من {{nb}}", align="C")

    # ------------------------------------------------------------ primitives
    def mh(self, text, w, lh, size, style="", markdown=False) -> float:
        self.set_font("Cairo", style, size)
        return self.multi_cell(
            w, lh, text, align="R", dry_run=True, output=MethodReturnValue.HEIGHT, markdown=markdown
        )

    def para(self, text, w=None, lh=5.6, size=10, style="", color=INK, markdown=False, x=None, fill=None):
        w = W if w is None else w
        self.set_font("Cairo", style, size)
        self.set_text_color(*color)
        if fill:
            self.set_fill_color(*fill)
        self.set_x(LM if x is None else x)
        self.multi_cell(
            w, lh, text, align="R", markdown=markdown, fill=bool(fill), new_x="LMARGIN", new_y="NEXT"
        )

    def bullets(self, items, color, w=None, x=None, size=9.3, lh=5.2, indent=5.5, gap=0.7):
        w = W if w is None else w
        x = LM if x is None else x
        for it in items:
            h = self.mh(it, w - indent, lh, size)
            y = self.get_y()
            self.set_fill_color(*color)
            self.circle(x + w - 2.7, y + lh / 2, 0.8, style="F")
            self.set_font("Cairo", "", size)
            self.set_text_color(*INK)
            self.set_x(x)
            self.multi_cell(w - indent, lh, it, align="R", new_x="LMARGIN", new_y="NEXT")
            self.set_y(y + h + gap)

    def need(self, height):
        if self.get_y() + height > TRIGGER:
            self.add_page()

    def subhead(self, text, color):
        self.need(18)
        y = self.get_y() + 2.5
        self.set_fill_color(*color)
        self.rect(LM + W - 2.4, y + 0.8, 2.4, 6.2, style="F")
        self.set_xy(LM, y)
        self.set_font("Cairo", "B", 12.5)
        self.set_text_color(*color)
        self.cell(W - 4.5, 7.5, text, align="R", new_x="LMARGIN", new_y="NEXT")
        self.set_y(y + 9.5)

    def chapter_band(self, title, color, subtitle):
        y = TOP
        self.set_fill_color(*color)
        self.rect(LM, y, W, 27, style="F")
        self.set_xy(LM + 6, y + 4)
        self.set_font("Cairo", "B", 19)
        self.set_text_color(*WHITE)
        self.cell(W - 12, 10, title, align="R")
        self.set_xy(LM + 6, y + 15.5)
        self.set_font("Cairo", "", 9.5)
        self.set_text_color(*tint(color, 0.8))
        self.cell(W - 12, 6, subtitle, align="R")
        self.set_y(y + 34)

    def kv_table(self, rows, color, label_w=38.0):
        for k, v in rows:
            hv = self.mh(v, W - label_w - 5, 5.2, 9.2)
            h = max(hv, 6.0) + 2.6
            self.need(h + 2)
            y = self.get_y()
            self.set_fill_color(*tint(color, 0.9))
            self.rect(LM, y, label_w, h, style="F")
            self.set_xy(LM + 1.5, y + 1.3)
            self.set_font("Cairo", "B", 9.2)
            self.set_text_color(*color)
            self.cell(label_w - 3, 5.2, k, align="R")
            self.set_xy(LM + label_w + 2.5, y + 1.3)
            self.set_font("Cairo", "", 9.2)
            self.set_text_color(*INK)
            self.multi_cell(W - label_w - 5, 5.2, v, align="R", new_x="LMARGIN", new_y="NEXT")
            self.set_draw_color(*LINE)
            self.set_line_width(0.2)
            self.line(LM, y + h, LM + W, y + h)
            self.set_y(y + h)
        self.ln(3)

    def table3(self, rows, color, widths=(40.0, 42.0, 98.0), heads=("المكوّن", "التقنية", "الدور"), aligns=None):
        self.need(14)
        y = self.get_y()
        self.set_fill_color(*color)
        self.rect(LM, y, W, 8, style="F")
        x = LM + W
        self.set_font("Cairo", "B", 9.2)
        self.set_text_color(*WHITE)
        for j, (head, cw) in enumerate(zip(heads, widths)):
            x -= cw
            self.set_xy(x, y)
            self.cell(cw, 8, head, align=(aligns[j] if aligns else "R"))
        self.set_y(y + 8)
        for i, row in enumerate(rows):
            hs = [self.mh(v, cw - 4, 5.1, 8.8) for v, cw in zip(row, widths)]
            h = max(max(hs), 5.6) + 2.4
            self.need(h + 2)
            y = self.get_y()
            if i % 2 == 0:
                self.set_fill_color(*tint(color, 0.94))
                self.rect(LM, y, W, h, style="F")
            x = LM + W
            for j, (v, cw) in enumerate(zip(row, widths)):
                x -= cw
                self.set_xy(x + 2, y + 1.2)
                self.set_font("Cairo", "B" if j == 0 else "", 8.8)
                self.set_text_color(*(color if j == 0 else INK))
                self.multi_cell(cw - 4, 5.1, v, align=(aligns[j] if aligns else "R"), new_x="LMARGIN", new_y="NEXT")
            self.set_y(y + h)
        self.ln(3)

    # ------------------------------------------------------------ cover
    def cover(self):
        self.add_page()
        self.set_fill_color(*NAVY)
        self.rect(0, 0, PAGE_W, PAGE_H, style="F")
        cols = [a["data"].get("accent", a["data"]["color"]) for a in APPS]
        bw = PAGE_W / 4
        for i, c in enumerate(cols):
            self.set_fill_color(*c)
            self.rect(i * bw, 0, bw, 6, style="F")

        self.set_xy(LM, 40)
        self.set_font("Cairo", "B", 13)
        self.set_text_color(150, 162, 196)
        self.cell(W, 8, "A U R E X S A F E", align="C")
        self.set_xy(LM, 58)
        self.set_font("Cairo", "B", 30)
        self.set_text_color(*WHITE)
        self.cell(W, 14, "دليل التطبيقات والشاشات", align="C")
        self.set_xy(LM, 77)
        self.set_font("Cairo", "", 13)
        self.set_text_color(202, 209, 228)
        self.cell(W, 8, "شرح كامل لفكرة كل شاشة ووظيفتها في التطبيقات الأربعة", align="C")
        self.set_draw_color(92, 104, 140)
        self.set_line_width(0.4)
        self.line(85, 96, 125, 96)

        total = sum(sum(len(g[1]) for g in a["data"]["groups"]) for a in APPS)
        groups = sum(len(a["data"]["groups"]) for a in APPS)
        self.set_xy(LM, 102)
        self.set_font("Cairo", "", 11.5)
        self.set_text_color(168, 178, 204)
        self.cell(W, 8, f"{total} شاشة  ·  4 تطبيقات  ·  {groups} مجموعة  ·  370 مسار API", align="C")

        boxw, gap = 40.0, 6.6
        x0 = (PAGE_W - (4 * boxw + 3 * gap)) / 2
        y = 128
        for i, a in enumerate(APPS):
            d = a["data"]
            c = d.get("accent", d["color"])
            x = x0 + (3 - i) * (boxw + gap)
            n = sum(len(g[1]) for g in d["groups"])
            self.set_fill_color(*c)
            self.rect(x, y, boxw, 34, style="F", round_corners=True, corner_radius=2.5)
            self.set_xy(x, y + 4)
            self.set_font("Cairo", "B", 14)
            self.set_text_color(*WHITE)
            self.cell(boxw, 8, f"تطبيق {a['short']}", align="C")
            self.set_xy(x, y + 14)
            self.set_font("Cairo", "", 9.5)
            self.set_text_color(*tint(c, 0.82))
            self.cell(boxw, 6, screens_word(n), align="C")
            self.set_xy(x, y + 22.5)
            self.set_font("Cairo", "", 8.2)
            self.cell(boxw, 6, a["platform"], align="C")

        self.set_xy(LM, 182)
        self.set_font("Cairo", "B", 11)
        self.set_text_color(202, 209, 228)
        self.cell(W, 7, "العميل  ·  التاجر  ·  الإدارة  ·  المندوب", align="C")
        self.set_xy(LM, 192)
        self.set_font("Cairo", "", 9.5)
        self.set_text_color(150, 162, 196)
        self.cell(W, 6, "منتجات السلامة التقنية والأمن السيبراني  +  الخدمات الهندسية والميدانية", align="C")

        self.set_draw_color(60, 70, 100)
        self.set_line_width(0.2)
        self.line(60, 250, 150, 250)
        self.set_xy(LM, 255)
        self.set_font("Cairo", "", 9)
        self.set_text_color(150, 162, 196)
        self.cell(W, 6, "المصدر: حزمة AurexSafe-2026-Final-Release  ·  إعداد: 3 ديسمبر 2026", align="C")
        self.set_xy(LM, 262)
        self.cell(W, 6, "مراجعة ساكنة للكود — لم يُبنَ المشروع ولم يُشغَّل", align="C")

    # ------------------------------------------------------------ table of contents
    def outline_entries(self):
        ent = [(0, C.INTRO["title"], NAVY)]
        for a in APPS:
            d = a["data"]
            col = d.get("accent", d["color"])
            ent.append((0, d["title"], col))
            for gname, screens in d["groups"]:
                ent.append((1, gname, col))
                for s in screens:
                    ent.append((2, s["name"], col))
        ent.append((0, C.BEHIND["title"], TEAL))
        for title, _ in C.BEHIND["items"]:
            ent.append((1, title, TEAL))
        ent.append((0, C.NOTES["title"], NAVY))
        return ent

    def plan_toc(self):
        spec = {0: (10.5, "B", 7.4), 1: (9.2, "B", 6.3), 2: (8.2, "", 5.4)}
        rows = []
        for lvl, name, color in self.outline_entries():
            size, style, h = spec[lvl]
            self.set_font("Cairo", style, size)
            rows.append((lvl, name, color, size, style, h, len(rows)))
        colw = (W - 8) / 2
        avail = TRIGGER - 46
        pages, col, used = [[]], 0, 0.0
        for i, r in enumerate(rows):
            # عنوان الفصل لا يُترك وحيدًا في آخر العمود دون أول مجموعة تحته
            need_h = r[5] + (rows[i + 1][5] if r[0] == 0 and i + 1 < len(rows) else 0.0)
            if used + need_h > avail:
                if col == 0:
                    col, used = 1, 0.0
                else:
                    pages.append([])
                    col, used = 0, 0.0
            pages[-1].append((r, col, used))
            used += r[5]
        self._toc_plan = pages
        return len(pages), colw

    def render_toc(self, pdf, outline):
        for i, page in enumerate(self._toc_plan):
            if i:
                self.add_page()
            self._draw_toc_page(page, outline)

    def _draw_toc_page(self, page, outline):
        colw = (W - 8) / 2
        self.set_xy(LM, TOP)
        self.set_font("Cairo", "B", 20)
        self.set_text_color(*INK)
        self.cell(W, 10, "الفهرس", align="R", new_x="LMARGIN", new_y="NEXT")
        self.set_font("Cairo", "", 9)
        self.set_text_color(*MUTED)
        self.cell(
            W, 6, "اضغط على أي عنوان للانتقال إليه — العناوين مرتبة من اليمين إلى اليسار", align="R",
            new_x="LMARGIN", new_y="NEXT",
        )
        self.set_draw_color(*LINE)
        self.set_line_width(0.2)
        self.line(LM, 38, LM + W, 38)
        for (lvl, name, color, size, style, h, idx), col, used in page:
            sec = outline[idx]
            y_top = (self.h_pt - sec.dest.top) / self.k
            link = self.add_link(page=sec.page_number, y=max(y_top - 4, 0))
            x = LM + (W - colw) if col == 0 else LM
            y = 46 + used
            indent = 0 if lvl < 2 else 4
            self.set_font("Cairo", style, size)
            self.set_text_color(*(color if lvl == 0 else INK if lvl == 1 else (74, 80, 96)))
            self.set_xy(x + 9, y)
            self.cell(colw - 9 - indent, h, name, align="R", link=link)
            self.set_xy(x, y)
            self.cell(9, h, str(sec.page_number), align="L", link=link)

    # ------------------------------------------------------------ app chapters
    def app_chapter(self, app, idx, total):
        d = app["data"]
        color = d["color"]
        accent = d.get("accent", color)
        self.chapter = d["title"]
        self.add_page()
        self.start_section(d["title"], level=0)

        y = TOP
        self.set_fill_color(*color)
        self.rect(LM, y, W, 44, style="F")
        self.set_fill_color(*accent)
        self.rect(LM, y + 44, W, 2.4, style="F")
        self.set_xy(LM + 6, y + 5)
        self.set_font("Cairo", "", 9)
        self.set_text_color(*tint(color, 0.72))
        self.cell(W - 12, 5, f"التطبيق {idx} من {total}", align="R")
        self.set_xy(LM + 6, y + 11)
        self.set_font("Cairo", "B", 22)
        self.set_text_color(*WHITE)
        self.cell(W - 12, 12, d["title"], align="R")
        self.set_xy(LM + 6, y + 26.5)
        self.set_font("Cairo", "", 10.5)
        self.set_text_color(*tint(color, 0.86))
        self.multi_cell(W - 12, 6, d["tagline"], align="R", new_x="LMARGIN", new_y="NEXT")
        self.set_y(y + 53)

        n = sum(len(g[1]) for g in d["groups"])
        stats = [
            ("الشاشات", str(n)),
            ("المجموعات", str(len(d["groups"]))),
            ("مسارات API", app["routes"]),
            ("المنصة", app["platform"]),
        ]
        boxw = (W - 3 * 4) / 4
        y = self.get_y()
        for i, (k, v) in enumerate(stats):
            x = LM + (3 - i) * (boxw + 4)
            self.set_fill_color(*tint(color, 0.92))
            self.rect(x, y, boxw, 18, style="F")
            self.set_xy(x, y + 2.4)
            self.set_font("Cairo", "B", 13 if len(v) <= 8 else 9.5)
            self.set_text_color(*color)
            self.cell(boxw, 7, v, align="C")
            self.set_xy(x, y + 11)
            self.set_font("Cairo", "", 8.2)
            self.set_text_color(*MUTED)
            self.cell(boxw, 5, k, align="C")
        self.set_y(y + 25)

        self.subhead("نظرة عامة", color)
        self.kv_table(d["overview"], color)
        self.subhead("خريطة التنقل", color)
        self.bullets(d["navmap"], color)

    def group_heading(self, title, count, color):
        self.need(46)
        y = self.get_y() + 3
        self.set_fill_color(*tint(color, 0.9))
        self.rect(LM, y, W, 11.5, style="F")
        self.set_fill_color(*color)
        self.rect(LM + W - 3.2, y, 3.2, 11.5, style="F")
        self.set_xy(LM + 4, y)
        self.set_font("Cairo", "B", 13)
        self.set_text_color(*color)
        self.cell(W - 9, 11.5, title, align="R")
        self.set_xy(LM + 4, y)
        self.set_font("Cairo", "", 8.5)
        self.set_text_color(*MUTED)
        self.cell(W - 9, 11.5, screens_word(count), align="L")
        self.set_y(y + 15)
        self.start_section(title, level=1)

    def screen_card(self, s, appdir, color):
        ix = LM + 2.5
        bw = W - 5
        HB = 9.0
        path = f"flutter/{appdir}/lib/{s['file']}"
        hp = self.mh(path, bw - 2, 4.2, 7.4)
        idea = md(f"**الفكرة:** {s['idea']}")
        hi = self.mh(idea, bw, 5.5, 9.7, markdown=True)
        hb = sum(self.mh(b, bw - 5.5, 5.2, 9.3) + 0.7 for b in s["bullets"])
        data = md(f"**البيانات:** {s['data']}") if s["data"] else ""
        hd = self.mh(data, bw, 4.9, 8.6, markdown=True) if data else 0.0
        links = md(f"**ينتقل إلى:** {s['links']}") if s["links"] else ""
        hl = self.mh(links, bw, 4.9, 8.6, markdown=True) if links else 0.0
        note = md(f"**ملاحظة:** {s['note']}") if s["note"] else ""
        hn = self.mh(note, bw - 2, 4.7, 8.4, markdown=True) if note else 0.0
        total = (
            HB + hp + 1.8 + 1.8 + hi + 1.8 + hb + 0.8 + 1.4
            + (hd + 0.9 if hd else 0.0)
            + (hl + 0.9 if hl else 0.0)
            + (hn + 3.0 if hn else 0.0)
            + 2.6
        )
        self.need(total + 2)
        self.set_auto_page_break(False)
        y0 = self.get_y()

        # header band
        self.set_fill_color(*color)
        self.rect(LM, y0, W, HB, style="F")
        self.set_xy(ix, y0)
        self.set_font("Cairo", "B", 12)
        self.set_text_color(*WHITE)
        self.cell(bw, HB, s["name"], align="R")
        name_w = self.get_string_width(s["name"])
        cls = s["cls"]
        avail = bw - name_w - 14
        size = 7.6
        self.set_font("Cairo", "", size)
        while size > 6.0 and self.get_string_width(cls) > avail:
            size -= 0.2
            self.set_font("Cairo", "", size)
        if self.get_string_width(cls) > avail:
            while cls and self.get_string_width(cls + "…") > avail:
                cls = cls[:-1]
            cls += "…"
        self.set_xy(ix, y0)
        self.set_text_color(*tint(color, 0.78))
        self.cell(bw, HB, cls, align="L")

        # path band
        y = y0 + HB
        self.set_fill_color(*tint(color, 0.9))
        self.rect(LM, y, W, hp + 1.8, style="F")
        self.set_xy(ix, y + 0.9)
        self.set_font("Cairo", "", 7.4)
        self.set_text_color(70, 76, 92)
        self.multi_cell(bw - 2, 4.2, path, align="R", new_x="LMARGIN", new_y="NEXT")

        # idea
        y += hp + 1.8 + 1.8
        self.set_xy(ix, y)
        self.para(idea, w=bw, lh=5.5, size=9.7, markdown=True, x=ix)
        y += hi + 1.8

        # bullets
        for b in s["bullets"]:
            h = self.mh(b, bw - 5.5, 5.2, 9.3)
            self.set_fill_color(*color)
            self.circle(ix + bw - 2.7, y + 2.6, 0.8, style="F")
            self.set_font("Cairo", "", 9.3)
            self.set_text_color(*INK)
            self.set_xy(ix, y)
            self.multi_cell(bw - 5.5, 5.2, b, align="R", new_x="LMARGIN", new_y="NEXT")
            y += h + 0.7

        y += 0.8
        self.set_draw_color(*LINE)
        self.set_line_width(0.2)
        self.line(ix, y, ix + bw, y)
        y += 1.4
        if data:
            self.set_xy(ix, y)
            self.para(data, w=bw, lh=4.9, size=8.6, color=(58, 64, 82), markdown=True, x=ix)
            y += hd + 0.9
        if links:
            self.set_xy(ix, y)
            self.para(links, w=bw, lh=4.9, size=8.6, color=(58, 64, 82), markdown=True, x=ix)
            y += hl + 0.9
        if note:
            y += 0.6
            self.set_fill_color(*tint(color, 0.88))
            self.rect(ix - 1, y, bw + 2, hn + 2.4, style="F")
            self.set_xy(ix + 1, y + 1.2)
            self.para(note, w=bw - 2, lh=4.7, size=8.4, color=(58, 64, 82), markdown=True, x=ix + 1)
            y += hn + 3.0

        if y > y0 + total + 0.6:
            print(f"تحذير: تجاوز محتوى البطاقة «{s['name']}» إطارها بمقدار {y - y0 - total:.1f} مم")
        self.set_draw_color(*tint(color, 0.55))
        self.set_line_width(0.25)
        self.rect(LM, y0, W, max(total, y - y0), style="D")
        self.set_auto_page_break(True)
        self.set_y(y0 + total + 4.5)

    # ------------------------------------------------------------ other chapters
    def diagram(self):
        self.need(66)
        y = self.get_y() + 2
        boxw, gap = 40.0, (W - 160) / 3
        centers = []
        for i, a in enumerate(APPS):
            d = a["data"]
            c = d.get("accent", d["color"])
            x = LM + W - boxw - i * (boxw + gap)
            n = sum(len(g[1]) for g in d["groups"])
            self.set_fill_color(*tint(c, 0.9))
            self.rect(x, y, boxw, 16, style="F", round_corners=True, corner_radius=2)
            self.set_draw_color(*c)
            self.set_line_width(0.3)
            self.rect(x, y, boxw, 16, style="D", round_corners=True, corner_radius=2)
            self.set_xy(x, y + 2.6)
            self.set_font("Cairo", "B", 10)
            self.set_text_color(*c)
            self.cell(boxw, 6, f"تطبيق {a['short']}", align="C")
            self.set_xy(x, y + 9)
            self.set_font("Cairo", "", 7.6)
            self.set_text_color(*MUTED)
            self.cell(boxw, 5, f"Flutter · {screens_word(n)}", align="C")
            centers.append(x + boxw / 2)
        bus = y + 23
        self.set_draw_color(*MUTED)
        self.set_line_width(0.3)
        for cx in centers:
            self.line(cx, y + 16, cx, bus)
        self.line(min(centers), bus, max(centers), bus)
        bx, bw2 = LM + 10, 96.0
        self.line(bx + bw2 / 2, bus, bx + bw2 / 2, y + 29)
        self.set_fill_color(*NAVY)
        self.rect(bx, y + 29, bw2, 18, style="F", round_corners=True, corner_radius=2)
        self.set_xy(bx, y + 31.5)
        self.set_font("Cairo", "B", 10.5)
        self.set_text_color(*WHITE)
        self.cell(bw2, 6, "الواجهة الخلفية — Laravel 12 + Sanctum", align="C")
        self.set_xy(bx, y + 38.5)
        self.set_font("Cairo", "", 7.8)
        self.set_text_color(190, 198, 220)
        self.cell(bw2, 5, "REST API موحّد · 370 مسارًا · الصلاحيات والبيانات", align="C")
        ax, aw = LM + 134, 46.0
        self.set_fill_color(*tint(TEAL, 0.9))
        self.rect(ax, y + 29, aw, 18, style="F", round_corners=True, corner_radius=2)
        self.set_draw_color(*TEAL)
        self.rect(ax, y + 29, aw, 18, style="D", round_corners=True, corner_radius=2)
        self.set_xy(ax, y + 31.5)
        self.set_font("Cairo", "B", 9.5)
        self.set_text_color(*TEAL)
        self.cell(aw, 6, "المساعد الذكي", align="C")
        self.set_xy(ax, y + 38.5)
        self.set_font("Cairo", "", 7.0)
        self.set_text_color(*MUTED)
        self.cell(aw, 5, "Python FastAPI · منفذ 8010", align="C")
        self.line(bx + bw2, y + 38, ax, y + 38)
        self.set_xy(bx + bw2, y + 32.4)
        self.set_font("Cairo", "", 6.8)
        self.set_text_color(*MUTED)
        self.cell(ax - (bx + bw2), 4, "سياق مقيّد", align="C")
        self.set_y(y + 51)
        self.set_font("Cairo", "", 8.6)
        self.set_text_color(*MUTED)
        self.cell(
            W, 6, "كل التطبيقات تتخاطب مع الخادم فقط؛ الخادم هو مصدر الصلاحيات والبيانات الوحيد.",
            align="C", new_x="LMARGIN", new_y="NEXT",
        )
        self.ln(3)

    def intro_chapter(self):
        # الصفحة الحالية هي الصفحة التي تركها مكان الفهرس
        self.chapter = C.INTRO["title"]
        self.redraw_header()
        self.start_section(C.INTRO["title"], level=0)
        self.chapter_band(C.INTRO["title"], NAVY, "المنصة في صفحة واحدة: أربعة تطبيقات، خادم واحد، ومساعد ذكي")
        for p in C.INTRO["paras"]:
            self.para(p, lh=6.1, size=10.4)
            self.ln(2.2)
        self.subhead("المكوّنات الستة", NAVY)
        self.diagram()
        self.subhead("جدول المكوّنات", NAVY)
        self.table3(C.INTRO["arch"], NAVY)
        self.add_page()
        self.subhead("ملخص التطبيقات الأربعة", NAVY)
        rows = []
        for a in APPS:
            d = a["data"]
            rows.append(
                (
                    d["title"],
                    str(sum(len(g[1]) for g in d["groups"])),
                    str(len(d["groups"])),
                    a["routes"],
                    a["platform"],
                )
            )
        rows.append(("الإجمالي", str(sum(int(r[1]) for r in rows)), str(sum(int(r[2]) for r in rows)), "370 مسارًا", "—"))
        self.table3(
            rows, NAVY, widths=(52.0, 22.0, 26.0, 32.0, 48.0),
            heads=("التطبيق", "الشاشات", "المجموعات", "مسارات API", "المنصة"),
            aligns=("R", "C", "C", "C", "C"),
        )
        self.subhead("المسارات الأساسية في المنصة", NAVY)
        for f in C.INTRO["flow"]:
            label, _, rest = f.partition(": ")
            self.need(14)
            self.para(md(f"**{label}:** {rest}"), lh=5.9, size=10, markdown=True)
            self.ln(2)
        self.subhead("كيف تقرأ هذا الدليل", NAVY)
        self.bullets(C.INTRO["howto"], NAVY, size=9.6, lh=5.5)
        self.subhead("قواعد عامة تحكم كل الشاشات", NAVY)
        self.bullets(C.INTRO["rules"], NAVY, size=9.6, lh=5.5)

    def behind_chapter(self):
        self.chapter = C.BEHIND["title"]
        self.add_page()
        self.start_section(C.BEHIND["title"], level=0)
        self.chapter_band(C.BEHIND["title"], TEAL, "الخادم، الذكاء الاصطناعي، الأمان، ومحرك مطابقة المندوبين")
        for p in C.BEHIND["paras"]:
            self.para(p, lh=6.1, size=10.4)
            self.ln(2.2)
        for title, items in C.BEHIND["items"]:
            self.need(34)
            self.subhead(title, TEAL)
            self.start_section(title, level=1)
            self.bullets(items, TEAL, size=9.6, lh=5.5)
            self.ln(3)

    def notes_chapter(self):
        self.chapter = C.NOTES["title"]
        self.add_page()
        self.start_section(C.NOTES["title"], level=0)
        self.chapter_band(C.NOTES["title"], NAVY, "ما يلزم قبل الإطلاق")
        for p in C.NOTES["paras"]:
            self.para(p, lh=6.1, size=10.4)
            self.ln(2.2)
        self.bullets(C.NOTES["bullets"], NAVY, size=9.8, lh=5.6)
        self.ln(4)
        self.need(20)
        y = self.get_y()
        self.set_fill_color(*tint(NAVY, 0.92))
        self.rect(LM, y, W, 14, style="F")
        self.set_xy(LM + 4, y + 4.4)
        self.set_font("Cairo", "", 9.2)
        self.set_text_color(*NAVY)
        self.cell(W - 8, 6, C.NOTES["closing"], align="C")

    # ------------------------------------------------------------ build
    def build(self):
        self.cover()
        self.chapter = "الفهرس"
        self.add_page()
        pages, _ = self.plan_toc()
        self.insert_toc_placeholder(self.render_toc, pages=pages)
        self.intro_chapter()
        for i, a in enumerate(APPS, 1):
            d = a["data"]
            color = d["color"]
            self.app_chapter(a, i, len(APPS))
            for gname, screens in d["groups"]:
                self.group_heading(gname, len(screens), color)
                for s in screens:
                    self.start_section(s["name"], level=2)
                    self.screen_card(s, a["dir"], color)
        self.behind_chapter()
        self.notes_chapter()


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "AurexSafe_Screens_Guide_AR.pdf")
    pdf = Guide(find_fonts())
    pdf.set_title("دليل التطبيقات والشاشات — AurexSafe")
    pdf.set_subject("شرح شامل لتطبيقات AurexSafe الأربعة وكل شاشاتها")
    pdf.set_author("AurexSafe")
    pdf.set_lang("ar")
    pdf.build()
    pdf.output(out)
    print(f"تم إنشاء الملف: {os.path.abspath(out)} — عدد الصفحات: {pdf.page_no()}")


if __name__ == "__main__":
    main()
