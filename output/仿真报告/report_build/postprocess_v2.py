# -*- coding: utf-8 -*-
"""把 pandoc 生成的 out_v2.docx 按《北航毕业设计（论文）格式规定》重排。

版式要点（均取自格式规定）：
  · 页面 A4，上 3.0 / 下 2.5 / 左 2.5 / 右 2.5 cm，版心 16 cm
  · 正文 宋体+Times New Roman 小四(12pt)、两端对齐、首行缩进 2 字符、1.5 倍行距
  · 一级标题 黑体三号(16pt)加粗居中、段前 25 / 段后 25 pt、2 倍行距
  · 二级标题 黑体小四(12pt)加粗左对齐、1.5 倍行距、段前/段后 7.8 pt
  · 图题 宋体五号(10.5pt)居中置于图下；表题 黑体五号加粗居中置于表上
  · 表格三线表：顶/底 1.5 pt、表头下 0.75 pt、无竖线；表内文字五号居中
  · 公式居中、编号右对齐（X.Y）五号、1.25 倍行距、段前 7.8 pt
  · 前置部分（题名页+目录）罗马数字页码，正文阿拉伯数字从 1 起
  · 页眉 黑体 + 下框线，右侧“第 X 页”为 PAGE 域
"""
import json
import os
import re
import sys
from copy import deepcopy

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import output.仿真报告.report_build.frontmatter_v2 as frontmatter_v2

from docx import Document
from docx.shared import Pt, Cm
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT
from docx.enum.table import WD_CELL_VERTICAL_ALIGNMENT
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = os.path.join(HERE, 'out_v2.docx')
DST = os.path.join(ROOT, 'W波段机载稀疏MIMO-SAR三维成像仿真报告.docx')
TAGS = json.load(open(os.path.join(HERE, 'tags_v2.json'), encoding='utf-8'))
TITLE = 'W 波段机载稀疏 MIMO-SAR 三维成像仿真报告'

