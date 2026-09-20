# -*- coding: utf-8 -*-
"""按《北航毕业设计（论文）格式规定》生成论文前置部分：
封面 / 书脊 / 任务书 / 本人声明 / 题名页+中文摘要 / 英文摘要

这些内容插入到正文之前（pandoc 生成的目录 sdt 之前）。
"""
import os
from copy import deepcopy

from docx.shared import Pt, Cm, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, 'assets')
LOGO = os.path.join(ASSETS, 'logo_beihang.png')
NAME_IMG = os.path.join(ASSETS, 'name_beihang.png')

CN = '宋体'
HEI = '黑体'
LAT = 'Times New Roman'
KAI = '华文行楷'

PPR_ORDER = ['pStyle', 'keepNext', 'keepLines', 'pageBreakBefore', 'framePr', 'widowControl',
             'numPr', 'suppressLineNumbers', 'pBdr', 'shd', 'tabs', 'suppressAutoHyphens',
             'kinsoku', 'wordWrap', 'overflowPunct', 'topLinePunct', 'autoSpaceDE', 'autoSpaceDN',
             'bidi', 'adjustRightInd', 'snapToGrid', 'spacing', 'ind', 'contextualSpacing',
             'mirrorIndents', 'suppressOverlap', 'jc', 'textDirection', 'textAlignment',
             'textboxTightWrap', 'outlineLvl', 'divId', 'cnfStyle', 'rPr', 'sectPr', 'pPrChange']
RPR_ORDER = ['rStyle', 'rFonts', 'b', 'bCs', 'i', 'iCs', 'caps', 'smallCaps', 'strike', 'dstrike',
             'outline', 'shadow', 'emboss', 'imprint', 'noProof', 'snapToGrid', 'vanish',
             'webHidden', 'color', 'spacing', 'w', 'kern', 'position', 'sz', 'szCs', 'highlight',
             'u', 'effect', 'bdr', 'shd', 'fitText', 'vertAlign', 'rtl', 'cs', 'em', 'lang',
             'eastAsianLayout', 'specVanish', 'oMath']
SECTPR_ORDER = ['headerReference', 'footerReference', 'footnotePr', 'endnotePr', 'type', 'pgSz',
                'pgMar', 'paperSrc', 'pgBorders', 'lnNumType', 'pgNumType', 'cols', 'formProt',
                'vAlign', 'noEndnote', 'titlePg', 'textDirection', 'bidi', 'rtlGutter', 'docGrid',
                'printerSettings', 'sectPrChange']


def insert_ordered(parent, elem, order_list):
    name = elem.tag.split('}')[-1]
    idx = order_list.index(name)
    for ch in parent:
        cn = ch.tag.split('}')[-1]
        if cn in order_list and order_list.index(cn) > idx:
            ch.addprevious(elem)
            return
    parent.append(elem)


def set_rfonts(rpr, cn, latin):
    rf = rpr.find(qn('w:rFonts'))
    if rf is None:
        rf = OxmlElement('w:rFonts')
        insert_ordered(rpr, rf, RPR_ORDER)
    rf.set(qn('w:ascii'), latin)
    rf.set(qn('w:hAnsi'), latin)
    rf.set(qn('w:eastAsia'), cn)
    rf.set(qn('w:cs'), latin)


