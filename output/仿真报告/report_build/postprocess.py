# -*- coding: utf-8 -*-
"""把 pandoc 生成的 docx 按《北航毕业设计（论文）格式规定》重排为仿真报告版式。"""
import json, re
from docx import Document
from docx.shared import Pt, Cm
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

SRC = 'report_build/out.docx'
DST = 'w三维成像_仿真报告_正式版.docx'
TAGS = json.load(open('report_build/tags.json', encoding='utf-8'))

CN = '宋体'          # 中文正文
HEI = '黑体'         # 标题
LAT = 'Times New Roman'
MONO = 'Courier New'
TEXT_TW = 9072       # 16 cm 版心 = 9072 twips

doc = Document(SRC)

# ---------------------------------------------------------------- 工具函数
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
TBLPR_ORDER = ['tblStyle', 'tblpPr', 'tblOverlap', 'bidiVisual', 'tblStyleRowBandSize',
               'tblStyleColBandSize', 'tblW', 'jc', 'tblCellSpacing', 'tblInd', 'tblBorders',
               'shd', 'tblLayout', 'tblCellMar', 'tblLook', 'tblCaption', 'tblDescription',
               'tblPrChange']
TRPR_ORDER = ['cnfStyle', 'divId', 'gridBefore', 'gridAfter', 'wBefore', 'wAfter', 'cantSplit',
              'trHeight', 'tblHeader', 'tblCellSpacing', 'jc', 'hidden', 'ins', 'del', 'trPrChange']
TCPR_ORDER = ['cnfStyle', 'tcW', 'gridSpan', 'hMerge', 'vMerge', 'tcBorders', 'shd', 'noWrap',
              'tcMar', 'textDirection', 'tcFitText', 'vAlign', 'hideMark', 'headers', 'cellIns',
              'cellDel', 'cellMerge', 'tcPrChange']


def insert_ordered(parent, elem, order_list):
    """按 OOXML 模式顺序把 elem 插入 parent。"""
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


def style_setup(name, cn, latin, size, bold=None, align=None, line=None,
                before=0, after=0, first_chars=None, italic=None):
    st = doc.styles[name]
    st.font.name = latin
    st.font.size = Pt(size)
    if bold is not None:
        st.font.bold = bold
    if italic is not None:
        st.font.italic = italic
    set_rfonts(st.element.get_or_add_rPr(), cn, latin)
    pf = st.paragraph_format
    pf.space_before = Pt(before)
    pf.space_after = Pt(after)
    if line is not None:
        pf.line_spacing = line
    if align is not None:
        pf.alignment = align
    if first_chars:
        ind = st.element.get_or_add_pPr().get_or_add_ind()
        ind.set(qn('w:firstLineChars'), str(first_chars))
        ind.set(qn('w:firstLine'), str(int(size * 20 * first_chars / 100)))


def set_pf(p, *, align=None, line=None, before=None, after=None,
           first_cm=None, left_cm=None, right_cm=None, hanging_cm=None,
           first_chars=None, keep_next=None):
    pf = p.paragraph_format
    if before is not None:
        pf.space_before = Pt(before)
    if after is not None:
        pf.space_after = Pt(after)
    if line is not None:
        pf.line_spacing = line
    if align is not None:
        pf.alignment = align
    if left_cm is not None:
        pf.left_indent = Cm(left_cm)
    if right_cm is not None:
        pf.right_indent = Cm(right_cm)
    if hanging_cm is not None:
        pf.first_line_indent = Cm(-hanging_cm)
    elif first_cm is not None:
        pf.first_line_indent = Cm(first_cm)
    if keep_next is not None:
        pf.keep_with_next = keep_next
    ppr_ = p._p.get_or_add_pPr()
    ind = ppr_.find(qn('w:ind'))
    if ind is not None:
        for a in ('w:leftChars', 'w:firstLineChars', 'w:hangingChars'):
            if ind.get(qn(a)) is not None:
                del ind.attrib[qn(a)]
        if first_chars is not None:
            ind.set(qn('w:firstLineChars'), str(first_chars))
        if not ind.attrib:
            ppr_.remove(ind)