# ------------------------------------------------------------- 前置部分文字
TITLE_EN = 'W-band Airborne Sparse MIMO-SAR 3D Imaging Simulation Report'
ABSTRACT_ZH = [
    '本项目为“W 波段机载毫米波测绘雷达”，体制为下视稀疏 MIMO-SAR 三维成像。雷达所能直接测量的是回波时延与相位，'
    '而三维成像需要同时确定目标在方位向（沿航迹）x、跨航迹向（距离向）y、高度向 h 三个方向上的坐标。本仿真回答三个问题：'
    '三个方向的坐标能否由同一部雷达在同一段观测时间内的回波解算出来，且三个方向的相位符号、坐标映射与聚焦链路是否自洽；'
    '方案给出的关键参数（800 MHz 带宽、24 发 24 收、66 kHz 重频、24 时隙 TDMA、200 MS/s 去斜采样等）能否同时满足采样、'
    '时序与分辨率要求；三维成像的实测分辨率与定位精度相对任务书指标（高程向优于 1 m、方位向优于 1 m）留有多少余量。',
    '方法上，建立理想化点目标的线性调频（LFM）+ 去斜（stretch）回波模型，采用“三维分维处理、再合成”处理链：'
    '① 距离压缩（沿 1001 点拍频轴）→ ② 跨航迹压缩（沿 576 个 MIMO 虚拟通道数字波束形成）→ ③ 方位压缩'
    '（沿 769 个 SAR 快照的距离—多普勒匹配滤波）。三轴均采用 Hann 加权匹配滤波，并通过与真实 FFT 对比、'
    '与解析分辨率理论对比、与目标真值对比三类数值自检断言验证正确性。',
    '主要结果：高度向实测 -3 dB 主瓣宽度 0.2670 m（远优于 1 m），方位向 0.9500 m（优于 1 m，余量 5.0%），'
    '跨航迹向名义分辨率 5.3471 m；三维体数据在 4 个点目标处均正确聚焦，横向定位误差为 0 m、高度向 0.0283~0.0975 m；'
    '距离压缩解析式与真实 FFT 的最大相对偏差为 2.0×10⁻¹⁴；三级相干处理增益名义合计约 92.5 dB。',
    '结论：在“理想点目标 + 理想通道 + 理想运动”的假设下，本仿真证明该体制的三维分维处理链在物理与算法上自洽，'
    '三个方向的分辨率与定位精度满足任务书指标。本仿真是理想化物理模型的精确数值实现，而非实测数据级仿真。',
]
KEYWORDS_ZH = 'W 波段；稀疏 MIMO 阵列；合成孔径雷达；三维成像；去斜处理；分维处理；分辨率；仿真验证'
ABSTRACT_EN = [
    'This project concerns a W-band airborne millimeter-wave mapping radar using downward-looking sparse '
    'MIMO-SAR three-dimensional imaging. The radar directly measures echo delay and phase, whereas 3D imaging '
    'requires the simultaneous determination of target coordinates in azimuth (along-track) x, cross-track '
    '(range) y and height h. This simulation addresses three questions: whether the coordinates in the three '
    'directions can be resolved from the echoes of the same radar within one observation interval and whether '
    'the phase signs, coordinate mapping and focusing chain are self-consistent; whether the key parameters '
    '(800 MHz bandwidth, 24 Tx / 24 Rx, 66 kHz PRF, 24-slot TDMA, 200 MS/s dechirp sampling, etc.) '
    'simultaneously satisfy the sampling, timing and resolution requirements; and how much margin the measured '
    'resolution and positioning accuracy retain relative to the mission requirements (better than 1 m in '
    'height and azimuth).',
    'An idealized point-target LFM + stretch echo model is established, and a “dimension-wise processing then '
    'recombination” chain is adopted: (1) range compression along 1001 beat samples, (2) cross-track '
    'compression by digital beamforming over 576 MIMO virtual channels, and (3) azimuth compression by '
    'range-Doppler matched filtering over 769 SAR snapshots. Hann-weighted matched filtering is used in all '
    'three axes, and the correctness is verified by three classes of numerical self-check assertions: '
    'comparison with a true FFT, with analytical resolution theory, and with the target ground truth.',
    'The main results are: the measured -3 dB main-lobe width is 0.2670 m in height (far better than 1 m), '
    '0.9500 m in azimuth (better than 1 m, 5.0% margin) and a nominal cross-track resolution of 5.3471 m; '
    'the 3D volume focuses the four point targets correctly, with lateral positioning error of 0 m and height '
    'error of 0.0283-0.0975 m; the maximum relative deviation between the analytical range response and the '
    'true FFT is 2.0×10⁻¹⁴; and the nominal total coherent processing gain is about 92.5 dB.',
    'It is concluded that, under the assumptions of ideal point targets, ideal channels and ideal motion, the '
    'dimension-wise 3D processing chain is physically and algorithmically self-consistent, and the resolution '
    'and positioning accuracy in the three directions meet the mission requirements. This simulation is an '
    'exact numerical implementation of an idealized physical model rather than a measurement-grade simulation.',
]
KEYWORDS_EN = ('W-band; sparse MIMO array; synthetic aperture radar; 3D imaging; dechirp processing; '
               'dimension-wise processing; resolution; simulation verification')

CN = '宋体'          # 中文正文
HEI = '黑体'         # 标题
LAT = 'Times New Roman'
MONO = 'Courier New'
TEXT_TW = 9072       # 16 cm 版心 = 9072 twips
IMG_W = Cm(14.0)     # 单图宽 14 cm（≤ 版心 16 cm）

doc = Document(SRC)

# ---------------------------------------------------------------- 顺序表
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
SECTPR_ORDER = ['headerReference', 'footerReference', 'footnotePr', 'endnotePr', 'type', 'pgSz',
                'pgMar', 'paperSrc', 'pgBorders', 'lnNumType', 'pgNumType', 'cols', 'formProt',
                'vAlign', 'noEndnote', 'titlePg', 'textDirection', 'bidi', 'rtlGutter', 'docGrid',
                'printerSettings', 'sectPrChange']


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
    # 强制黑色，清除 pandoc 参考样式带有的蓝色主题色
    rpr = st.element.get_or_add_rPr()
    col = rpr.find(qn('w:color'))
    if col is None:
        col = OxmlElement('w:color')
        insert_ordered(rpr, col, RPR_ORDER)
    col.set(qn('w:val'), '000000')
    for a in ('w:themeColor', 'w:themeShade', 'w:themeTint'):
        if col.get(qn(a)) is not None:
            del col.attrib[qn(a)]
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
           first_chars=None, keep_next=None, page_break=None):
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
    if page_break is not None:
        pf.page_break_before = page_break
    ppr_ = p._p.get_or_add_pPr()
    ind = ppr_.find(qn('w:ind'))
    if ind is not None:
        for a in ('w:leftChars', 'w:firstLineChars', 'w:hangingChars'):
            if ind.get(qn(a)) is not None:
                del ind.attrib[qn(a)]
        if first_chars is not None:
            ind.set(qn('w:firstLineChars'), str(first_chars))
        elif first_cm is not None:
            # 显式清零，覆盖样式继承的首行缩进字符数
            ind.set(qn('w:firstLineChars'), '0')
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


