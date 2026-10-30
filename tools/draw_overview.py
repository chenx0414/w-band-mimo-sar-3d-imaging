#!/usr/bin/env python3
"""Build the editable SVG overview, export it to PDF, and render a PNG preview.

Install reportlab, svglib and pymupdf; Poppler supplies pdftoppm. The diagram explains
operators, not measured data. Use --font to select a Chinese Unicode TTF.
"""
from __future__ import annotations

import argparse
from contextlib import contextmanager
import hashlib
import json
import math
from pathlib import Path
import shutil
import subprocess
import xml.etree.ElementTree as ET

from reportlab import rl_config
from reportlab.graphics import renderPDF
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from svglib.svglib import svg2rlg
from svglib.fonts import register_font

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'output/overview'
W, H = 183 / 25.4 * 72, 434
INK, TEAL, RED = '#253442', '#187C80', '#B24E42'
BORDER, PALE, WHITE = '#AEBAC2', '#EFF7F7', '#FFFFFF'
FONT = 'Arial Unicode MS'
NS = 'http://www.w3.org/2000/svg'
ET.register_namespace('', NS)


def fmt(value):
    return f'{value:.5f}' if isinstance(value, (int, float)) else str(value)


class Diagram:
    def __init__(self):
        self.root = ET.Element(f'{{{NS}}}svg', {
            'width': '183mm', 'height': f'{H/72*25.4:.5f}mm',
            'viewBox': f'0 0 {W:.5f} {H}', 'version': '1.1',
            'font-family': FONT, 'fill': INK})
        ET.SubElement(self.root, f'{{{NS}}}title').text = '子孔径数据压缩与精确模板匹配'
        ET.SubElement(self.root, f'{{{NS}}}desc').text = (
            'a 完整处理链。b 未补偿预求和与参考相位补偿压缩。'
            'c 前端子空间投影损失与后端模板失配。所有形状是原理示意。')
        self.parent = self.root
        self.labels = []
        self.rect(0, 0, W, H, color=WHITE, fill=WHITE, width=0)

    def element(self, tag, **attrs):
        return ET.SubElement(self.parent, f'{{{NS}}}{tag}',
                             {k.replace('_','-'): fmt(v) for k,v in attrs.items()})

    @contextmanager
    def group(self, identity):
        old = self.parent
        self.parent = self.element('g', id=identity)
        yield
        self.parent = old

    def line(self, x1, y1, x2, y2, color=INK, width=.65, dash=None):
        opts = {'stroke_dasharray': '2.4 2'} if dash else {}
        self.element('line', x1=x1,y1=y1,x2=x2,y2=y2,stroke=color,
                     stroke_width=width,fill='none',**opts)

    def path(self, points, color=INK, width=.65, dash=None):
        opts = {'stroke_dasharray': '2.4 2'} if dash else {}
        self.element('polyline',points=' '.join(f'{x:.4f},{y:.4f}' for x,y in points),
                     stroke=color,stroke_width=width,fill='none',**opts)

    def arrow(self, x1,y1,x2,y2,color=INK,width=.8,dash=None):
        self.line(x1,y1,x2,y2,color,width,dash)
        angle=math.atan2(y2-y1,x2-x1)
        for turn in [-.45,.45]:
            self.line(x2,y2,x2-3*math.cos(angle+turn),y2-3*math.sin(angle+turn),color,width)

    def rect(self,x,y,w,h,color=BORDER,fill='none',width=.6,identity=None):
        opts={'id':identity} if identity else {}
        self.element('rect',x=x,y=y,width=w,height=h,stroke=color,fill=fill,
                     stroke_width=width,**opts)

    def circle(self,x,y,r,color=INK,fill='none',width=.5):
        self.element('circle',cx=x,cy=y,r=r,stroke=color,fill=fill,stroke_width=width)

    def text(self,x,y,s,size=6.5,width=None,align='left',bold=False):
        font='Arial-Bold' if bold else FONT
        tw=pdfmetrics.stringWidth(s,font,size)
        if width and tw>width+.05:
            raise ValueError(f'Label too wide ({tw:.2f}>{width}): {s}')
        if align=='center': x+=((width or 0)-tw)/2
        if x<0 or x+tw>W or y<0 or y+size>H:
            raise ValueError(f'Label outside canvas: {s}')
        el=self.element('text',x=x,y=y+size,font_size=size,
                        font_family='Arial' if bold else FONT,
                        font_weight='bold' if bold else 'normal',fill=INK)
        el.text=s
        self.labels.append({'text':s,'x':x,'y':y,'width':tw,'size_pt':size})

    def formula(self,x,y,s,width=None,align='left'):
        # Separate live text runs keep scripts >=5 pt and editable in SVG/PDF.
        root=ET.fromstring('<formula>'+s+'</formula>')
        runs=[]
        if root.text: runs.append((root.text,7,0))
        for child in root:
            runs.append((child.text or '',5,2.5 if child.tag=='sub' else -2.5))
            if child.tail: runs.append((child.tail,7,0))
        total=sum(pdfmetrics.stringWidth(t,FONT,f) for t,f,_ in runs)
        if width and total>width+.05: raise ValueError(f'Formula too wide: {s}')
        if align=='center': x+=((width or 0)-total)/2
        for t,f,dy in runs:
            # text() accepts the top edge; keep all run baselines aligned first.
            self.text(x,y+7-f+dy,t,f)
            x+=pdfmetrics.stringWidth(t,FONT,f)

    def panel(self,letter,title,y):
        with self.group('panel-label-'+letter): self.text(14,y-1,letter,8,bold=True)
        self.text(27,y,title,7)

    def phasors(self,cx,cy,angles,color):
        self.circle(cx,cy,12,BORDER)
        for a in angles:
            self.arrow(cx,cy,cx+11*math.cos(a),cy-11*math.sin(a),color,.6)

    def coefficients(self,x,y,levels,color=INK):
        for j,h in enumerate(levels):
            xx=x+j*10
            self.rect(xx,y,6.5,16,color,width=.5)
            self.line(xx+2,y+13,xx+2,y+13-10*h,color,.85)
            self.line(xx+4.5,y+13,xx+4.5,y+13-6*(1-h),color,.5)


