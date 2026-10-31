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
W, H = 183 / 25.4 * 72, 456
INK, TEAL, RED = '#252A32', '#4F8370', '#B44940'
BORDER, PALE, WHITE = '#ACB5BC', '#E2EFE7', '#FFFFFF'
BLUE, BLUE_FILL, BLUE_SIDE = '#6486AB', '#DCE7F2', '#B9CEE3'
GOLD, GOLD_FILL, GOLD_SIDE = '#B38A44', '#F7CE85', '#E5B76C'
CORAL, HEADER = '#CB7D6E', '#EEF0F1'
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

    def arrow(self, x1,y1,x2,y2,color=INK,width=.8,dash=None,head=3):
        self.line(x1,y1,x2,y2,color,width,dash)
        angle=math.atan2(y2-y1,x2-x1)
        for turn in [-.45,.45]:
            self.line(x2,y2,x2-head*math.cos(angle+turn),y2-head*math.sin(angle+turn),color,width)

    def rect(self,x,y,w,h,color=BORDER,fill='none',width=.6,identity=None):
        opts={'id':identity} if identity else {}
        self.element('rect',x=x,y=y,width=w,height=h,stroke=color,fill=fill,
                     stroke_width=width,**opts)

    def circle(self,x,y,r,color=INK,fill='none',width=.5):
        self.element('circle',cx=x,cy=y,r=r,stroke=color,fill=fill,stroke_width=width)

    def polygon(self, points, color=INK, fill='none', width=.6):
        self.element('polygon', points=' '.join(f'{x:.4f},{y:.4f}' for x,y in points),
                     stroke=color, fill=fill, stroke_width=width)

    def slab(self,x,y,w,h,depth=5,color=BLUE,fill=BLUE_FILL,side=BLUE_SIDE,
             rows=0,cols=0,identity=None):
        # Oblique data planes follow the supplied PCV/RAFT visual vocabulary.
        # They encode data organization, never quantitative area or volume.
        self.polygon([(x,y),(x+depth,y-depth),(x+w+depth,y-depth),(x+w,y)],color,fill)
        self.polygon([(x+w,y),(x+w+depth,y-depth),(x+w+depth,y+h-depth),(x+w,y+h)],color,side)
        self.rect(x,y,w,h,color,fill,identity=identity)
        for j in range(1,rows): self.line(x,y+h*j/rows,x+w,y+h*j/rows,color,.35)
        for j in range(1,cols): self.line(x+w*j/cols,y,x+w*j/cols,y+h,color,.35)

    def module(self,identity,x,y,w,h,label,color=CORAL):
        self.rect(x,y,w,14,color='none',fill=HEADER,width=0)
        self.rect(x,y,w,h,color,identity='box:'+identity)
        self.text(x+3,y+3,label,6.5,w-6,'center')

    def basis(self,x,y,orders):
        for j,order in enumerate(orders):
            yy=y+j*9
            self.rect(x,yy,38,7,TEAL,PALE,width=.4)
            points=[]
            for k in range(25):
                t=-1+2*k/24
                f=0 if order==0 else t if order==1 else (3*t*t-1)/2
                points.append((x+2+34*k/24,yy+3.5-2.4*f))
            self.path(points,TEAL,.7)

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
        offset=0
        script_start=None
        last_tag=None
        if root.text:
            runs.append((root.text,7,0,offset))
            offset+=pdfmetrics.stringWidth(root.text,FONT,7)
        for child in root:
            # Adjacent sub/superscripts share their anchor (Q_K^H), while a
            # trailing base run resumes after the wider script.
            if last_tag and last_tag!=child.tag and script_start is not None:
                anchor=script_start
            else:
                anchor=offset
                script_start=anchor
            t=child.text or ''
            runs.append((t,5,2.5 if child.tag=='sub' else -2.5,anchor))
            offset=max(offset,anchor+pdfmetrics.stringWidth(t,FONT,5))
            last_tag=child.tag
            if child.tail:
                runs.append((child.tail,7,0,offset))
                offset+=pdfmetrics.stringWidth(child.tail,FONT,7)
                script_start=last_tag=None
        total=offset
        if width and total>width+.05: raise ValueError(f'Formula too wide: {s}')
        if align=='center': x+=((width or 0)-total)/2
        # For an isolated symbol with paired indices, paint scripts first.
        # Geometry is unchanged; PDF extraction then keeps the three runs
        # separate instead of enclosing the superscript in a Q/subscript box.
        paint_runs=runs
        if len(runs)==3 and [r[1] for r in runs]==[7,5,5]:
            paint_runs=sorted(runs,key=lambda run:(run[1],run[2],run[3]))
        for t,f,dy,offset in paint_runs:
            # text() accepts the top edge; keep all run baselines aligned first.
            self.text(x+offset,y+7-f+dy,t,f)

    def panel(self,letter,title,y):
        with self.group('panel-label-'+letter): self.text(14,y-1,letter,8,bold=True)
        self.text(27,y,title,7)

    def phasors(self,cx,cy,angles,color):
        self.circle(cx,cy,12,BORDER)
        for a in angles:
            self.arrow(cx,cy,cx+11*math.cos(a),cy-11*math.sin(a),color,.5,head=1.8)

    def coefficients(self,x,y,levels,color=INK):
        for j,h in enumerate(levels):
            xx=x+j*10
            self.rect(xx,y,6.5,16,color,width=.5)
            self.line(xx+2,y+13,xx+2,y+13-10*h,color,.85)
            self.line(xx+4.5,y+13,xx+4.5,y+13-6*(1-h),color,.5)