def two_space_prefix(p, num_pattern):
    """把段落开头的“编号 + 空格”改为“编号 + 两个空格”（兼容编号与空格分处不同 run）。"""
    runs = p.runs
    for idx, r in enumerate(runs):
        if re.match(num_pattern + r'$', r.text):
            if idx + 1 < len(runs) and runs[idx + 1].text and runs[idx + 1].text.strip() == '':
                runs[idx + 1].text = '  '
            return
        new = re.sub(num_pattern + r'\s+', lambda m: m.group(1) + '  ', r.text, count=1)
        if new != r.text:
            r.text = new
            return


def has_numpr(p):
    ppr = p._p.find(qn('w:pPr'))
    return ppr is not None and ppr.find(qn('w:numPr')) is not None


def textw(s):
    return sum(2 if ord(c) > 0x2E80 else 1 for c in s)


# ---------------------------------------------------------------- 页面设置（第 1 节）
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
style_setup('Heading 1', HEI, LAT, 16, bold=True, align=WD_ALIGN_PARAGRAPH.CENTER, line=2.0, before=25, after=25)
style_setup('Heading 2', HEI, LAT, 12, bold=True, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.5, before=7.8, after=7.8)
style_setup('Heading 3', HEI, LAT, 12, bold=True, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.5, before=7.8, after=7.8)
style_setup('Heading 4', HEI, LAT, 12, bold=True, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.5, before=6, after=6)
style_setup('Block Text', CN, LAT, 10.5, align=WD_ALIGN_PARAGRAPH.JUSTIFY, line=1.5, before=3, after=3)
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
tbl_pr = tb.find(qn('w:tblPr'))
if tbl_pr is not None:
    for b in tbl_pr.findall(qn('w:tblBorders')):
        tbl_pr.remove(b)