def draw():
    d=Diagram()
    d.panel('a','完整处理链：数据与模板采用同一压缩算子',13)
    stages=[('input',14,70,'01 原始回波输入'),('blocks',96,70,'02 沿采集周期分块'),
            ('compress',178,126,'03 块内相位补偿与子空间投影'),
            ('coefficients',316,66,'04 低维复系数'),('imaging',394,W-408,'05 精确模板匹配')]
    for name,x,w,label in stages:
        with d.group('n:'+name):
            d.text(x,32,label,6.5,w,'center')
            d.rect(x,48,w,73,TEAL if name=='compress' else BORDER,
                   PALE if name=='compress' else 'none',identity='box:'+name)
    for j in range(4):
        a,b=stages[j],stages[j+1]
        with d.group(f'e:stage-{j+1}-{j+2}'):
            d.arrow(a[1]+a[2]+2,84,b[1]-2,84)
    with d.group('n:raw-echo'):
        for row in range(3):
            d.path([(23+52*j/64,62+row*11+3*math.sin(j/64*5*math.pi+row*.7)) for j in range(65)])
        d.formula(14,97,'d<sub>ℓabq</sub>',70,'center')
        d.text(14,109,'周期 × 通道 × 频率',5.5,70,'center')
    with d.group('n:partition'):
        for j in range(3):
            xx=107+16*j
            d.rect(xx,58,11,31,INK)
            for k in range(5): d.line(xx+2,63+5*k,xx+9,63+5*k,INK,.45)
        d.formula(96,97,'d<sub>m</sub> ∈ ℂ<sup>n</sup>',70,'center')
        d.text(96,109,'每块 n 个复采样',5.5,70,'center')
    with d.group('n:phase-projection'):
        for x,title,formula in [(184,'参考相位补偿','S<sub>m</sub>'),(250,'正交投影','Q<sub>K</sub><sup>H</sup>')]:
            d.rect(x,60,48,29,TEAL,WHITE)
            d.text(x,65,title,6.5,48,'center')
            d.formula(x,76,formula,48,'center')
        d.arrow(234,75,248,75,TEAL)
        d.formula(178,98,'C<sub>m</sub> = Q<sub>K</sub><sup>H</sup>S<sub>m</sub>',126,'center')
        d.text(178,110,'保留 K 个基分量，K < n',5.5,126,'center')
    with d.group('n:compressed-data'):
        d.coefficients(336,65,[.85,.48,.23])
        d.formula(316,97,'z<sub>m</sub> = C<sub>m</sub>d<sub>m</sub>',66,'center')
        d.text(316,109,'每块输出 K 个系数',5.5,66,'center')
    with d.group('n:matched-imaging'):
        d.formula(398,58,'b<sub>m</sub>(r) = C<sub>m</sub>a<sub>m</sub>(r)',W-416,'center')
        d.line(401,76,W-21,76,BORDER,.5)
        d.formula(398,83,'I(r) = ∑<sub>m</sub> b<sub>m</sub><sup>H</sup>(r) z<sub>m</sub>',W-416,'center')
        d.text(398,101,'跨块相干累加 → 三维复图像',6.5,W-416,'center')
    with d.group('n:model-template'):
        d.rect(14,136,152,24,BORDER)
        d.formula(14,143,'候选点 r 的完整模板 a<sub>m</sub>(r)',152,'center')
    with d.group('n:template-compression'):
        d.rect(178,136,126,24,TEAL)
        d.formula(178,143,'施加同一 C<sub>m</sub>',126,'center')
    with d.group('e:template-path'):
        d.arrow(168,148,176,148,INK,.6,True)
        d.path([(306,148),(449,148),(449,123)],INK,.6,True)
        d.arrow(449,129,449,123,INK,.6,True)
    d.text(14,168,'实线：回波数据    虚线：候选点模板',5.5)
    d.line(14,182,W-14,182,BORDER,.45)

    d.panel('b','两种块内处理：是否补偿参考相位，决定保留的测量方向',194)
    raw=[-.2,.9,2.1,3.2,4.3,5.4]
    for name,cy,col,label in [('raw',232,INK,'未补偿预求和'),('reference',277,TEAL,'参考相位补偿压缩')]:
        with d.group('n:comparison-'+name):
            d.text(14,cy-4,label,6.5,89)
            d.phasors(119,cy,raw,INK)
            d.rect(145,cy-17,73,34,col,PALE if name=='reference' else 'none',identity='box:'+name+'-phase')
            d.phasors(244,cy,raw if name=='raw' else [.25,.32,.39,.46,.53,.6],col)
            d.rect(270,cy-17,104,34,col,PALE if name=='reference' else 'none',identity='box:'+name+'-projection')
            for x1,x2 in [(133,143),(220,230),(258,268),(376,393)]:
                d.arrow(x1,cy,x2,cy,col,.7)
            if name=='raw':
                d.text(145,cy-11,'不作参考补偿',6.5,73,'center')
                d.formula(145,cy+2,'S<sub>m</sub> = I',73,'center')
                d.text(270,cy-11,'投影到常数方向',6.5,104,'center')
                d.formula(270,cy+2,'Q<sub>1</sub> = (1,…,1)<sup>T</sup> / √n',104,'center')
                d.coefficients(407,cy-8,[.16])
                d.text(441,cy-9,'1 个复系数',6.5)
                d.text(441,cy+3,'块和可能相消',5.5)
            else:
                d.text(145,cy-11,'去除参考点相位',6.5,73,'center')
                d.formula(145,cy+2,'S<sub>m</sub> = diag(ā<sub>0,m</sub>)',73,'center')
                d.text(270,cy-11,'投影到低阶多项式基',6.5,104,'center')
                d.formula(270,cy+2,'Q<sub>K</sub><sup>H</sup>Q<sub>K</sub> = I',104,'center')
                d.coefficients(397,cy-8,[.85,.48,.23],TEAL)
                d.text(441,cy-9,'K 个复系数',6.5)
                d.text(441,cy+3,'保留参考邻域变化',5.5)
    d.text(103,298,'同一输入块',5.5)
    d.text(229,298,'块内相位示意',5.5)
    d.line(14,315,W-14,315,BORDER,.45)

    d.panel('c','两类误差：前端子空间投影损失与后端模板失配',327)
    d.text(14,347,'前端子空间投影损失',7)
    d.text(278,347,'后端模板失配',7)
    d.line(259,347,259,414,BORDER,.45)
    with d.group('n:projection-loss'):
        ox,oy=22,398
        d.line(17,oy,129,oy,BORDER,.45)
        d.arrow(ox,oy,107,367,INK,.8)
        d.arrow(ox,oy,107,oy,TEAL,1)
        d.arrow(107,oy,107,367,RED,.9)
        d.path([(102,398),(102,393),(107,393)],INK,.45)
        d.formula(64,359,'a(r)')
        d.formula(50,403,'P<sub>C</sub>a(r)')
        d.text(139,366,'保留子空间内的分量',6.5)
        d.formula(139,379,'P<sub>C</sub> = C<sup>H</sup>C')
        d.line(139,398,149,398,RED,.9)
        d.formula(152,393,'(I − P<sub>C</sub>)a(r)')
        d.text(139,407,'残差不进入压缩系数',5.5)
    with d.group('n:template-mismatch'):
        d.rect(278,371,36,30,INK)
        d.formula(278,374,'z',36,'center')
        d.text(278,388,'同一数据',5.5,36,'center')
        d.circle(323,386,1,INK,INK)
        d.line(314,386,323,386)
        d.path([(323,386),(323,370),(337,370)])
        d.arrow(331,370,337,370)
        d.path([(323,386),(323,403),(337,403)])
        d.arrow(331,403,337,403)
        d.rect(340,358,W-354,24,TEAL)
        d.text(346,361,'精确压缩模板',6.5)
        d.formula(346,371,'b(r) = Ca(r)')
        d.rect(340,391,W-354,24,RED)
        d.text(346,394,'块中心近似匹配',6.5)
        d.formula(346,404,'b̃(r) ≠ Ca(r)')
    d.text(14,423,'精确匹配可修正后端失配，但不能恢复前端丢失的分量。',6.5,W-28,'center')
    return d