def fmt_runs(p, cn, latin, size, bold=None, italic=None):
    for r in p.runs:
        set_rfonts(r._r.get_or_add_rPr(), cn, latin)
        r.font.size = Pt(size)
        if bold is not None:
            r.font.bold = bold
        if italic is not None:
            r.font.italic = italic


def strip_prefix(p, marker):
    for r in p.runs:
        if marker in r.text:
            r.text = r.text.replace(marker, '', 1)
            return True
    return False


def textw(s):
    return sum(2 if ord(c) > 0x2E80 else 1 for c in s)


# ---------------------------------------------------------------- 页面设置
sec = doc.sections[0]
sec.page_width, sec.page_height = Cm(21.0), Cm(29.7)
sec.top_margin, sec.bottom_margin = Cm(3.0), Cm(2.5)
sec.left_margin, sec.right_margin = Cm(2.5), Cm(2.5)
sec.header_distance, sec.footer_distance = Cm(1.0), Cm(1.5)

# ---------------------------------------------------------------- 样式定义
style_setup('Normal', CN, LAT, 12, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5)
style_setup('Body Text', CN, LAT, 12, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5, first_chars=200)
style_setup('First Paragraph', CN, LAT, 12, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5, first_chars=200)
style_setup('Compact', CN, LAT, 12, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5)
style_setup('Title', HEI, LAT, 22, bold=True, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, before=0, after=18)
style_setup('Heading 1', HEI, LAT, 16, bold=True, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, before=24, after=18)
style_setup('Heading 2', HEI, LAT, 12, bold=True, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.5, before=10, after=6)
style_setup('Heading 3', HEI, LAT, 12, bold=True, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.5, before=8, after=6)
style_setup('Heading 4', HEI, LAT, 12, bold=True, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.5, before=6, after=6)
style_setup('Block Text', CN, LAT, 10.5, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5, before=6, after=6)
style_setup('Source Code', CN, MONO, 9, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0)
style_setup('TOC Heading', HEI, LAT, 16, bold=True, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.5, before=0, after=12)
for name in ('Verbatim Char', 'KeywordTok', 'DataTypeTok', 'DecValTok', 'BaseNTok',
             'FloatTok', 'ConstantTok', 'CharTok', 'SpecialCharTok', 'StringTok',
             'VerbatimStringTok', 'SpecialStringTok', 'ImportTok', 'CommentTok',
             'DocumentationTok', 'AnnotationTok', 'CommentVarTok', 'OtherTok',
             'FunctionTok', 'VariableTok', 'ControlFlowTok', 'OperatorTok',
             'BuiltInTok', 'ExtensionTok', 'PreprocessorTok', 'AttributeTok',
             'RegionMarkerTok', 'InformationTok', 'WarningTok', 'AlertTok',
             'ErrorTok', 'NormalTok'):
    try:
        s = doc.styles[name]
    except KeyError:
        continue
    s.font.name = MONO
    s.font.size = Pt(9)
    set_rfonts(s.element.get_or_add_rPr(), CN, MONO)

# 代码块底纹
sc_ppr = doc.styles['Source Code'].element.get_or_add_pPr()
shd = OxmlElement('w:shd')
shd.set(qn('w:val'), 'clear'); shd.set(qn('w:color'), 'auto'); shd.set(qn('w:fill'), 'F5F5F5')
insert_ordered(sc_ppr, shd, PPR_ORDER)

# 表格样式：去掉表样式自带边框，正文用三线表（逐表设置）
tb = doc.styles['Table'].element
tb_ppr = tb.find(qn('w:pPr'))
tbl_pr = tb.find(qn('w:tblPr'))
if tbl_pr is not None:
    for b in tbl_pr.findall(qn('w:tblBorders')):
        tbl_pr.remove(b)