# ---------------------------------------------------------------- 标题/正文逐段处理
for p in list(doc.paragraphs):
    style = p.style.name
    t = p.text.strip()

    if p._p.find(qn('m:oMathPara')) is not None:
        continue  # 公式段落单独处理

    # 表题：黑体五号加粗居中，置于表上
    if t.startswith('@@TABCAP@@'):
        strip_prefix(p, '@@TABCAP@@')
        fmt_runs(p, HEI, LAT, 10.5, bold=True, italic=False)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.CENTER, first_cm=0, before=6, after=3,
               line=1.0, keep_next=True)
        continue
    # 图题：宋体五号居中，置于图下
    if t.startswith('@@FIGCAP@@'):
        strip_prefix(p, '@@FIGCAP@@')
        two_space_prefix(p, r'(图[0-9A-Z]+\.[0-9]+)')
        fmt_runs(p, CN, LAT, 10.5, italic=False)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.CENTER, first_cm=0, before=3, after=9, line=1.0)
        continue
    # 图片段落：居中
    if p._p.findall('.//' + qn('w:drawing')):
        set_pf(p, align=WD_ALIGN_PARAGRAPH.CENTER, first_cm=0, before=6, after=3, line=1.0)
        continue
    # 注释（引用块）：五号、左缩进，无首行缩进
    if style in ('Block Text', 'Quote'):
        fmt_runs(p, CN, LAT, 10.5)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.JUSTIFY, first_cm=0, left_cm=0.74,
               before=3, after=3, line=1.5)
        continue
    # 表注
    if t.startswith('注：') or t.startswith('注:'):
        fmt_runs(p, CN, LAT, 10.5)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.LEFT, first_cm=0, before=2, after=6, line=1.0)
        continue
    # 关键词：“关键词：”黑体四号，词条宋体小四
    if t.startswith('关键词') and ('：' in t or ':' in t):
        for r in p.runs:
            if '关键词' in r.text or r.text.strip() in ('：', ':'):
                set_rfonts(r._r.get_or_add_rPr(), HEI, LAT)
                r.font.size = Pt(14)
            else:
                set_rfonts(r._r.get_or_add_rPr(), CN, LAT)
                r.font.size = Pt(12)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.JUSTIFY, first_cm=0, left_cm=0,
               before=12, after=0, line=1.5)
        continue
    # 参考文献条目
    if t[:1] == '[' and len(t) > 2 and t[1:2].isdigit():
        set_pf(p, align=WD_ALIGN_PARAGRAPH.LEFT, left_cm=1.59, hanging_cm=0.74,
               line=1.5, before=0, after=0)
        continue
    # 列表项：交由编号定义控制缩进，不设首行缩进
    if has_numpr(p):
        continue
    # 各级标题：编号与标题文字间空 2 个半角空格（附录标题单独处理）
    if style in ('Heading 1', 'Heading 2', 'Heading 3') and not t.startswith('附录'):
        two_space_prefix(p, r'([0-9]+(?:\.[0-9]+)*)')
        continue
    # 附录标题：三号黑体居中
    if style == 'Heading 2' and t.startswith('附录'):
        m = re.match(r'附录\s*([A-Za-z])\s*(.*)', t)
        new = '附录%s  %s' % (m.group(1), m.group(2)) if m else t
        for r in list(p.runs):
            r._r.getparent().remove(r._r)
        r = p.add_run(new)
        set_rfonts(r._r.get_or_add_rPr(), HEI, LAT)
        fmt_runs(p, HEI, LAT, 16, bold=True)
        set_pf(p, align=WD_ALIGN_PARAGRAPH.CENTER, first_cm=0, before=12, after=12,
               line=1.5, keep_next=True)
        continue

# ---------------------------------------------------------------- 取消正文加粗（标题与表题保留）
for p in doc.paragraphs:
    if p.style.name in ('Body Text', 'First Paragraph', 'Compact', 'Block Text') \
            and not p.text.strip().startswith('表'):
        for r in p.runs:
            r.font.bold = False
    # 列表中也可能有加粗
    for r in p.runs:
        ppr = p._p.find(qn('w:pPr'))
        if ppr is not None and ppr.find(qn('w:numPr')) is not None:
            r.font.bold = False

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