def draw():
    d=Diagram()
    d.panel('a','子孔径数据压缩与全孔径相干成像',13)

    # Overview: data planes alternate with processing modules. Only the central
    # compressor receives the coral module treatment, echoed in its expansion b.
    with d.group('n:input'):
        d.slab(19,45,39,41,8,rows=7,cols=4)
        d.text(14,97,'原始复回波',6.5,65,'center')
        d.formula(14,109,'d<sub>ℓabq</sub>',65,'center')
    with d.group('n:blocks'):
        for j in range(3):
            d.slab(100+17*j,45,11,41,5,rows=7,
                   identity='box:input-block-'+str(j))
        d.text(89,97,'子孔径数据块',6.5,76,'center')
        d.formula(89,109,'d<sub>m</sub> ∈ ℂ<sup>n</sup>',76,'center')
    with d.group('n:compress'):
        d.module('compress',184,37,108,51,'参考相位补偿与投影')
        d.rect(196,59,27,21,TEAL,PALE,identity='box:overview-phase')
        d.formula(196,66,'S<sub>m</sub>',27,'center')
        d.rect(253,59,27,21,TEAL,PALE,identity='box:overview-projection')
        d.formula(253,66,'Q<sub>K</sub><sup>H</sup>',27,'center')
        d.arrow(226,69,249,69)
        d.formula(184,99,'C<sub>m</sub> = Q<sub>K</sub><sup>H</sup>S<sub>m</sub>',108,'center')
        d.text(184,112,'模块展开见 b',5.5,108,'center')
    with d.group('n:coefficients'):
        for j in range(3):
            d.slab(316+11*j,53,6,27,4,GOLD,GOLD_FILL,GOLD_SIDE,rows=3,
                   identity='box:overview-coefficient-'+str(j))
        d.text(302,97,'低维复系数',6.5,62,'center')
        d.formula(300,109,'z<sub>m</sub> = C<sub>m</sub>d<sub>m</sub>',66,'center')
    with d.group('n:imaging'):
        d.module('imaging',378,37,60,51,'精确模板匹配',BLUE)
        # Editable vector summation sign; the full expression is kept as live text.
        d.path([(395,58),(383,58),(390,65),(383,72),(395,72)],INK,1)
        d.text(387,74,'m',5)
        d.formula(398,63,'b<sub>m</sub><sup>H</sup>(r)z<sub>m</sub>')
        d.text(372,97,'跨块相干累加',6.5,72,'center')
    with d.group('n:image-grid'):
        d.slab(466,47,28,34,9,BLUE,WHITE,BLUE_FILL,rows=4,cols=3)
        for x,y in [(473,59),(485,69),(482,54)]: d.circle(x,y,1.4,TEAL,TEAL)
        d.text(452,97,'三维复图像',6.5,54,'center')
        d.formula(452,109,'I(r)',54,'center')
    for j,(x1,x2) in enumerate([(69,94),(154,180),(296,311),(353,374),(442,461)]):
        with d.group('e:main-'+str(j)): d.arrow(x1,66,x2,66)
    d.text(71,54,'分块',5.5,21,'center')
    with d.group('n:model-template'):
        d.text(14,130,'候选点模板',6.5)
        d.formula(87,130,'a<sub>m</sub>(r)')
    with d.group('n:template-compression'):
        d.rect(184,126,108,20,CORAL)
        d.formula(184,132,'施加同一 C<sub>m</sub>',108,'center')
    with d.group('e:template-path'):
        d.arrow(118,136,180,136,BLUE,.7,True)
        d.path([(296,136),(432,136),(432,91)],BLUE,.7,True)
        d.arrow(432,96,432,90,BLUE,.7,True)
        d.formula(304,143,'b<sub>m</sub>(r) = C<sub>m</sub>a<sub>m</sub>(r)')
    d.line(14,157,28,157,INK,.7)
    d.text(32,153,'回波数据',5.5)
    d.line(91,157,105,157,BLUE,.7,True)
    d.text(109,153,'候选点模板',5.5)
    d.text(415,153,'数据形状与图像均为示意',5.5)

    d.panel('b','块内压缩：相同输入，不同的保留子空间',176)
    d.module('expanded-compressor',105,192,W-119,132,'参考相位补偿与子空间投影')
    for x in [259,385]: d.line(x,209,x,320,CORAL,.5)
    for x,w,label in [(105,154,'相位补偿'),(259,126,'子空间投影'),(385,W-399,'保留复系数')]:
        d.text(x,213,label,6.5,w,'center')
    raw=[-.2,.9,2.1,3.2,4.3,5.4]
    for name,cy,col,label in [('raw',245,INK,'未补偿预求和'),
                              ('reference',295,TEAL,'参考相位补偿压缩')]:
        with d.group('n:comparison-'+name):
            d.text(14,cy-4,label,6.5,87)
            d.phasors(123,cy,raw,INK)
            d.rect(146,cy-15,56,30,col,WHITE,identity='box:'+name+'-phase')
            d.phasors(229,cy,raw if name=='raw' else [-.15,.08,.31,.54,.77,1.0],col)
            d.arrow(137,cy,143,cy)
            d.arrow(205,cy,214,cy)
            d.arrow(244,cy,272,cy)
            d.arrow(353,cy,399,cy)
            if name=='raw':
                d.text(146,cy-10,'无参考补偿',6.5,56,'center')
                d.formula(146,cy+2,'S<sub>m</sub> = I',56,'center')
                d.basis(277,cy-3.5,[0])
                d.formula(321,cy-3,'Q<sub>1</sub><sup>H</sup>')
                d.text(271,cy+17,'归一化常数基',5.5,77,'center')
                d.slab(416,cy-11,7,22,4,GOLD,GOLD_FILL,GOLD_SIDE)
                d.text(447,cy-8,'1 个系数',6.5)
                d.text(447,cy+5,'可能相消',5.5)
            else:
                d.text(146,cy-10,'参考相位补偿',6.5,56,'center')
                d.formula(146,cy+2,'S<sub>m</sub>',56,'center')
                d.basis(277,cy-12.5,[0,1,2])
                d.formula(321,cy-3,'Q<sub>K</sub><sup>H</sup>')
                d.text(271,cy+17,'正交多项式基',5.5,77,'center')
                for j in range(3):
                    d.slab(405+11*j,cy-11,7,22,4,GOLD,GOLD_FILL,GOLD_SIDE)
                d.text(447,cy-8,'K 个系数',6.5)
                d.text(447,cy+5,'保留局部变化',5.5)
    d.text(108,331,'同一输入块',5.5)
    d.text(210,331,'相位变化示意',5.5)
    d.formula(274,329,'Q<sub>K</sub><sup>H</sup>Q<sub>K</sub> = I')
    d.text(402,331,'保留比例 K/n',5.5)

    d.panel('c','前端投影损失与后端模板失配',353)
    d.text(14,374,'前端：哪些分量被保留',6.5)
    d.text(278,374,'后端：模板是否与压缩算子一致',6.5)
    d.line(259,374,259,436,BORDER,.45)
    with d.group('n:projection-loss'):
        ox,oy=22,421
        d.line(17,oy,129,oy,BORDER,.45)
        d.arrow(ox,oy,107,394,INK,.8)
        d.arrow(ox,oy,107,oy,TEAL,1)
        d.arrow(107,oy,107,394,RED,.9)
        d.path([(102,421),(102,416),(107,416)],INK,.45)
        d.formula(64,385,'a(r)')
        d.formula(50,427,'P<sub>C</sub>a(r)')
        d.text(139,393,'保留子空间内的分量',6.5)
        d.formula(139,406,'P<sub>C</sub> = C<sup>H</sup>C')
        d.line(139,428,149,428,RED,.9)
        d.formula(152,423,'(I − P<sub>C</sub>)a(r)')
    with d.group('n:template-mismatch'):
        for j in range(3): d.slab(280+8*j,401,5,22,3,GOLD,GOLD_FILL,GOLD_SIDE)
        d.formula(279,427,'同一 z')
        d.circle(321,412,1,INK,INK)
        d.line(306,412,321,412)
        d.path([(321,412),(321,400),(337,400)])
        d.arrow(332,400,337,400)
        d.path([(321,412),(321,427),(337,427)])
        d.arrow(332,427,337,427)
        d.rect(341,388,W-355,24,BLUE,identity='box:exact-template')
        d.text(347,396,'精确压缩模板',6.5)
        d.formula(429,396,'b(r) = Ca(r)')
        d.rect(341,415,W-355,24,RED,identity='box:approx-template')
        d.text(347,423,'块中心近似',6.5)
        d.formula(429,423,'b̃(r) ≠ Ca(r)')
    d.text(14,445,'精确模板匹配可消除后端失配，但不能恢复前端丢失的分量。',6.5,W-28,'center')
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
        'row_groups': [['input-block-0', 'input-block-1', 'input-block-2'],
                       ['overview-coefficient-0', 'overview-coefficient-1', 'overview-coefficient-2'],
                       ['overview-phase', 'overview-projection']],
        'column_groups': [['raw-phase', 'reference-phase'], ['exact-template', 'approx-template']],
        'exemptions': [],
        'scope': 'Native schematic with explicit comparable groups: repeated data planes, paired operators and template alternatives. '
                 'Overview stages have different semantic roles; no shared quantitative axes. '
                 'The large compressor is an expanded module, not a comparable panel.'}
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
              'size_mm':[183,H/72*25.4],'artifacts_sha256':files,'labels':d.labels,
              'visual_references':[
                  {'title':'Parameterized Cost Volume for Stereo Matching','figures':[2,3],
                   'pdf_pages':[3,4],'role':'Primary style reference: data planes, module hierarchy and headers; original drawing.'},
                  {'title':'RAFT: Recurrent All-Pairs Field Transforms for Optical Flow','figures':[1,2],
                   'pdf_pages':[2,6],'role':'Secondary style reference: compact data flow and tensor organization; original drawing.'}]}
    base.with_suffix('.json').write_text(json.dumps(metadata,ensure_ascii=False,indent=2)+'\n')
    print('Created editable SVG, derived PDF and PNG preview:',base)


if __name__=='__main__':
    main()