def measure_layout(svg_root, pdf_path):
    """Read the exported PDF's actual rectangles, not assumed SVG positions."""
    import pymupdf

    doc = pymupdf.open(pdf_path)
    page = doc[0]
    rects = [tuple(item[1]) for path in page.get_drawings()
             for item in path['items'] if item[0] == 're']
    panels = []
    for node in svg_root.iter(f'{{{NS}}}rect'):
        identity = node.get('id', '')
        if not identity.startswith('box:'):
            continue
        x, y, w, h = (float(node.get(key)) for key in ('x', 'y', 'width', 'height'))
        expected = (x, y, x+w, y+h)
        matches = [r for r in rects if max(abs(a-b) for a,b in zip(r, expected)) < .05]
        assert len(matches) == 1, f'Cannot identify final PDF rectangle: {identity}'
        x0, y0, x1, y1 = matches[0]
        panels.append({'id': identity[4:], 'bbox_pt': [x0, H-y1, x1, H-y0]})
    manifest = {
        'schema_version': 1, 'backend': 'native-svg / svglib PDF; rectangles measured with PyMuPDF',
        'figure': {'width_pt': page.rect.width, 'height_pt': page.rect.height},
        'panels': panels,
        'row_groups': [['input', 'blocks', 'compress', 'coefficients', 'imaging'],
                       ['raw-phase', 'raw-projection'], ['reference-phase', 'reference-projection']],
        'column_groups': [['raw-phase', 'reference-phase'], ['raw-projection', 'reference-projection']],
        'exemptions': [{'panels': ['input', 'blocks', 'compress', 'coefficients', 'imaging'],
                        'checks': ['panel-width'],
                        'reason': 'Pipeline stages have distinct roles and label lengths; their heights and 12 pt gutters must still match.'}],
        'scope': 'Schematic node alignment. No quantitative plot axes. The three unequal-height narrative bands are intentional.'}
    origins = {span['text']: span['origin'] for block in page.get_text('dict')['blocks']
               if 'lines' in block for line in block['lines'] for span in line['spans']
               if span['text'] in ('a', 'b', 'c') and abs(span['size'] - 8) < .01}
    assert set(origins) == {'a', 'b', 'c'}
    assert max(v[0] for v in origins.values()) - min(v[0] for v in origins.values()) <= 1.5
    manifest['narrative_label_origins_pdf_pt'] = origins
    doc.close()
    return manifest


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--font',type=Path,default=Path('/Library/Fonts/Arial Unicode.ttf'))
    args=parser.parse_args()
    if not args.font.is_file(): parser.error('Supply a Chinese Unicode TrueType font with --font.')
    if not shutil.which('pdftoppm'): parser.error('pdftoppm (Poppler) is required.')
    pdfmetrics.registerFont(TTFont(FONT,str(args.font)))
    bold=Path('/System/Library/Fonts/Supplemental/Arial Bold.ttf')
    pdfmetrics.registerFont(TTFont('Arial-Bold',str(bold if bold.exists() else args.font)))
    pdfmetrics.registerFontFamily('Arial',normal=FONT,bold='Arial-Bold')
    register_font(FONT, font_path=str(args.font))
    register_font('Arial', font_path=str(bold if bold.exists() else args.font), weight='bold')
    d=draw()
    available=pdfmetrics.getFont(FONT).face.charToGlyph
    missing={c for row in d.labels for c in row['text'] if not c.isspace() and ord(c) not in available}
    assert not missing, f'Font lacks glyphs: {missing}'
    OUT.mkdir(parents=True,exist_ok=True)
    base=OUT/'fig01_overview'
    ET.indent(d.root)
    ET.ElementTree(d.root).write(base.with_suffix('.svg'),encoding='utf-8',xml_declaration=True)
    drawing=svg2rlg(str(base.with_suffix('.svg')))
    assert drawing is not None
    rl_config.useA85=0  # Keep PDF streams readable by the font-size audit.
    rl_config.invariant=1
    renderPDF.drawToFile(drawing,str(base.with_suffix('.pdf')),
                         title='子孔径数据压缩与精确模板匹配',author='W-band SAR study')
    layout = measure_layout(d.root, base.with_suffix('.pdf'))
    base.with_suffix('.alignment-layout.json').write_text(json.dumps(layout,ensure_ascii=False,indent=2)+'\n')
    subprocess.run(['pdftoppm','-r','300','-singlefile','-png',str(base.with_suffix('.pdf')),str(base)],check=True)
    files={base.with_suffix(ext).name:hashlib.sha256(base.with_suffix(ext).read_bytes()).hexdigest()
           for ext in ['.pdf','.svg','.png']}
    metadata={'source':'tools/draw_overview.py','source_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              'kind':'editable vector schematic; no experimental measurements','font':FONT,
              'size_mm':[183,H/72*25.4],'artifacts_sha256':files,'labels':d.labels}
    base.with_suffix('.json').write_text(json.dumps(metadata,ensure_ascii=False,indent=2)+'\n')
    print('Created editable SVG, derived PDF and PNG preview:',base)


if __name__=='__main__':
    main()