def _make_eq_table(p, omath, tag):
    """把公式放进无框 1×2 表格：左格居中放公式，右格右对齐放编号（避免宽公式把编号挤到下一行）。"""
    tbl = doc.add_table(rows=1, cols=2)
    tbl.autofit = False
    tbl_el = tbl._tbl
    tblPr = tbl_el.tblPr
    for bd in tblPr.findall(qn('w:tblBorders')):
        tblPr.remove(bd)
    borders = OxmlElement('w:tblBorders')
    for edge in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'):
        e = OxmlElement('w:' + edge)
        e.set(qn('w:val'), 'none'); e.set(qn('w:sz'), '0')
        e.set(qn('w:space'), '0'); e.set(qn('w:color'), 'auto')
        borders.append(e)
    insert_ordered(tblPr, borders, TBLPR_ORDER)
    desc = OxmlElement('w:tblDescription'); desc.set(qn('w:val'), 'eqtable')
    insert_ordered(tblPr, desc, TBLPR_ORDER)
    w1 = int(TEXT_TW * 0.895); w2 = TEXT_TW - w1
    tblW = tblPr.find(qn('w:tblW'))
    if tblW is None:
        tblW = OxmlElement('w:tblW'); insert_ordered(tblPr, tblW, TBLPR_ORDER)
    tblW.set(qn('w:type'), 'dxa'); tblW.set(qn('w:w'), str(TEXT_TW))
    layout = tblPr.find(qn('w:tblLayout'))
    if layout is not None:
        layout.set(qn('w:type'), 'fixed')
    grid = tbl_el.find(qn('w:tblGrid'))
    for gc, wv in zip(grid.findall(qn('w:gridCol')), (w1, w2)):
        gc.set(qn('w:w'), str(wv))
    trPr = tbl.rows[0]._tr.get_or_add_trPr()
    insert_ordered(trPr, OxmlElement('w:cantSplit'), TRPR_ORDER)
    for ci, cell in enumerate(tbl.rows[0].cells):
        tcPr = cell._tc.get_or_add_tcPr()
        tcW = tcPr.find(qn('w:tcW'))
        if tcW is None:
            tcW = OxmlElement('w:tcW'); insert_ordered(tcPr, tcW, TCPR_ORDER)
        tcW.set(qn('w:type'), 'dxa'); tcW.set(qn('w:w'), str((w1, w2)[ci]))
        cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
    lp = tbl.rows[0].cells[0].paragraphs[0]
    set_pf(lp, align=WD_ALIGN_PARAGRAPH.CENTER, first_cm=0, before=8, after=8, line=1.15)
    eq_rpr = OxmlElement('w:rPr')
    _sz = OxmlElement('w:sz'); _sz.set(qn('w:val'), '21'); eq_rpr.append(_sz)
    _szcs = OxmlElement('w:szCs'); _szcs.set(qn('w:val'), '21'); eq_rpr.append(_szcs)
    insert_ordered(lp._p.get_or_add_pPr(), eq_rpr, PPR_ORDER)
    lp._p.append(omath)
    rp = tbl.rows[0].cells[1].paragraphs[0]
    set_pf(rp, align=WD_ALIGN_PARAGRAPH.RIGHT, first_cm=0, before=8, after=8, line=1.15)
    nr = rp.add_run('（%s）' % tag)
    nr.font.size = Pt(10.5)
    set_rfonts(nr._r.get_or_add_rPr(), CN, LAT)
    p._p.addprevious(tbl_el)
    p._p.getparent().remove(p._p)


for p, tag in zip(math_paras, TAGS):
    omp = p._p.find(qn('m:oMathPara'))
    omath = omp.find(qn('m:oMath'))
    _make_eq_table(p, omath, tag)

# 公式字体仅由 settings.xml 的 mathPr / mathFont 控制，
# 不再向每个数学 run 写入字体与字号（否则会破坏上下标的自动缩放）。

# ---------------------------------------------------------------- 目录标题文字 + 分页
sdt = doc.element.body.find(qn('w:sdt'))
if sdt is not None:
    for tnode in sdt.iter(qn('w:t')):
        if tnode.text and 'Table of Contents' in tnode.text:
            tnode.text = '目　　录'
    for pnode in sdt.iter(qn('w:p')):
        ppr = pnode.find(qn('w:pPr'))
        if ppr is not None and ppr.find(qn('w:pStyle')) is not None \
                and ppr.find(qn('w:pStyle')).get(qn('w:val')) == 'TOCHeading':
            pass  # 目录已单独成节，无需再设 pageBreakBefore

# 补充 TOC 1 / TOC 2 样式（含点前导符右制表位）
styles_el = doc.styles.element
for sid, name, left in (('TOC1', 'toc 1', 0), ('TOC2', 'toc 2', 360)):
    st = OxmlElement('w:style')
    st.set(qn('w:type'), 'paragraph'); st.set(qn('w:styleId'), sid)
    nm = OxmlElement('w:name'); nm.set(qn('w:val'), name); st.append(nm)
    bo = OxmlElement('w:basedOn'); bo.set(qn('w:val'), 'Normal'); st.append(bo)
    ppr = OxmlElement('w:pPr')
    tabs = OxmlElement('w:tabs')
    tb = OxmlElement('w:tab')
    tb.set(qn('w:val'), 'right'); tb.set(qn('w:leader'), 'dot'); tb.set(qn('w:pos'), str(TEXT_TW))
    tabs.append(tb); ppr.append(tabs)
    sp = OxmlElement('w:spacing')
    sp.set(qn('w:before'), '60'); sp.set(qn('w:after'), '0')
    sp.set(qn('w:line'), '360'); sp.set(qn('w:lineRule'), 'auto')
    ppr.append(sp)
    ind = OxmlElement('w:ind'); ind.set(qn('w:left'), str(left)); ppr.append(ind)
    st.append(ppr)
    styles_el.append(st)

