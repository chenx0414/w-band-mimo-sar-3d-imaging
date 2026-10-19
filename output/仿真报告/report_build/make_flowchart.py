# -*- coding: utf-8 -*-
"""生成《W 波段机载稀疏 MIMO-SAR 三维成像仿真报告》的三维分维处理仿真流程图。"""
import os
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch

plt.rcParams['font.sans-serif'] = ['Heiti TC', 'Arial Unicode MS', 'Hiragino Sans GB', 'Songti SC',
                                   'Microsoft YaHei', 'SimHei', 'SimSun']
plt.rcParams['axes.unicode_minus'] = False

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, 'simulation_report', 'figs', '00_仿真流程图.png')

fig, ax = plt.subplots(figsize=(11.6, 12.6))
ax.set_xlim(0, 18)
ax.set_ylim(5.9, 19.6)
ax.axis('off')

MAIN_X0, MAIN_X1 = 0.8, 9.0
CX = (MAIN_X0 + MAIN_X1) / 2


def box(y, text, x0, x1, fc='#EAF1FB', ec='#1F4E79', fs=12.5, h=1.15):
    b = FancyBboxPatch((x0, y - h / 2), x1 - x0, h,
                       boxstyle='round,pad=0.03,rounding_size=0.12',
                       linewidth=1.2, edgecolor=ec, facecolor=fc, zorder=2)
    ax.add_patch(b)
    ax.text((x0 + x1) / 2, y, text, ha='center', va='center',
            fontsize=fs, color='#111111', zorder=3, linespacing=1.5)


def arrow(x0, y0, x1, y1, style='-|>', lw=1.3, color='#1F4E79', ls='-', rad=0.0):
    a = FancyArrowPatch((x0, y0), (x1, y1), arrowstyle=style, mutation_scale=14,
                        linewidth=lw, color=color, linestyle=ls, zorder=1,
                        connectionstyle='arc3,rad=%.2f' % rad)
    ax.add_patch(a)


ys = [18.6, 16.8, 14.8, 12.8, 10.8, 8.8, 6.8]
texts = [
    '参数装配与自检断言',
    '三维观测几何 / MIMO 阵列布阵 / TDMA 时序',
    '① 距离压缩：沿 1001 点拍频轴加窗匹配滤波 Ψ(δ)\n（含解析式 vs FFT 等价性断言）',
    '② 跨航迹压缩：沿 576 虚拟通道 DBF\n（Hann 窗按阵元空间位置加权）',
    '③ 方位压缩：沿 769 快照 RD 匹配滤波',
    '三维点云（−10 dB 阈值）+ 三视图 + 分维剖面 + PSF',
    '定位误差核对 / 指标符合性 / 结果保存',
]
for y, t in zip(ys, texts):
    box(y, t, MAIN_X0, MAIN_X1)

for i in range(len(ys) - 1):
    arrow(CX, ys[i] - 0.58, CX, ys[i + 1] + 0.58)

# 右侧注释
for idx, label in [(2, '图3.2、图3.3'), (3, 'R_cube: 576×769×48'),
                   (4, 'I_y: 133×769×48'), (5, 'cube: 121×133×48'),
                   (6, '图4.1~图4.4')]:
    y = ys[idx - 1]
    arrow(MAIN_X1, y, MAIN_X1 + 0.45, y, style='-|>', lw=1.0, color='#808080')
    ax.text(MAIN_X1 + 0.58, y, label, ha='left', va='center',
            fontsize=11.5, color='#333333')

# 独立支路
by = ys[5]
BX0, BX1 = 10.6, 15.0
box(by, '阵列方向图校验（独立支路，§4.6）', BX0, BX1,
    fc='#FDF2E3', ec='#B26B00', fs=11.5, h=1.25)
arrow(MAIN_X1 + 0.15, by, BX0, by, style='-|>', lw=1.1, color='#B26B00', ls='--')
arrow(BX1, by, BX1 + 0.45, by, style='-|>', lw=1.0, color='#808080')
ax.text(BX1 + 0.58, by, '图4.5~图4.9', ha='left', va='center',
        fontsize=11.5, color='#333333')

plt.tight_layout()
os.makedirs(os.path.dirname(OUT), exist_ok=True)
fig.savefig(OUT, dpi=200, bbox_inches='tight', facecolor='white')
print('saved', OUT)
