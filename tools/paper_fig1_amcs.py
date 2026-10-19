#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""论文图 1：AMCS 三维观测几何示意（#28 通稿重绘）。

报告 v1 的图 1 使用旧字母（x 方位向、y 距离向、h 高度）；论文按 GLOSSARY 的
AMCS 约定（x 跨航迹、y 方位、z 距离/斜距，h=H_p−z）重绘同一几何。
几何与参数仍取报告 §3 / README：H_p=5000 m、R≈4993 m、目标高度 0–8 m。
输出：output/论文/figs/fig1_三维观测几何.png
"""
from __future__ import annotations

import os

import matplotlib

matplotlib.use('Agg')
import matplotlib.pyplot as plt
import numpy as np
from matplotlib.patches import FancyArrowPatch

plt.rcParams['font.sans-serif'] = ['Microsoft YaHei']
plt.rcParams['axes.unicode_minus'] = False

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, 'output', '论文', 'figs', 'fig1_三维观测几何.png')

H_P = 5000.0          # 平台高度 (m)
R_0 = 4993.0          # 斜距 (m)，报告 v1 读数
H_DRAW = 1200.0       # 纵向放大后的绘图高度 (m)

fig = plt.figure(figsize=(7.2, 5.2))
ax = fig.add_subplot(111, projection='3d')

# 地面与航迹（几何示意，纵向放大）
gx, gy = np.meshgrid(np.linspace(-300, 300, 2), np.linspace(-200, 200, 2))
ax.plot_surface(gx, gy, np.zeros_like(gx), color='#E8F3E8', alpha=0.55, linewidth=0)

y_path = np.linspace(-180, 180, 50)
ax.plot(np.zeros_like(y_path), y_path, np.full_like(y_path, H_DRAW),
        color='#1F4E79', lw=3, label='航迹（沿 y）')

# 平台与目标
ax.scatter([0], [0], [H_DRAW], marker='^', s=90, color='#1F4E79', label='平台')
ax.scatter([80], [60], [0], marker='*', s=180, color='#B3261E', label='目标')

# 斜距线与高度线
ax.plot([0, 80], [0, 60], [H_DRAW, 0], color='#B3261E', lw=2.2, label='斜距 $z$')
ax.plot([80, 80], [60, 60], [0, H_DRAW], color='#666666', ls='--', lw=1.4)
ax.plot([0, 80], [0, 60], [0, 0], color='#666666', ls=':', lw=1.2)

# 标注
ax.text(-40, -150, H_DRAW * 0.55, f'$H_p$ = {H_P/1000:.1f} km', color='#333333')
ax.text(40, 70, H_DRAW * 0.52, f'$R$ ≈ {R_0:.0f} m', color='#B3261E')
ax.text(90, 65, 40, '目标高度 0–8 m', color='#B3261E', fontsize=8)
ax.text(0, 0, H_DRAW + 80, '平台（纵向放大）', color='#1F4E79', fontsize=8, ha='center')

ax.set_xlabel('$x$ 跨航迹 / m')
ax.set_ylabel('$y$ 方位 / m')
ax.set_zlabel('$h$ 高度 / m（放大）')
ax.set_xlim(-300, 300)
ax.set_ylim(-200, 200)
ax.set_zlim(0, H_DRAW)
ax.set_xticks([-200, 0, 200])
ax.set_yticks([-100, 0, 100])
ax.set_zticks([0, 400, 800, 1200])
ax.view_init(elev=22, azim=-58)
ax.set_title('下视线阵 SAR 三维观测几何\n（AMCS：$x$ 跨航迹、$y$ 方位、$z$ 斜距；$h=H_p-z$）', fontsize=11)
ax.legend(loc='upper right', fontsize=8, framealpha=0.9)
ax.text2D(0.02, 0.02, '纵向为示意放大；$z$ 为斜距，$h=H_p-z$ 为高度',
          transform=ax.transAxes, fontsize=8, color='#555555')

fig.tight_layout()
os.makedirs(os.path.dirname(OUT), exist_ok=True)
fig.savefig(OUT, dpi=200)
print('saved', OUT)