# ---------------------------------------------------------------- 表格：三线表 + 列宽 + 字号
for tbl in doc.tables:
    _desc = tbl._tbl.tblPr.find(qn('w:tblDescription'))
    if _desc is not None and _desc.get(qn('w:val')) == 'eqtable':
        continue  # 公式表已单独排版
    ncol = len(tbl.columns)
    weights = []
    for ci in range(ncol):
        mx = 4
        for row in tbl.rows:
            for para in row.cells[ci].paragraphs:
                tx = para.text.strip()
                if tx:
                    mx = max(mx, min(44, textw(tx)))
        # 基础宽度 + 内容宽度：避免短列（如“高度向”“序号”）被挤得过窄而竖排
        weights.append(10 + mx)
    total = sum(weights)
    widths = [max(1100, int(round(TEXT_TW * w / total))) for w in weights]
    widths[-1] += TEXT_TW - sum(widths)

    tbl_el = tbl._tbl
    tblPr = tbl_el.tblPr
    for bd in tblPr.findall(qn('w:tblBorders')):
        tblPr.remove(bd)
    borders = OxmlElement('w:tblBorders')
    for edge, szv, val in (('top', '12', 'single'), ('left', '0', 'none'),
                           ('bottom', '12', 'single'), ('right', '0', 'none'),
                           ('insideH', '0', 'none'), ('insideV', '0', 'none')):
        e = OxmlElement('w:' + edge)
        e.set(qn('w:val'), val); e.set(qn('w:sz'), szv)
        e.set(qn('w:space'), '0'); e.set(qn('w:color'), '000000')
        borders.append(e)
    insert_ordered(tblPr, borders, TBLPR_ORDER)
    tblW = tblPr.find(qn('w:tblW'))
    if tblW is None:
        tblW = OxmlElement('w:tblW'); insert_ordered(tblPr, tblW, TBLPR_ORDER)
    tblW.set(qn('w:type'), 'dxa'); tblW.set(qn('w:w'), str(TEXT_TW))
    layout = tblPr.find(qn('w:tblLayout'))
    if layout is not None:
        layout.set(qn('w:type'), 'fixed')
    # 紧凑单元格边距（三段表更紧凑、更像参考样式）
    for old in tblPr.findall(qn('w:tblCellMar')):
        tblPr.remove(old)
    cellmar = OxmlElement('w:tblCellMar')
    for side, wv in (('top', '28'), ('left', '85'), ('bottom', '28'), ('right', '85')):
        e = OxmlElement('w:' + side)
        e.set(qn('w:w'), wv); e.set(qn('w:type'), 'dxa')
        cellmar.append(e)
    insert_ordered(tblPr, cellmar, TBLPR_ORDER)
    grid = tbl_el.find(qn('w:tblGrid'))
    for gc, w in zip(grid.findall(qn('w:gridCol')), widths):
        gc.set(qn('w:w'), str(w))

    for ri, row in enumerate(tbl.rows):
        trPr = row._tr.get_or_add_trPr()
        insert_ordered(trPr, OxmlElement('w:cantSplit'), TRPR_ORDER)
        if ri == 0:
            insert_ordered(trPr, OxmlElement('w:tblHeader'), TRPR_ORDER)
        for ci in range(ncol):
            cell = row.cells[ci]
            tcPr = cell._tc.get_or_add_tcPr()
            tcW = tcPr.find(qn('w:tcW'))
            if tcW is None:
                tcW = OxmlElement('w:tcW'); insert_ordered(tcPr, tcW, TCPR_ORDER)
            tcW.set(qn('w:type'), 'dxa'); tcW.set(qn('w:w'), str(widths[ci]))
            if ri == 0:
                for old in tcPr.findall(qn('w:tcBorders')):
                    tcPr.remove(old)
                tcb = OxmlElement('w:tcBorders')
                bb = OxmlElement('w:bottom')
                bb.set(qn('w:val'), 'single'); bb.set(qn('w:sz'), '6')
                bb.set(qn('w:space'), '0'); bb.set(qn('w:color'), '000000')
                tcb.append(bb)
                insert_ordered(tcPr, tcb, TCPR_ORDER)
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.CENTER
            for para in cell.paragraphs:
                fmt_runs(para, CN, LAT, 10.5)
                if ri == 0:
                    for rr in para.runs:
                        rr.font.bold = True
                set_pf(para, align=WD_ALIGN_PARAGRAPH.CENTER, line=1.0, before=0, after=0, first_cm=0)
                snap = OxmlElement('w:snapToGrid'); snap.set(qn('w:val'), '0')
                insert_ordered(para._p.get_or_add_pPr(), snap, PPR_ORDER)

