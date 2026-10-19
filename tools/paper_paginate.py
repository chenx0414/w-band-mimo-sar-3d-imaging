#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""按《遥测遥控》8–10 页形态对终稿做一次可复算的排版核算。

这不是投稿模板，只是一个**页数测量**：A4、双栏、9 pt 正文、11.5 pt 行距、
图宽 = 栏宽、表用 6 pt 单元格。输出 PDF 的页数用来核对「正文 8–10 页」。

运行：python tools/paper_paginate.py
输出：output/论文/排版核算.pdf（并打印页数）
"""
from __future__ import annotations

import io
import os
import re

from PIL import Image as PILImage
from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_JUSTIFY
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (BaseDocTemplate, Frame, Image, KeepTogether,
                                PageTemplate, Paragraph, Spacer, Table,
                                TableStyle)

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PAPER = os.path.join(ROOT, 'output', '论文')

FONT_PATHS = {
    'SimSun': ['C:/Windows/Fonts/simsun.ttc', '/usr/share/fonts/truetype/simsun/simsun.ttc'],
    'SimHei': ['C:/Windows/Fonts/simhei.ttf', '/usr/share/fonts/truetype/simhei/simhei.ttf'],
}
for _name, _paths in FONT_PATHS.items():
    _path = next((p for p in _paths if os.path.exists(p)), None)
    if not _path:
        raise RuntimeError('CJK 字体缺失：%s；请改 FONT_PATHS' % _name)
    pdfmetrics.registerFont(TTFont(_name, _path, subfontIndex=0))
pdfmetrics.registerFontFamily('SimSun', normal='SimSun', bold='SimHei', italic='SimSun', boldItalic='SimHei')
PAGE_W, PAGE_H = A4
MARGIN_X = 18 * mm
MARGIN_TOP = 18 * mm
MARGIN_BOTTOM = 16 * mm
GUTTER = 6 * mm
COL_W = (PAGE_W - 2 * MARGIN_X - GUTTER) / 2
COL_H = PAGE_H - MARGIN_TOP - MARGIN_BOTTOM

BODY = ParagraphStyle('body', fontName='SimSun', fontSize=9, leading=11.5,
                      alignment=TA_JUSTIFY, wordWrap='CJK', spaceAfter=0.5)
QUOTE = ParagraphStyle('quote', parent=BODY, fontSize=7.6, leading=9.2,
                       textColor=colors.HexColor('#444444'), leftIndent=4 * mm)
H2 = ParagraphStyle('h2', fontName='SimHei', fontSize=12, leading=14,
                    spaceBefore=5, spaceAfter=3, wordWrap='CJK')
H3 = ParagraphStyle('h3', fontName='SimHei', fontSize=10.2, leading=13,
                    spaceBefore=5, spaceAfter=2, wordWrap='CJK')
H4 = ParagraphStyle('h4', fontName='SimHei', fontSize=9.4, leading=12,
                    spaceBefore=4, spaceAfter=1, wordWrap='CJK')
CAP = ParagraphStyle('cap', parent=BODY, fontName='SimSun', fontSize=7.6,
                     leading=9.6, alignment=TA_CENTER, spaceBefore=1, spaceAfter=3)
TCELL = ParagraphStyle('tcell', parent=BODY, fontSize=6.0, leading=7.4,
                       alignment=TA_CENTER, spaceAfter=0)
TCELL_L = ParagraphStyle('tcell_l', parent=TCELL, alignment=0)

GREEK = {
    'alpha': 'α', 'beta': 'β', 'gamma': 'γ', 'delta': 'δ', 'epsilon': 'ε',
    'varepsilon': 'ε', 'zeta': 'ζ', 'eta': 'η', 'theta': 'θ', 'lambda': 'λ',
    'mu': 'μ', 'nu': 'ν', 'xi': 'ξ', 'pi': 'π', 'rho': 'ρ', 'sigma': 'σ',
    'tau': 'τ', 'phi': 'φ', 'varphi': 'φ', 'omega': 'ω', 'Delta': 'Δ',
    'Phi': 'Φ', 'Gamma': 'Γ', 'Lambda': 'Λ', 'Omega': 'Ω',
}


def demath(s: str) -> str:
    s = re.sub(r'\\tag\{[^}]*\}', '', s)
    s = re.sub(r'\\(mathrm|rm|text|mathbf|operatorname)\{([^{}]*)\}', r'\2', s)
    s = re.sub(r'\\(frac)\{([^{}]*)\}\{([^{}]*)\}', r'(\2)/(\3)', s)
    s = re.sub(r'\\(sqrt)\{([^{}]*)\}', r'√(\2)', s)
    s = s.replace('\\times', '×').replace('\\cdot', '·').replace('\\approx', '≈')
    s = s.replace('\\le', '≤').replace('\\ge', '≥').replace('\\lesssim', '≲')
    s = s.replace('\\gtrsim', '≳').replace('\\to', '→').replace('\\infty', '∞')
    s = s.replace('\\pm', '±').replace('\\quad', '  ').replace('\\,', ' ')
    s = s.replace('\\;', ' ').replace('\\!', '').replace('\\ ', ' ')
    s = s.replace('\\max', 'max').replace('\\min', 'min')
    for k, v in GREEK.items():
        s = s.replace('\\' + k, v)
    s = re.sub(r'\\[a-zA-Z]+', '', s)
    s = s.replace('{', '').replace('}', '').replace('$', '')
    s = s.replace('^\\circ', '°').replace('\\circ', '°')
    return s


def inline(s: str) -> str:
    s = s.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')
    s = re.sub(r'\$([^$]*)\$', lambda m: demath(m.group(1)), s)
    s = re.sub(r'\*\*([^*]+)\*\*', r'<b>\1</b>', s)
    s = re.sub(r'`([^`]+)`', r'\1', s)
    return s


def parse_table(lines: list[str]) -> Table:
    rows = []
    for ln in lines:
        if re.match(r'^\|[\s:\-|]+\|$', ln.strip()):
            continue
        cells = [c.strip() for c in ln.strip().strip('|').split('|')]
        rows.append(cells)
    ncol = max(len(r) for r in rows)
    data = []
    for r in rows:
        r = r + [''] * (ncol - len(r))
        data.append([Paragraph(inline(c), TCELL_L if i == 0 else TCELL)
                     for i, c in enumerate(r)])
    widths = [COL_W / ncol] * ncol
    t = Table(data, colWidths=widths, repeatRows=1, hAlign='CENTER')
    t.setStyle(TableStyle([
        ('GRID', (0, 0), (-1, -1), 0.3, colors.HexColor('#888888')),
        ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor('#EEEEEE')),
        ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
        ('LEFTPADDING', (0, 0), (-1, -1), 1.5),
        ('RIGHTPADDING', (0, 0), (-1, -1), 1.5),
        ('TOPPADDING', (0, 0), (-1, -1), 1.2),
        ('BOTTOMPADDING', (0, 0), (-1, -1), 1.2),
    ]))
    return t


def build_story(md: str) -> list:
    lines = md.split('\n')
    story: list = []
    i = 0
    while i < len(lines):
        ln = lines[i]
        s = ln.strip()
        if not s:
            i += 1
            continue
        if s.startswith('!['):
            m = re.match(r'!\[[^\]]*\]\(([^)]+)\)', s)
            if m:
                path = os.path.join(PAPER, m.group(1))
                try:
                    w, h = PILImage.open(path).size
                    iw = COL_W
                    ih = iw * h / w
                    if ih > 120:
                        ih = 120
                    story.append(Image(path, width=iw, height=ih))
                    story.append(Spacer(1, 1))
                except Exception:
                    pass
            i += 1
            continue
        if s == '---':
            story.append(Spacer(1, 4))
            i += 1
            continue
        if s.startswith('## '):
            story.append(Paragraph(inline(s[3:]), H2))
            i += 1
            continue
        if s.startswith('### '):
            story.append(Paragraph(inline(s[4:]), H3))
            i += 1
            continue
        if s.startswith('#### '):
            story.append(Paragraph(inline(s[5:]), H4))
            i += 1
            continue
        if s.startswith('|'):
            block = []
            while i < len(lines) and lines[i].strip().startswith('|'):
                block.append(lines[i].strip())
                i += 1
            try:
                story.append(parse_table(block))
                story.append(Spacer(1, 2))
            except Exception:
                story.append(Paragraph(inline(' '.join(block)), BODY))
            continue
        if s.startswith('$$'):
            block = [s]
            i += 1
            while i < len(lines) and '$$' not in lines[i]:
                block.append(lines[i].strip())
                i += 1
            if i < len(lines):
                block.append(lines[i].strip())
                i += 1
            story.append(Paragraph(inline(' '.join(block)), QUOTE))
            continue
        if s.startswith('> '):
            story.append(Paragraph(inline(s[2:]), QUOTE))
            i += 1
            continue
        if re.match(r'^(\d+\.|[-*]) ', s):
            story.append(Paragraph(inline(s), BODY))
            i += 1
            continue
        story.append(Paragraph(inline(s), BODY))
        i += 1
    return story


def count_pages(text: str) -> int:
    tmp = os.path.join(PAPER, '_paginate_tmp.pdf')
    doc = BaseDocTemplate(tmp, pagesize=A4,
                          leftMargin=MARGIN_X, rightMargin=MARGIN_X,
                          topMargin=MARGIN_TOP, bottomMargin=MARGIN_BOTTOM)
    frames = [
        Frame(MARGIN_X, MARGIN_BOTTOM, COL_W, COL_H, id='c1',
              leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0),
        Frame(MARGIN_X + COL_W + GUTTER, MARGIN_BOTTOM, COL_W, COL_H, id='c2',
              leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0),
    ]
    doc.addPageTemplates([PageTemplate(id='two', frames=frames)])
    doc.build(build_story(text))
    n = doc.page
    if os.path.exists(tmp):
        os.remove(tmp)
    return n


def main() -> None:
    md = io.open(os.path.join(PAPER, '终稿.md'), encoding='utf-8').read()
    out = os.path.join(PAPER, '排版核算.pdf')
    doc = BaseDocTemplate(out, pagesize=A4,
                          leftMargin=MARGIN_X, rightMargin=MARGIN_X,
                          topMargin=MARGIN_TOP, bottomMargin=MARGIN_BOTTOM,
                          title='排版核算：论文终稿')
    frames = [
        Frame(MARGIN_X, MARGIN_BOTTOM, COL_W, COL_H, id='c1',
              leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0),
        Frame(MARGIN_X + COL_W + GUTTER, MARGIN_BOTTOM, COL_W, COL_H, id='c2',
              leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0),
    ]
    def footer(canv, _doc):
        canv.setFont('SimSun', 7)
        canv.setFillColor(colors.HexColor('#666666'))
        canv.drawString(MARGIN_X, 9 * mm, '排版核算：A4 双栏 / 9 pt / 行距 11.5 pt / 图宽=栏宽')
        canv.drawRightString(PAGE_W - MARGIN_X, 9 * mm, str(canv.getPageNumber()))

    doc.addPageTemplates([PageTemplate(id='two', frames=frames, onPage=footer)])

    doc.build(build_story(md))
    body = md.split('## 附录 A')[0]
    tail = '## 附录 A' + md.split('## 附录 A')[1]
    print('pages total =', doc.page)
    print('pages body   =', count_pages(body))
    print('pages app+ref=', count_pages(tail))
    print('written', out)


if __name__ == '__main__':
    main()