class FM:
    """把前置部分插入到 anchor（目录 sdt）之前，顺序即调用顺序。"""

    def __init__(self, doc, anchor, sect_tpl):
        self.doc = doc
        self.anchor = anchor
        self.sect_tpl = sect_tpl
        self._n = 0

    # ---------------- 基础构件 ----------------
    def _new_p(self):
        p = self.doc.add_paragraph()
        self.anchor.addprevious(p._p)
        return p

    def para(self, text='', *, size=12, cn=CN, latin=LAT, bold=None, italic=None,
             align=None, line=1.5, before=0, after=0, first_cm=None, left_cm=None,
             underline=False, first_chars=None, keep_next=None):
        p = self._new_p()
        if text:
            r = p.add_run(text)
            r.font.size = Pt(size)
            set_rfonts(r._r.get_or_add_rPr(), cn, latin)
            if bold is not None:
                r.font.bold = bold
            if italic is not None:
                r.font.italic = italic
            r.font.underline = underline
        pf = p.paragraph_format
        if align is not None:
            pf.alignment = align
        pf.line_spacing = line
        pf.space_before = Pt(before)
        pf.space_after = Pt(after)
        if first_chars:
            ppr = p._p.get_or_add_pPr()
            ind = ppr.get_or_add_ind()
            ind.set(qn('w:firstLineChars'), str(first_chars))
            ind.set(qn('w:firstLine'), str(int(size * 20 * first_chars / 100)))
        elif first_cm is not None:
            pf.first_line_indent = Cm(first_cm)
        if left_cm is not None:
            pf.left_indent = Cm(left_cm)
        if keep_next is not None:
            pf.keep_with_next = keep_next
        return p

    def blank(self, size=12, line=1.0, n=1):
        for _ in range(n):
            self.para('', size=size, line=line)

    def underline_line(self, size=14, line=1.5, indent_cm=0.0):
        """一条下划线填空行（带下划线的制表符，保证满宽且不合并）。"""
        p = self._new_p()
        p.paragraph_format.line_spacing = line
        p.paragraph_format.space_before = Pt(7)
        p.paragraph_format.space_after = Pt(7)
        p.paragraph_format.tab_stops.add_tab_stop(Cm(15.5), WD_TAB_ALIGNMENT.RIGHT)
        if indent_cm:
            p.paragraph_format.left_indent = Cm(indent_cm)
        r = p.add_run('\t')
        r.font.size = Pt(size)
        set_rfonts(r._r.get_or_add_rPr(), CN, LAT)
        r.font.underline = True
        return p

    def picture(self, path, width_cm, align=None):
        p = self._new_p()
        if align is not None:
            p.paragraph_format.alignment = align
        p.paragraph_format.space_before = Pt(0)
        p.paragraph_format.space_after = Pt(0)
        p.paragraph_format.line_spacing = 1.0
        p.add_run().add_picture(path, width=Cm(width_cm))
        return p

    def section_break(self, *, header_num=None, pg_fmt=None, pg_start=None, titlepg=False):
        p = self._new_p()
        sect = deepcopy(self.sect_tpl)
        for tag in ('w:headerReference', 'w:footerReference'):
            for e in sect.findall(qn(tag)):
                sect.remove(e)
        # pgNumType
        for e in sect.findall(qn('w:pgNumType')):
            sect.remove(e)
        if pg_fmt or pg_start is not None:
            el = OxmlElement('w:pgNumType')
            if pg_fmt:
                el.set(qn('w:fmt'), pg_fmt)
            if pg_start is not None:
                el.set(qn('w:start'), str(pg_start))
            insert_ordered(sect, el, SECTPR_ORDER)
        for e in sect.findall(qn('w:type')):
            sect.remove(e)
        el = OxmlElement('w:type'); el.set(qn('w:val'), 'nextPage')
        insert_ordered(sect, el, SECTPR_ORDER)
        if titlepg:
            insert_ordered(sect, OxmlElement('w:titlePg'), SECTPR_ORDER)
        ppr = p._p.get_or_add_pPr()
        ppr.append(sect)
        return p

    def table(self, rows, cols, widths_cm, *, borders=False):
        t = self.doc.add_table(rows=rows, cols=cols)
        self.anchor.addprevious(t._tbl)
        t.alignment = WD_TABLE_ALIGNMENT.CENTER
        t.autofit = False
        for r in t.rows:
            for i, c in enumerate(r.cells):
                c.width = Cm(widths_cm[i])
        if not borders:
            tblPr = t._tbl.tblPr
            for e in tblPr.findall(qn('w:tblBorders')):
                tblPr.remove(e)
            b = OxmlElement('w:tblBorders')
            for edge in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'):
                e = OxmlElement('w:' + edge)
                e.set(qn('w:val'), 'none'); e.set(qn('w:sz'), '0')
                e.set(qn('w:space'), '0'); e.set(qn('w:color'), 'auto')
                b.append(e)
            insert_ordered(tblPr, b, ['tblStyle', 'tblpPr', 'tblOverlap', 'bidiVisual',
                                      'tblStyleRowBandSize', 'tblStyleColBandSize', 'tblW', 'jc',
                                      'tblCellSpacing', 'tblInd', 'tblBorders', 'shd', 'tblLayout',
                                      'tblCellMar', 'tblLook'])
        return t

    def cell_para(self, cell, text, *, size=15, cn=HEI, latin=LAT, bold=None,
                  align=None, underline=False, line=1.5, bottom_border=False):
        p = cell.paragraphs[0] if not cell.paragraphs[0].runs and cell.paragraphs[0].text == '' \
            else cell.add_paragraph()
        pf = p.paragraph_format
        pf.line_spacing = line
        pf.space_before = Pt(0); pf.space_after = Pt(0)
        if align is not None:
            pf.alignment = align
        if text:
            r = p.add_run(text)
            r.font.size = Pt(size)
            set_rfonts(r._r.get_or_add_rPr(), cn, latin)
            if bold is not None:
                r.font.bold = bold
            r.font.underline = underline
        if bottom_border:
            ppr = p._p.get_or_add_pPr()
            pbdr = OxmlElement('w:pBdr')
            bot = OxmlElement('w:bottom')
            bot.set(qn('w:val'), 'single'); bot.set(qn('w:sz'), '6')
            bot.set(qn('w:space'), '1'); bot.set(qn('w:color'), 'auto')
            pbdr.append(bot)
            insert_ordered(ppr, pbdr, PPR_ORDER)
        return p