# ---------------------------------------------------------------- 表格与后文之间留出间距
_body = doc.element.body
for _el in list(_body):
    if _el.tag != qn('w:tbl'):
        continue
    _desc = _el.find(qn('w:tblPr')).find(qn('w:tblDescription'))
    if _desc is not None and _desc.get(qn('w:val')) == 'eqtable':
        continue  # 公式表不需要
    _nxt = _el.getnext()
    if _nxt is not None and _nxt.tag == qn('w:p'):
        _ppr = _nxt.find(qn('w:pPr'))
        if _ppr is None:
            _ppr = OxmlElement('w:pPr'); _nxt.insert(0, _ppr)
        _sp = _ppr.find(qn('w:spacing'))
        if _sp is None:
            _sp = OxmlElement('w:spacing')
            insert_ordered(_ppr, _sp, PPR_ORDER)
        try:
            _cur = int(_sp.get(qn('w:before')) or 0)
        except ValueError:
            _cur = 0
        if _cur < 160:            # 8 pt
            _sp.set(qn('w:before'), '160')
    else:
        _p = OxmlElement('w:p')
        _ppr = OxmlElement('w:pPr')
        _sp = OxmlElement('w:spacing')
        _sp.set(qn('w:before'), '0'); _sp.set(qn('w:after'), '120')
        _sp.set(qn('w:line'), '240'); _sp.set(qn('w:lineRule'), 'auto')
        _ppr.append(_sp)
        _rpr = OxmlElement('w:rPr')
        _sz = OxmlElement('w:sz'); _sz.set(qn('w:val'), '12'); _rpr.append(_sz)
        _ppr.append(_rpr)
        _p.append(_ppr)
        _el.addnext(_p)

# ---------------------------------------------------------------- 前置部分 + 分节
body = doc.element.body
final_sectPr = body.find(qn('w:sectPr'))
sdt = body.find(qn('w:sdt'))


def set_pgnum(sectPr, fmt=None, start=None):
    for e in sectPr.findall(qn('w:pgNumType')):
        sectPr.remove(e)
    el = OxmlElement('w:pgNumType')
    if fmt:
        el.set(qn('w:fmt'), fmt)
    if start is not None:
        el.set(qn('w:start'), str(start))
    insert_ordered(sectPr, el, SECTPR_ORDER)


def set_sect_type(sectPr, val='nextPage'):
    for e in sectPr.findall(qn('w:type')):
        sectPr.remove(e)
    el = OxmlElement('w:type')
    el.set(qn('w:val'), val)
    insert_ordered(sectPr, el, SECTPR_ORDER)


# 删除 pandoc 生成的 Title 段落（题名页/封面另行生成）
for p in list(doc.paragraphs):
    if p.style.name == 'Title':
        p._p.getparent().remove(p._p)
        break

# 生成前置部分（封面/书脊/任务书/声明/中文摘要/英文摘要），插到目录 sdt 之前
fm = frontmatter_v2.FM(doc, sdt, deepcopy(final_sectPr))
frontmatter_v2.build_simple(
    fm, title=TITLE, abstract_zh=ABSTRACT_ZH, keywords_zh=KEYWORDS_ZH)

# 目录 -> 正文 分节（罗马页码继续）
first_h1 = next((p for p in doc.paragraphs if p.style.name == 'Heading 1'), None)
if first_h1 is not None:
    toc_sect = deepcopy(final_sectPr)
    for tag in ('w:headerReference', 'w:footerReference'):
        for e in toc_sect.findall(qn(tag)):
            toc_sect.remove(e)
    set_sect_type(toc_sect, 'nextPage')
    el = OxmlElement('w:pgNumType')
    el.set(qn('w:fmt'), 'upperRoman'); el.set(qn('w:start'), '1')
    insert_ordered(toc_sect, el, SECTPR_ORDER)
    brk = OxmlElement('w:p')
    ppr = OxmlElement('w:pPr')
    ppr.append(toc_sect)
    brk.append(ppr)
    first_h1._p.addprevious(brk)