# ---------------------------------------------------------------- 标题/正文逐段处理
body_paras = doc.paragraphs
for p in body_paras:
    style = p.style.name
    t = p.text.strip()

    # 1) 公式段落：编号（居中公式 + 右对齐编号）
    if p._p.find(qn('m:oMathPara')) is not None:
        continue  # 单独处理

    # 2) 表题 / 图题 / 结束语
    if t.startswith('@@TABCAP@@'):
        strip_prefix(p, '@@TABCAP@@')
        fmt_runs(p, HEI, LAT, 10.5, bold=True, italic=False)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.CENTER, first_cm=0, before=6, after=3, line=1.0, keep_next=True)
        continue
    if t.startswith('@@FIGCAP@@'):
        strip_prefix(p, '@@FIGCAP@@')
        fmt_runs(p, CN, LAT, 10.5, bold=None, italic=False)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.CENTER, first_cm=0, before=3, after=9, line=1.0)
        continue
    if t.startswith('@@CENTER@@'):
        strip_prefix(p, '@@CENTER@@')
        fmt_runs(p, CN, LAT, 12, italic=False)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.CENTER, first_cm=0, before=12, after=12, line=1.0)
        continue

    # 3) 图片段落：居中
    if p._p.findall('.//' + qn('w:drawing')):
        set_pf(p, align=WD_ALIGN_PARAGRAPH.CENTER, first_cm=0, before=6, after=3, line=1.0)
        continue

    # 4) 表注
    if re.match(r'^注[：:]', t) and style in ('Body Text', 'First Paragraph'):
        fmt_runs(p, CN, LAT, 10.5)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.LEFT, first_cm=0, before=2, after=6, line=1.0)
        continue

    # 5) 参考文献条目
    if re.match(r'^\[\d+\]', t) and style in ('Body Text', 'First Paragraph'):
        set_pf(p, align=WD_ALIGN_PARAGRAPH.LEFT, left_cm=1.59, hanging_cm=0.74, line=1.5, before=0, after=0)
        continue

    # 6) 附录标题（原 ### 提升为 Heading 2）
    if style == 'Heading 2' and t.startswith('附录'):
        fmt_runs(p, HEI, LAT, 15, bold=True)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.LEFT, first_cm=0, before=16, after=8, line=1.5, keep_next=True)
        continue

# ---------------------------------------------------------------- 公式编号
math_paras = [p for p in doc.paragraphs if p._p.find(qn('m:oMathPara')) is not None]
assert len(math_paras) == len(TAGS), (len(math_paras), len(TAGS))


def mk_tab_run():
    r = OxmlElement('w:r')
    r.append(OxmlElement('w:tab'))
    return r


def mk_num_run(text):
    r = OxmlElement('w:r')
    rpr = OxmlElement('w:rPr')
    rf = OxmlElement('w:rFonts')
    rf.set(qn('w:ascii'), LAT); rf.set(qn('w:hAnsi'), LAT); rf.set(qn('w:eastAsia'), CN)
    rpr.append(rf)
    sz = OxmlElement('w:sz'); sz.set(qn('w:val'), '21'); rpr.append(sz)
    szcs = OxmlElement('w:szCs'); szcs.set(qn('w:val'), '21'); rpr.append(szcs)
    r.append(rpr)
    r.append(OxmlElement('w:tab'))
    tt = OxmlElement('w:t'); tt.text = text
    r.append(tt)
    return r


def set_math_size(omath, halfpoints=21):
    """把公式内各数学 run 的字号设为五号（10.5 pt）。"""
    for r in omath.iter(qn('m:r')):
        wrpr = r.find(qn('w:rPr'))
        if wrpr is None:
            wrpr = OxmlElement('w:rPr')
            mrpr = r.find(qn('m:rPr'))
            if mrpr is not None:
                mrpr.addnext(wrpr)
            else:
                r.insert(0, wrpr)
        sz = OxmlElement('w:sz'); sz.set(qn('w:val'), str(halfpoints)); wrpr.append(sz)
        szcs = OxmlElement('w:szCs'); szcs.set(qn('w:val'), str(halfpoints)); wrpr.append(szcs)