def build(fm, *, title, title_en, abstract_zh, keywords_zh, abstract_en, keywords_en,
          student='', advisor='', date='2026 年 9 月'):
    """生成整段前置部分。"""
    doc = fm.doc

    # ============================================================ 封面
    # 顶部：单位代码/学号/分类号（不使用学校校徽图标）
    fm.blank(n=1)
    right = fm.para('单位代码　　10006', size=10.5, cn=HEI,
                    align=WD_ALIGN_PARAGRAPH.RIGHT, line=1.5)
    fm.para('学　　号　　', size=10.5, cn=HEI, align=WD_ALIGN_PARAGRAPH.RIGHT, line=1.5)
    fm.para('分类号　　　TN953', size=10.5, cn=HEI, align=WD_ALIGN_PARAGRAPH.RIGHT, line=1.5)
    fm.blank(n=1)
    # 校名（书法图）
    fm.picture(NAME_IMG, 12.7, align=WD_ALIGN_PARAGRAPH.CENTER)
    fm.blank(n=2)
    fm.para('毕业设计(论文)', size=36, cn=HEI, align=WD_ALIGN_PARAGRAPH.CENTER,
            line=1.2, before=6, after=6)
    fm.blank(n=1)
    fm.para(title, size=18, cn=HEI, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5,
            before=6, after=6)
    fm.blank(n=2)
    # 信息表
    info = fm.table(4, 2, [4.0, 7.5])
    labels = ['学院名称', '专业名称', '学生姓名', '指导教师']
    vals = ['', '', student, advisor]
    for i, (lab, val) in enumerate(zip(labels, vals)):
        fm.cell_para(info.rows[i].cells[0], lab, size=15, cn=HEI,
                     align=WD_ALIGN_PARAGRAPH.RIGHT, line=1.5)
        if val:
            fm.cell_para(info.rows[i].cells[1], val, size=15, cn=HEI,
                         align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5)
        else:
            fm.cell_para(info.rows[i].cells[1], '', size=15, cn=HEI,
                         align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, bottom_border=True)
    fm.blank(n=1)
    fm.para(date, size=15, cn=HEI, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5)
    fm.section_break()          # 封面节结束

    # ============================================================ 书脊
    fm.blank(n=2)
    sp = fm.table(1, 3, [5.7, 2.4, 5.7])
    sp.rows[0].height = Cm(21.0)
    mid = sp.rows[0].cells[1]
    tcPr = mid._tc.get_or_add_tcPr()
    td = OxmlElement('w:textDirection'); td.set(qn('w:val'), 'btLr')
    insert_ordered(tcPr, td, ['cnfStyle', 'tcW', 'gridSpan', 'hMerge', 'vMerge', 'tcBorders',
                              'shd', 'noWrap', 'tcMar', 'textDirection', 'tcFitText', 'vAlign',
                              'hideMark'])
    fm.cell_para(mid, title, size=14, cn=HEI, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.0)
    fm.cell_para(mid, '　', size=14, cn=HEI, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.0)
    fm.cell_para(mid, '北京航空航天大学', size=12, cn=HEI,
                 align=WD_ALIGN_PARAGRAPH.CENTER, line=1.0)
    fm.section_break()          # 书脊节结束

    # ============================================================ 任务书
    fm.para('北京航空航天大学', size=22, cn=KAI, align=WD_ALIGN_PARAGRAPH.CENTER,
            line=1.5, after=7.8)
    fm.para('本科生毕业设计（论文）任务书', size=22, cn=CN, bold=True,
            align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5)
    fm.blank(n=1)
    items = [
        ('Ⅰ、毕业设计（论文）题目：', 3),
        ('Ⅱ、毕业设计（论文）使用的原始资料（数据）及设计技术要求：', 5),
        ('Ⅲ、毕业设计（论文）工作内容：', 6),
        ('Ⅳ、主要参考资料：', 6),
    ]
    for head, nlines in items:
        fm.para(head, size=14, cn=CN, align=WD_ALIGN_PARAGRAPH.JUSTIFY,
                line=1.5, before=15.6, after=6)
        for _ in range(nlines):
            fm.underline_line(size=14, indent_cm=0.0)
    fm.blank(n=1)
    for txt in ['　　　　学院（系）　　　　专业类　　　　班',
                '学生：　　　　　　　　　　　　　　　　　　　',
                '毕业设计（论文）时间：　　　年　　月　　日至　　　年　　月　　日',
                '答辩时间：　　　年　　月　　日　　　　　　　　成绩：',
                '指导教师：　　　　　　　　　　　　　　　　　　',
                '兼职教师或答疑教师（并指出所负责部分）：',
                '　　　　　　　　系（教研室）主任（签字）：　　　　　　　　']:
        fm.para(txt, size=14, cn=CN, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5)
    fm.para('注：任务书应该附在已完成的毕业设计（论文）的首页。', size=12, cn=CN,
            align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5, before=12)
    fm.section_break()          # 任务书节结束

    # ============================================================ 本人声明
    fm.blank(n=1)
    fm.para('本人声明', size=18, cn=CN, bold=True, align=WD_ALIGN_PARAGRAPH.CENTER,
            line=1.5, after=12)
    fm.para('我声明，本论文及其研究工作是由本人在导师指导下独立完成的，'
            '在完成论文时所利用的一切资料均已在参考文献中列出。',
            size=14, cn=CN, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5,
            first_cm=0.99)
    fm.blank(n=6)
    for txt in ['作者：' + (student or '　　　　　　'),
                '签字：',
                '时间：　　　　年　　月']:
        fm.para('\t\t' + txt, size=12, cn=CN, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.5)
    fm.section_break()          # 声明节结束

    # ============================================================ 题名页 + 中文摘要
    fm.blank(n=6)
    fm.para(title, size=15, cn=HEI, align=WD_ALIGN_PARAGRAPH.CENTER,
            line=1.5, before=15.6, after=7.8)
    fm.para('学　　生：' + (student or '　　　　　　'), size=12, cn=CN,
            align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, before=7.8)
    fm.para('指导教师：' + (advisor or '　　　　　　'), size=12, cn=CN,
            align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, before=7.8)
    fm.blank(n=2)
    fm.para('摘　　要', size=16, cn=HEI, align=WD_ALIGN_PARAGRAPH.CENTER,
            line=1.5, after=7.8)
    for para in abstract_zh:
        fm.para(para, size=12, cn=CN, align=WD_ALIGN_PARAGRAPH.JUSTIFY,
                line=1.5, first_chars=200)
    # 关键词
    kw = fm._new_p()
    kw.paragraph_format.line_spacing = 1.5
    kw.paragraph_format.space_before = Pt(12)
    r = kw.add_run('关键词：'); r.font.size = Pt(14)
    set_rfonts(r._r.get_or_add_rPr(), HEI, LAT)
    r2 = kw.add_run(keywords_zh); r2.font.size = Pt(12)
    set_rfonts(r2._r.get_or_add_rPr(), CN, LAT)
    fm.section_break(pg_fmt='upperRoman', pg_start=1)   # 摘要节结束（罗马页码由此开始）


def build_simple(fm, *, title, abstract_zh, keywords_zh):
    """仿真报告精简前置：题名 + 中文摘要 + 关键词（不含学校/论文专属页面）。"""
    doc = fm.doc
    fm.blank(n=4)
    fm.para(title, size=22, cn=HEI, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, before=6, after=18)
    fm.blank(n=2)
    fm.para('摘　　要', size=16, cn=HEI, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, after=7.8)
    for para in abstract_zh:
        fm.para(para, size=12, cn=CN, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5, first_chars=200)
    kw = fm._new_p()
    kw.paragraph_format.line_spacing = 1.5
    kw.paragraph_format.space_before = Pt(12)
    r = kw.add_run('关键词：'); r.font.size = Pt(14)
    set_rfonts(r._r.get_or_add_rPr(), HEI, LAT)
    r2 = kw.add_run(keywords_zh); r2.font.size = Pt(12)
    set_rfonts(r2._r.get_or_add_rPr(), CN, LAT)
    fm.section_break()          # 题名+摘要 节结束