# 正文节：阿拉伯数字从 1 重新编号
set_pgnum(final_sectPr, 'decimal', 1)
set_sect_type(final_sectPr, 'nextPage')

# 题名页节使用与正文一致的页边距（左 2.5 / 右 2.5 cm），不再单独设置封面边距

# ---------------------------------------------------------------- 页眉 / 页码

def add_page_field(p):
    fr = OxmlElement('w:r')
    rpr = OxmlElement('w:rPr'); set_rfonts(rpr, CN, LAT)
    sz = OxmlElement('w:sz'); sz.set(qn('w:val'), '28'); rpr.append(sz)
    szcs = OxmlElement('w:szCs'); szcs.set(qn('w:val'), '28'); rpr.append(szcs)
    fr.append(rpr)
    begin = OxmlElement('w:fldChar'); begin.set(qn('w:fldCharType'), 'begin')
    instr = OxmlElement('w:instrText'); instr.set(qn('xml:space'), 'preserve')
    instr.text = ' PAGE '
    sep = OxmlElement('w:fldChar'); sep.set(qn('w:fldCharType'), 'separate')
    tv = OxmlElement('w:t'); tv.text = '1'
    end = OxmlElement('w:fldChar'); end.set(qn('w:fldCharType'), 'end')
    for node in (begin, instr, sep, tv, end):
        fr.append(node)
    p._p.append(fr)


def add_bottom_border(p):
    ppr = p._p.get_or_add_pPr()
    pbdr = OxmlElement('w:pBdr')
    bot = OxmlElement('w:bottom')
    bot.set(qn('w:val'), 'single'); bot.set(qn('w:sz'), '6')
    bot.set(qn('w:space'), '1'); bot.set(qn('w:color'), 'auto')
    pbdr.append(bot)
    insert_ordered(ppr, pbdr, PPR_ORDER)


def build_header(section, with_pagenum):
    hdr = section.header
    hdr.is_linked_to_previous = False
    hp = hdr.paragraphs[0]
    for r in list(hp.runs):
        r._r.getparent().remove(r._r)
    set_pf(hp, align=WD_ALIGN_PARAGRAPH.LEFT, line=1.0, before=0, after=0)
    hp.paragraph_format.tab_stops.add_tab_stop(Cm(16.0), WD_TAB_ALIGNMENT.RIGHT)
    # 仿真报告：不使用学校名称与校徽，页眉只放报告题目 + 页码
    r1 = hp.add_run(TITLE)
    r1.font.size = Pt(10.5)
    set_rfonts(r1._r.get_or_add_rPr(), CN, LAT)
    if with_pagenum:
        r2 = hp.add_run('\t第 ')
        r2.font.size = Pt(10.5); set_rfonts(r2._r.get_or_add_rPr(), CN, LAT)
        add_page_field(hp)
        r3 = hp.add_run(' 页')
        r3.font.size = Pt(10.5); set_rfonts(r3._r.get_or_add_rPr(), CN, LAT)
    add_bottom_border(hp)


# 节序：0 题名+摘要 | 1 目录 | 2 正文
secs = doc.sections
build_header(secs[1], with_pagenum=True)    # 目录起：报告题目 + 页码

# ---------------------------------------------------------------- 打开时刷新目录域
settings = doc.settings.element
# 公式字体：Cambria Math（mathPr 位于 rsids 之后、themeFontLang 之前）
mathPr = OxmlElement('w:mathPr')
mf = OxmlElement('w:mathFont'); mf.set(qn('w:val'), 'Cambria Math')
mathPr.append(mf)
rsids_el = settings.find(qn('w:rsids'))
if rsids_el is not None:
    rsids_el.addnext(mathPr)
else:
    settings.append(mathPr)
uf = OxmlElement('w:updateFields'); uf.set(qn('w:val'), 'true')
rsids = settings.find(qn('w:rsids'))
if rsids is not None:
    rsids.addprevious(uf)
else:
    settings.append(uf)

doc.save(DST)
print('saved', DST)