for p, tag in zip(math_paras, TAGS):
    omp = p._p.find(qn('m:oMathPara'))
    omath = omp.find(qn('m:oMath'))
    p._p.remove(omp)
    set_pf(p, align=WD_ALIGN_PARAGRAPH.LEFT, first_cm=0, left_cm=0, before=6, after=6, line=1.15)
    pf = p.paragraph_format
    pf.tab_stops.add_tab_stop(Cm(8.0), WD_TAB_ALIGNMENT.CENTER)
    pf.tab_stops.add_tab_stop(Cm(16.0), WD_TAB_ALIGNMENT.RIGHT)
    eq_rpr = OxmlElement('w:rPr')
    _sz = OxmlElement('w:sz'); _sz.set(qn('w:val'), '21'); eq_rpr.append(_sz)
    _szcs = OxmlElement('w:szCs'); _szcs.set(qn('w:val'), '21'); eq_rpr.append(_szcs)
    insert_ordered(p._p.get_or_add_pPr(), eq_rpr, PPR_ORDER)
    p._p.append(mk_tab_run())
    set_math_size(omath)
    p._p.append(omath)
    p._p.append(mk_num_run('（%s）' % tag))

# ---------------------------------------------------------------- 目录标题文字
sdt = doc.element.body.find(qn('w:sdt'))
if sdt is not None:
    for tnode in sdt.iter(qn('w:t')):
        if tnode.text and 'Table of Contents' in tnode.text:
            tnode.text = '目　　录'

# 补充 TOC 1 / TOC 2 样式（含点前导符右制表位）
styles_el = doc.styles.element
for sid, name, left in (('TOC1', 'toc 1', 0), ('TOC2', 'toc 2', 360)):
    st = OxmlElement('w:style')
    st.set(qn('w:type'), 'paragraph'); st.set(qn('w:styleId'), sid)
    nm = OxmlElement('w:name'); nm.set(qn('w:val'), name); st.append(nm)
    bo = OxmlElement('w:basedOn'); bo.set(qn('w:val'), 'Normal'); st.append(bo)
    ppr = OxmlElement('w:pPr')
    tabs = OxmlElement('w:tabs')
    tb = OxmlElement('w:tab'); tb.set(qn('w:val'), 'right'); tb.set(qn('w:leader'), 'dot'); tb.set(qn('w:pos'), str(TEXT_TW))
    tabs.append(tb); ppr.append(tabs)
    sp = OxmlElement('w:spacing'); sp.set(qn('w:before'), '60'); sp.set(qn('w:after'), '0'); sp.set(qn('w:line'), '360'); sp.set(qn('w:lineRule'), 'auto')
    ppr.append(sp)
    ind = OxmlElement('w:ind'); ind.set(qn('w:left'), str(left)); ppr.append(ind)
    st.append(ppr)
    styles_el.append(st)

# ---------------------------------------------------------------- 页眉 / 页码
hdr = sec.header
hdr.is_linked_to_previous = False
hp = hdr.paragraphs[0]
for r in list(hp.runs):
    r._r.getparent().remove(r._r)
set_pf(hp, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=0, after=0)
hp.paragraph_format.tab_stops.add_tab_stop(Cm(16.0), WD_TAB_ALIGNMENT.RIGHT)
r1 = hp.add_run('W 波段机载稀疏 MIMO-SAR 三维成像仿真报告')
r1.font.size = Pt(10.5); r1.font.name = LAT
set_rfonts(r1._r.get_or_add_rPr(), '黑体', LAT)
r2 = hp.add_run('\t第 ')
r2.font.size = Pt(10.5); set_rfonts(r2._r.get_or_add_rPr(), CN, LAT)
fr = OxmlElement('w:r')
rpr = OxmlElement('w:rPr'); set_rfonts(rpr, CN, LAT)
sz = OxmlElement('w:sz'); sz.set(qn('w:val'), '21'); rpr.append(sz)
fr.append(rpr)
b = OxmlElement('w:fldChar'); b.set(qn('w:fldCharType'), 'begin')
i = OxmlElement('w:instrText'); i.set(qn('xml:space'), 'preserve'); i.text = ' PAGE '
s = OxmlElement('w:fldChar'); s.set(qn('w:fldCharType'), 'separate')
tv = OxmlElement('w:t'); tv.text = '1'
e = OxmlElement('w:fldChar'); e.set(qn('w:fldCharType'), 'end')
for node in (b, i, s, tv, e):
    fr.append(node)
