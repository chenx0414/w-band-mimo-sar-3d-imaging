#!/usr/bin/env python3
"""Draw the manuscript overview as vector PDF/SVG and a rendered PNG preview.

Requires ReportLab and Poppler (pdftocairo, pdftoppm). No simulation results
are generated here: the phasors, vectors and wireframe are explanatory sketches.
Run from any directory: python3 tools/draw_overview.py
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path
import shutil
import subprocess

from reportlab.lib.colors import HexColor
from reportlab.lib.styles import ParagraphStyle
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen.canvas import Canvas
from reportlab.platypus import Paragraph

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'output' / 'overview'
W, H = 1080, 956
SCALE = 0.5  # 190.5 mm wide; 16 drawing units become 8 pt in the PDF.
INK = '#233B50'
TEAL = '#167D83'
RAW = '#9C652F'
RED = '#B64E42'
GRAY = '#63717D'
LIGHT = '#CDD5DB'
WHITE = '#FFFFFF'


class Diagram:
    def __init__(self, path: Path):
        self.c = Canvas(str(path), pagesize=(W * SCALE, H * SCALE), invariant=1)
        self.c.setTitle('子孔径数据压缩与精确模板匹配：处理流程与两类误差')
        self.c.setAuthor('W-band SAR study')
        self.c.setSubject('Figure 1. Vector schematic; not a simulated response.')
        self.c.scale(SCALE, SCALE)
        self.labels = []

    def line(self, x1, y1, x2, y2, color=INK, width=1.4, dash=None):
        c = self.c
        c.setStrokeColor(HexColor(color))
        c.setLineWidth(width)
        c.setDash(dash or [])
        c.line(x1, H-y1, x2, H-y2)
        c.setDash([])

    def path(self, pts, color=INK, width=1.4, dash=None):
        for a, b in zip(pts, pts[1:]):
            self.line(*a, *b, color=color, width=width, dash=dash)

    def arrow(self, x1, y1, x2, y2, color=INK, width=1.5, dash=None, head=6):
        self.line(x1, y1, x2, y2, color, width, dash)
        angle = math.atan2(y2-y1, x2-x1)
        for delta in [-0.45, 0.45]:
            self.line(x2, y2, x2-head*math.cos(angle+delta),
                      y2-head*math.sin(angle+delta), color, width)

    def rect(self, x, y, w, h, color=LIGHT, width=1.2, dash=None, radius=0):
        c = self.c
        c.setLineWidth(width)
        c.setStrokeColor(HexColor(color))
        c.setFillColor(HexColor(WHITE))
        c.setDash(dash or [])
        if radius:
            c.roundRect(x, H-y-h, w, h, radius, fill=0, stroke=1)
        else:
            c.rect(x, H-y-h, w, h, fill=0, stroke=1)
        c.setDash([])

    def circle(self, x, y, r, color=INK, fill=False, width=1.2):
        c = self.c
        c.setStrokeColor(HexColor(color))
        c.setFillColor(HexColor(color if fill else WHITE))
        c.setLineWidth(width)
        c.circle(x, H-y, r, fill=int(fill), stroke=1)

    def text(self, x, y, text, size=17, color=INK, width=1000, align=0,
             font='CJK', leading=None):
        """Position text by its top edge; allow sub/superscripts in formulas."""
        style = ParagraphStyle('label', fontName=font, fontSize=size,
                               leading=leading or size*1.28,
                               textColor=HexColor(color), alignment=align,
                               spaceAfter=0, spaceBefore=0)
        p = Paragraph(text, style)
        _, height = p.wrap(width, 500)
        if x < 0 or x+width > W+0.01 or y < 0 or y+height > H:
            raise ValueError(f'Text outside drawing: {text}')
        p.drawOn(self.c, x, H-y-height)
        self.labels.append({'text': text, 'x': x, 'y': y, 'width': width, 'height': height})
        return height

    def formula(self, x, y, text, size=18, color=INK, width=300, align=0):
        return self.text(x, y, text, size, color, width, align, font='Math')

    def panel(self, letter, title, y):
        self.text(24, y-2, letter, 23, width=22, font='Helvetica-Bold')
        self.text(55, y, title, 20, width=990)

    def phasors(self, cx, cy, angles, color, r=27):
        self.circle(cx, cy, r, LIGHT, width=0.9)
        self.line(cx-r-4, cy, cx+r+4, cy, LIGHT, 0.8)
        self.line(cx, cy-r-4, cx, cy+r+4, LIGHT, 0.8)
        for angle in angles:
            self.arrow(cx, cy, cx+r*math.cos(angle), cy-r*math.sin(angle),
                       color=color, width=1.5, head=4)

    def wave(self, x, y, width, height, phase=0, cycles=2, color=INK):
        pts = [(x+width*j/80, y+height*math.sin(2*math.pi*cycles*j/80+phase))
               for j in range(81)]
        self.path(pts, color, 1.25)

    def coefficients(self, x, y, values, color=TEAL, cell=15, gap=7):
        for i, v in enumerate(values):
            xx = x+i*(cell+gap)
            self.rect(xx, y, cell, 37, color, width=1.2)
            self.line(xx+3, y+30, xx+3, y+30-24*v, color, 2.5)
            self.line(xx+cell-4, y+30, xx+cell-4, y+30-16*(1-v), color, 1)

    def cube(self, x, y, scale=1):
        front = [(x,y), (x+48*scale,y), (x+48*scale,y-40*scale), (x,y-40*scale)]
        back = [(a+20*scale,b-14*scale) for a,b in front]
        self.path(front+[front[0]], INK, 1.2)
        self.path(back+[back[0]], INK, 1.2)
        for a,b in zip(front,back):
            self.line(*a,*b,color=INK,width=1.2)
        for dx,dy in [(15,-17),(33,-29),(44,-12)]:
            self.circle(x+dx*scale,y+dy*scale,2.5*scale,TEAL,True)

    def finish(self):
        self.c.showPage()
        self.c.save()


def draw(path: Path):
    d = Diagram(path)
    d.panel('a', '完整处理链：压缩数据与候选点模板采用同一算子', 20)

    # Stage titles stay outside the wireframes so the reading order is immediate.
    stages = [(24,150,'原始回波输入'), (204,150,'沿采集周期分块'),
              (384,250,'块内补偿与投影'), (664,130,'低维复系数'),
              (824,232,'精确模板匹配与成像')]
    for i,(x,w,title) in enumerate(stages):
        d.text(x,64,f'{i+1:02d}  {title}',17,width=w,align=1)
        d.rect(x,95,w,162,INK if i in (0,1,4) else TEAL,width=1.3)
    for x1,x2 in [(174,204),(354,384),(634,664),(794,824)]:
        d.arrow(x1+4,172,x2-4,172)

    for row in range(3):
        d.wave(39,125+row*25,119,7,phase=row*.7,cycles=2.8)
    d.formula(31,199,'d<sub>ℓabq</sub>',20,width=135,align=1)
    d.text(29,229,'周期 × 通道 × 频率',14.5,width=140,align=1,color=GRAY)

    for col in range(3):
        xx=219+col*41
        d.rect(xx,116,32,73,TEAL if col==0 else GRAY,width=1.1)
        for row in range(6):
            d.line(xx+7,125+10*row,xx+25,125+10*row,TEAL if col==0 else GRAY,1.1)
    d.formula(211,199,'d<sub>m</sub> ∈ ℂ<super>n</super>',19,width=135,align=1)
    d.text(210,229,'每块 n 个复采样',15,width=138,align=1,color=GRAY)

    d.rect(398,121,96,67,TEAL)
    d.text(401,129,'相位补偿',16,width=90,align=1)
    d.formula(401,155,'S<sub>m</sub>',20,TEAL,width=90,align=1)
    d.arrow(499,155,519,155,TEAL)
    d.rect(524,121,96,67,TEAL)
    d.text(527,129,'子空间投影',16,width=90,align=1)
    d.formula(527,155,'Q<sub>K</sub><super>H</super>',20,TEAL,width=90,align=1)
    d.formula(394,202,'C<sub>m</sub> = Q<sub>K</sub><super>H</super>S<sub>m</sub>',19,TEAL,width=230,align=1)
    d.text(394,230,'保留 K 个基分量，K &lt; n',14.5,width=230,align=1,color=GRAY)

    d.coefficients(681,136,[.85,.48,.23])
    d.formula(668,199,'z<sub>m</sub> = C<sub>m</sub>d<sub>m</sub>',17.5,TEAL,width=122,align=1)
    d.text(668,229,'每块输出 K 个系数',14,width=122,align=1,color=GRAY)

    d.formula(833,111,'b<sub>m</sub>(r) = C<sub>m</sub>a<sub>m</sub>(r)',18,width=214,align=1)
    d.line(839,143,1041,143,LIGHT)
    d.formula(833,153,'I(r) = ∑<sub>m</sub> b<sub>m</sub><super>H</super>(r) z<sub>m</sub>',17.5,width=214,align=1)
    d.cube(856,244,.85)
    d.text(926,201,'跨块相干累加',15.5,width=122,align=1)
    d.text(926,226,'三维复图像',15.5,width=122,align=1,color=TEAL)

    # Dashes are reserved for model/template flow, never for measured data.
    d.text(24,288,'候选像点 r 与名义传播模型',16,width=259,color=GRAY)
    d.arrow(290,303,323,303,GRAY,dash=[5,4])
    d.rect(330,279,217,49,GRAY,dash=[5,4])
    d.formula(337,289,'完整模板  a<sub>m</sub>(r)',17,width=203,align=1)
    d.arrow(552,303,596,303,GRAY,dash=[5,4])
    d.rect(603,279,178,49,TEAL,dash=[5,4])
    d.text(610,290,'施加同一压缩算子 C<sub>m</sub>',15.5,width=164,align=1,color=TEAL)
    d.path([(786,303),(940,303),(940,264)],GRAY,dash=[5,4])
    d.arrow(940,274,940,259,GRAY,dash=[5,4])
    d.text(800,312,'虚线：模板计算',14.5,width=225,color=GRAY,align=1)

    d.line(24,350,1056,350,LIGHT,1)
    d.panel('b', '两种块内处理：是否先补偿参考相位，决定保留的测量方向', 368)

    # One common input block is used for both rows; these are phase sketches.
    raw_angles=[-.2,.9,2.1,3.2,4.3,5.4]
    for cy,color,label in [(449,RAW,'未补偿预求和'),(554,TEAL,'参考相位补偿压缩')]:
        d.text(24,cy-23,label,18,color,width=187)
        d.phasors(246,cy,raw_angles,GRAY)
        d.arrow(286,cy,319,cy,color)

    d.rect(327,420,135,56,RAW)
    d.text(331,426,'不作参考补偿',16,RAW,width=127,align=1)
    d.formula(331,449,'S<sub>m</sub> = I',17,RAW,width=127,align=1)
    d.arrow(469,449,501,449,RAW)
    d.phasors(540,449,raw_angles,RAW)
    d.arrow(578,449,615,449,RAW)
    d.rect(622,420,185,56,RAW)
    d.text(629,426,'投影到常数方向',16,RAW,width=171,align=1)
    d.formula(626,450,'Q<sub>1</sub> = (1,…,1)<super>T</super> / √n',14.5,RAW,width=177,align=1)
    d.arrow(814,449,850,449,RAW)
    d.coefficients(870,431,[.16],RAW)
    d.text(912,424,'1 个复系数',16,RAW,width=140)
    d.text(912,449,'相位旋转可使块和相消',14,width=140,color=GRAY)

    d.rect(327,523,135,61,TEAL)
    d.text(331,529,'去除参考点相位',16,TEAL,width=127,align=1)
    d.formula(331,554,'S<sub>m</sub> = diag(ā<sub>0,m</sub>)',15,TEAL,width=127,align=1)
    d.arrow(469,554,501,554,TEAL)
    d.phasors(540,554,[.35,.40,.46,.52,.58,.65],TEAL)
    d.arrow(578,554,615,554,TEAL)
    d.rect(622,523,185,61,TEAL)
    d.text(629,529,'投影到低阶多项式基',16,TEAL,width=171,align=1)
    d.formula(629,554,'Q<sub>K</sub><super>H</super>Q<sub>K</sub> = I',17,TEAL,width=171,align=1)
    d.arrow(814,554,850,554,TEAL)
    d.coefficients(860,536,[.85,.48,.23],TEAL)
    d.text(938,529,'K 个复系数',16,TEAL,width=118)
    d.text(938,554,'参考邻域残余相位较缓',14,width=118,color=GRAY)
    d.text(217,591,'同一输入块',14,width=100,align=1,color=GRAY)
    d.text(494,591,'块内相位示意',14,width=100,align=1,color=GRAY)

    d.line(24,626,1056,626,LIGHT,1)
    d.panel('c', '两类误差：前端投影损失与后端模板失配', 644)
    d.line(540,690,540,909,LIGHT,1)
    d.text(24,689,'前端子空间投影损失',19,RED,width=490)
    d.text(567,689,'后端模板失配',19,RED,width=489)

    # Orthogonal decomposition in measurement space, shown in two dimensions.
    ox,oy=57,842
    d.line(35,oy,260,oy,LIGHT,1.1)
    d.arrow(ox,oy,215,748,INK,1.8)
    d.arrow(ox,oy,215,oy,TEAL,2)
    d.arrow(215,oy,215,748,RED,1.8,dash=[4,3])
    d.line(205,oy,205,oy-10,GRAY,.9)
    d.line(205,oy-10,215,oy-10,GRAY,.9)
    d.formula(124,734,'a(r)',18,width=100)
    d.formula(101,852,'P<sub>C</sub>a(r)',18,TEAL,width=145)
    d.text(280,747,'仅保留子空间内分量',17,TEAL,width=236)
    d.formula(280,777,'P<sub>C</sub> = C<super>H</super>C',18,TEAL,width=236)
    d.formula(280,811,'(I − P<sub>C</sub>)a(r)',18,RED,width=236)
    d.text(280,839,'此分量不进入压缩系数',16,RED,width=236)
    d.text(24,886,'参考相位补偿改变子空间；增加 K 可保留更多方向。',15.5,width=492,color=GRAY)

    # The two backend branches share exactly the same measured coefficients.
    d.rect(567,760,69,79,INK)
    d.formula(573,773,'z',21,width=57,align=1)
    d.text(571,807,'同一数据',14,width=61,align=1)
    d.path([(641,799),(660,799),(660,750)],INK)
    d.arrow(660,750,686,750,TEAL)
    d.path([(660,799),(660,842)],INK)
    d.arrow(660,842,686,842,RED)
    d.rect(693,723,355,59,TEAL)
    d.text(705,729,'精确压缩模板',16.5,TEAL,width=331)
    d.formula(705,753,'b(r) = Ca(r)',18,TEAL,width=331)
    d.rect(693,813,355,59,RED,dash=[5,3])
    d.text(705,819,'将块和当作块中心观测',16.5,RED,width=331)
    d.formula(705,843,'b̃(r) ≠ Ca(r)',18,RED,width=331)
    d.text(567,886,'修正模板可消除这类失配，但不能恢复前端丢失的分量。',15.5,width=489,color=GRAY)

    d.text(24,926,'示意约定：C 的行向量标准正交；相干成像式省略窗权与统一尺度；相位箭头和三维线框均非仿真结果。',14,width=1032,color=GRAY)
    d.finish()
    return d.labels


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--font', type=Path, default=Path('/Library/Fonts/Arial Unicode.ttf'),
                        help='Unicode TrueType font with Chinese and math glyphs')
    args = parser.parse_args()
    if not args.font.is_file():
        parser.error('Provide a Chinese Unicode TrueType font with --font.')
    for program in ['pdftocairo','pdftoppm']:
        if not shutil.which(program):
            parser.error(f'{program} is required (Poppler).')
    pdfmetrics.registerFont(TTFont('CJK', str(args.font)))
    pdfmetrics.registerFont(TTFont('Math', str(args.font)))
    OUT.mkdir(parents=True, exist_ok=True)
    base = OUT / 'fig01_overview'
    labels = draw(base.with_suffix('.pdf'))
    subprocess.run(['pdftocairo','-svg',str(base.with_suffix('.pdf')),str(base.with_suffix('.svg'))],check=True)
    subprocess.run(['pdftoppm','-r','220','-singlefile','-png',str(base.with_suffix('.pdf')),str(base)],check=True)
    files = {base.with_suffix(ext).name: hashlib.sha256(base.with_suffix(ext).read_bytes()).hexdigest()
             for ext in ['.pdf','.svg','.png']}
    metadata = {'source': str(Path(__file__).relative_to(ROOT)),
                'source_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
                'kind': 'explanatory vector schematic; no experimental measurements',
                'font': str(args.font), 'size_mm': [190.5,H*SCALE/72*25.4],
                'artifacts_sha256': files, 'labels': labels}
    base.with_suffix('.json').write_text(json.dumps(metadata,ensure_ascii=False,indent=2)+'\n')
    print(f'Created vector PDF/SVG and rendered PNG: {base}')


if __name__ == '__main__':
    main()