hp._p.append(fr)
r3 = hp.add_run(' 页')
r3.font.size = Pt(10.5); set_rfonts(r3._r.get_or_add_rPr(), CN, LAT)
# 页眉下框线
hp_ppr = hp._p.get_or_add_pPr()
pbdr = OxmlElement('w:pBdr')
bot = OxmlElement('w:bottom')
bot.set(qn('w:val'), 'single'); bot.set(qn('w:sz'), '6'); bot.set(qn('w:space'), '1'); bot.set(qn('w:color'), 'auto')
pbdr.append(bot)
insert_ordered(hp_ppr, pbdr, PPR_ORDER)

# ---------------------------------------------------------------- 表格：三线表 + 列宽 + 字号
for tbl in doc.tables:
    ncol = len(tbl.columns)
    weights = []
    for ci in range(ncol):
        mx = 4
        for row in tbl.rows:
            for para in row.cells[ci].paragraphs:
                tx = para.text.strip()
                if tx:
                    mx = max(mx, min(44, textw(tx)))
        weights.append(mx)
    total = sum(weights)
    widths = [max(680, int(round(TEXT_TW * w / total))) for w in weights]
    widths[-1] += TEXT_TW - sum(widths)

    tbl_el = tbl._tbl
    tblPr = tbl_el.tblPr
    # 三线表边框
    for bd in tblPr.findall(qn('w:tblBorders')):
        tblPr.remove(bd)
    borders = OxmlElement('w:tblBorders')
    for edge, szv, val in (('top', '12', 'single'), ('left', '0', 'none'),
                           ('bottom', '12', 'single'), ('right', '0', 'none'),
                           ('insideH', '0', 'none'), ('insideV', '0', 'none')):
        e = OxmlElement('w:' + edge)
        e.set(qn('w:val'), val); e.set(qn('w:sz'), szv); e.set(qn('w:space'), '0'); e.set(qn('w:color'), '000000')
        borders.append(e)
    insert_ordered(tblPr, borders, TBLPR_ORDER)
    # 总宽
    tblW = tblPr.find(qn('w:tblW'))
    if tblW is None:
        tblW = OxmlElement('w:tblW'); insert_ordered(tblPr, tblW, TBLPR_ORDER)
    tblW.set(qn('w:type'), 'dxa'); tblW.set(qn('w:w'), str(TEXT_TW))
    layout = tblPr.find(qn('w:tblLayout'))
    if layout is not None:
        layout.set(qn('w:type'), 'fixed')
    # 栅格
    grid = tbl_el.find(qn('w:tblGrid'))
    for gc, w in zip(grid.findall(qn('w:gridCol')), widths):
        gc.set(qn('w:w'), str(w))

    for ri, row in enumerate(tbl.rows):
        trPr = row._tr.get_or_add_trPr()
        cs = OxmlElement('w:cantSplit')
        insert_ordered(trPr, cs, TRPR_ORDER)
        for ci in range(ncol):
            cell = row.cells[ci]
            tcPr = cell._tc.get_or_add_tcPr()
            tcW = tcPr.find(qn('w:tcW'))
            if tcW is None:
                tcW = OxmlElement('w:tcW')
                insert_ordered(tcPr, tcW, TCPR_ORDER)
            tcW.set(qn('w:type'), 'dxa'); tcW.set(qn('w:w'), str(widths[ci]))
            if ri == 0:  # 表头下框线 0.75pt
                for old in tcPr.findall(qn('w:tcBorders')):
                    tcPr.remove(old)
                tcb = OxmlElement('w:tcBorders')
                bb = OxmlElement('w:bottom')
                bb.set(qn('w:val'), 'single'); bb.set(qn('w:sz'), '6'); bb.set(qn('w:space'), '0'); bb.set(qn('w:color'), '000000')
                tcb.append(bb)
                insert_ordered(tcPr, tcb, TCPR_ORDER)
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            for para in cell.paragraphs:
                fmt_runs(para, CN, LAT, 10.5)
                set_pf(para, line=1.0, before=0, after=0, first_cm=0)

# ---------------------------------------------------------------- 让 Word 打开时刷新目录域
settings = doc.settings.element
uf = OxmlElement('w:updateFields'); uf.set(qn('w:val'), 'true')
rsids = settings.find(qn('w:rsids'))
if rsids is not None:
    rsids.addprevious(uf)
else:
    settings.append(uf)

doc.save(DST)
print('saved', DST)
