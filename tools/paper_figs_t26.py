#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""论文 I（§1–§4）配图生成：时变门限曲线 A_q,max(f, T)。

上游事实源（只引用、不新开口径）：
  - docs/adr/0003-时变误差模型与参数取值.md  §2 门限闭式与两条读法
  - docs/adr/0006-理论推导深度与门限判据形式.md  §2 最坏投影敏感度 S_q^eff
  - output/论文/00_符号单位与口径.md  §0 单位与口径

闭式：A_q,max(f, T) = (λ/16) / (S_q^eff · 2π f T)
  - T = T_win = W/v_a（免补偿 / 真值门限读法）
  - T = Δt/2 = 1/(2 f_up)（补偿后残差门限读法）
前因子是 2π/λ 投到双程相位 π/8，故右端路差门限为 λ/16（ADR-0006 §6 errata）。

输出：
  - output/论文/figs/fig5_误差源三层与斜坡.png（误差源三层边界 + S_q^eff 结构）
  - output/论文/figs/fig8_门限曲线.png（门限曲线族）
"""
from __future__ import annotations

import numpy as np
import matplotlib

matplotlib.use("Agg")
import matplotlib.patches as mpatches
import matplotlib.pyplot as plt

plt.rcParams["font.sans-serif"] = ["Microsoft YaHei"]
plt.rcParams["axes.unicode_minus"] = False

# ── 项目基准参数（与 §0 一致） ─────────────────────────────────────────────
C_0 = 2.99792458e8          # 真空光速 (m/s)
F_C = 93.6e9                # 载波中心频率 (Hz)
LAMBDA_C = C_0 / F_C        # 中心波长 (m)
R_0 = 4997.0                # 目标斜距基准 (m)
V_A = 41.6667               # 平台沿航迹速度 (m/s)
DR_TH = LAMBDA_C / 16       # 破坏判据双程路差门限 λ/16 (m)

W = np.sqrt(R_0 * LAMBDA_C)  # 预求和窗长 L_e = √(Rλ) (m)
T_WIN = W / V_A              # 窗内相干时长 T_win = W / v_a (s)
S_GAM = 1.4975               # roll γ 最坏投影敏感度 S_γ^eff (m/rad)
S_Z = 2.0                    # 垂直位置 z_c 敏感度 S_z^eff (m/m)


def amp_max(freq_hz, sigma, t_coh):
    """门限幅度 A_q,max(f, T)：同量纲于 sigma 的输入量（参数单位）。"""
    return DR_TH / (sigma * 2.0 * np.pi * freq_hz * t_coh)


# ── 自检：与 ADR-0003 §3 / ADR-0006 §2 的冻结读数逐项对齐 ────────────────────
# 免补偿率门限 q̇_max = A_q,max(f, T_win)·2πf = (λ/16)/(S_q·T_win)，与 f 无关。
rate_gam = DR_TH / (S_GAM * T_WIN) * 180.0 / np.pi   # γ 免补偿率门限 (°/s)
rate_z = DR_TH / (S_Z * T_WIN) * 1000.0              # z_c 免补偿率门限 (mm/s)
assert abs(rate_gam - 0.080) < 5e-4, rate_gam        # ADR-0003 §3：0.080 °/s
assert abs(rate_z - 1.04) < 5e-3, rate_z             # ADR-0003 §3：1.04 mm/s
assert abs(W - 4.001) < 2e-3, W                      # √(Rλ) ≈ 4.00 m
assert abs(T_WIN - 0.0960) < 1e-4, T_WIN             # T_win ≈ 96.0 ms

freq = np.logspace(-2, 3, 600)                        # 运动频率轴 (Hz)

fig, (ax_g, ax_z) = plt.subplots(1, 2, figsize=(12.4, 4.6))

# ── (a) 姿态 γ：曲线族 + 运动包络 ─────────────────────────────────────────
ax_g.loglog(freq, amp_max(freq, S_GAM, T_WIN) * 180.0 / np.pi,
            color="#1F4E79", lw=2.2, label=r"$T=T_{\rm win}$（免补偿门限）")
for f_up, ls in zip([10.0, 100.0, 1000.0], [":", "--", "-."]):
    ax_g.loglog(freq, amp_max(freq, S_GAM, 0.5 / f_up) * 180.0 / np.pi,
                color="#2E75B6", lw=1.4, ls=ls,
                label=rf"$T=\Delta t/2$，$f_{{\rm up}}={f_up:.0f}$ Hz")
ax_g.plot([0.1, 1.0], [1.0, 1.0], color="#B3261E", lw=3.0,
          label="机动包络 1°（0.1–1 Hz）")
ax_g.plot([10.0, 100.0], [0.05, 0.05], color="#7A5195", lw=3.0,
          label="振动包络 0.05°（10–100 Hz）")
ax_g.set_xlabel("运动频率 $f$ / Hz")
ax_g.set_ylabel(r"门限幅度 $A_{\gamma,\max}$ / °")
ax_g.set_title("(a) 姿态 $\\gamma$：门限曲线族与运动包络")
ax_g.grid(True, which="both", ls=":", alpha=0.45)
ax_g.legend(fontsize=8.5, loc="lower left")
ax_g.text(0.97, 0.95, f"免补偿率门限 {rate_gam:.3f} °/s（$T=T_{{\\rm win}}$）",
          transform=ax_g.transAxes, ha="right", va="top", color="#1F4E79", fontsize=9)

# ── (b) 位置 z_c：曲线族 + 运动包络 ───────────────────────────────────────
ax_z.loglog(freq, amp_max(freq, S_Z, T_WIN) * 1000.0,
            color="#1F4E79", lw=2.2, label=r"$T=T_{\rm win}$（免补偿门限）")
for f_up, ls in zip([100.0, 1000.0], [":", "-."]):
    ax_z.loglog(freq, amp_max(freq, S_Z, 0.5 / f_up) * 1000.0,
                color="#2E75B6", lw=1.4, ls=ls,
                label=rf"$T=\Delta t/2$，$f_{{\rm up}}={f_up:.0f}$ Hz")
ax_z.plot([0.01, 1.0], [500.0, 500.0], color="#B3261E", lw=3.0,
          label="轨迹包络 0.5 m（0.01–1 Hz）")
ax_z.plot([10.0, 100.0], [1.0, 1.0], color="#7A5195", lw=3.0,
          label="振动包络 1 mm（10–100 Hz）")
ax_z.set_xlabel("运动频率 $f$ / Hz")
ax_z.set_ylabel(r"门限幅度 $A_{z,\max}$ / mm")
ax_z.set_title("(b) 垂直位置 $z_c$：门限曲线族与运动包络")
ax_z.grid(True, which="both", ls=":", alpha=0.45)
ax_z.legend(fontsize=8.5, loc="lower left")
ax_z.text(0.97, 0.95, f"免补偿率门限 {rate_z:.2f} mm/s（$T=T_{{\\rm win}}$）",
          transform=ax_z.transAxes, ha="right", va="top", color="#1F4E79", fontsize=9)

fig.suptitle("时变门限曲线 $A_{q,\\max}(f,T)=(\\lambda/16)/(S_q^{\\rm eff}\\cdot 2\\pi f T)$"
             "：两条读法与保守包络", fontsize=12.5)
fig.tight_layout(rect=(0, 0, 1, 0.95))
fig.savefig("output/论文/figs/fig8_门限曲线.png", dpi=160)
plt.close(fig)
print(f"W={W:.4f} m, T_win={T_WIN*1e3:.2f} ms, "
      f"rate_gam={rate_gam:.4f} °/s, rate_z={rate_z:.4f} mm/s")
print("saved output/论文/figs/fig8_门限曲线.png")

# ── 图 5：误差源三层边界（关系图）+ 一阶投影的跨航迹结构 ──────────────────
fig_lay, (ax_lay, ax_ramp) = plt.subplots(1, 2, figsize=(12.4, 4.4),
                                        gridspec_kw={"width_ratios": [1.25, 1.0]})

# (a) 三层关系图（非空间系统用关系图表达，ADR-0002）
ax_lay.set_xlim(0, 10)
ax_lay.set_ylim(0, 10)
ax_lay.axis("off")
layers = [
    (7.6, "刚体层（纳入）",
     r"$(x_c,y_c,z_c,\alpha,\gamma)$，$\beta\equiv0$", "#EAF1F8"),
    (5.4, "时序层（假设）",
     r"快照内姿态时变 $\leq 0.016\ \mathrm{mm}\ll\lambda/16$", "#F3F6F9"),
    (3.2, "阵元级层（显式排除）",
     "柔性形变 / 安装偏差 → 假定刚体 + 已标定", "#FBEDEC"),
]
for y0, title, body, color in layers:
    ax_lay.add_patch(mpatches.Rectangle((0.3, y0), 6.2, 1.55, facecolor=color,
                                   edgecolor="#1F4E79", lw=1.4))
    ax_lay.text(0.6, y0 + 1.05, title, fontsize=11, color="#1F4E79",
                va="center", fontweight="bold")
    ax_lay.text(0.6, y0 + 0.42, body, fontsize=9.2, color="#20303C", va="center")
    ax_lay.annotate("", xy=(7.6, 5.4), xytext=(6.5, y0 + 0.78),
                    arrowprops=dict(arrowstyle="->", color="#5A6673", lw=1.2))
ax_lay.add_patch(mpatches.Rectangle((7.6, 4.05), 2.1, 2.7, facecolor="#EAF1F8",
                               edgecolor="#1F4E79", lw=1.4))
ax_lay.text(8.65, 6.1, "5 参数", ha="center", fontsize=11, color="#1F4E79",
            fontweight="bold")
ax_lay.text(8.65, 5.35, r"$\Delta R_2\to\Delta\varphi$", ha="center", fontsize=10)
ax_lay.text(8.65, 4.7, r"$\leq\pi/8,\ \pi/2,\ 2\pi-3\pi$", ha="center", fontsize=9)
ax_lay.text(5, 1.6, "一条结论只引用一档（R1 / R2 / R3）", ha="center",
            fontsize=10, color="#B3261E")
ax_lay.set_title("(a) 误差源三层边界与出口", fontsize=12)

# (b) S_q^eff 的跨航迹结构：偏离阵列均值的一阶投影（同量纲：m / 单位参数）
x_v = np.linspace(0.0, S_GAM, 200)                     # VPC 相对位置示意 (m)
dev_gam = 2.0 * (x_v - S_GAM / 2.0)                    # γ 投影相对阵列均值的偏离 (m/单位)
ax_ramp.plot(x_v, dev_gam, color="#1F4E79", lw=2.4,
             label=r"$\gamma$：偏离均值的跨航迹斜坡")
ax_ramp.axhline(0.0, color="#B3261E", lw=2.4, ls="--",
                label=r"$x_c,\,y_c,\,z_c$：公共项（偏离均值 $=0$）")
ax_ramp.annotate(f"峰值 $S_\\gamma^{{\\rm eff}}=L_v={S_GAM:.4f}$ m/rad",
                 xy=(S_GAM, S_GAM), xytext=(0.03, 0.95),
                 textcoords="axes fraction", ha="left", va="top",
                 color="#1F4E79", fontsize=9.5,
                 arrowprops=dict(arrowstyle="->", color="#1F4E79", lw=1.1))
ax_ramp.text(0.03, 0.06,
             "公共项绝对投影：$S_z^{\\rm eff}=2.0$ m/m\n"
             "$S_x^{\\rm eff}=2.58\\times10^{-3}$, $S_y^{\\rm eff}=1.0\\times10^{-3}$",
             transform=ax_ramp.transAxes, fontsize=8.3, color="#B3261E",
             ha="left", va="bottom")
ax_ramp.set_xlabel(r"虚拟相位中心位置 $x_v$ / m")
ax_ramp.set_ylabel(r"偏离阵列均值的一阶投影 / (m / 单位参数)")
ax_ramp.set_title("(b) $S_q^{\\rm eff}$：$\\gamma$ 是斜坡、其余是公共项")
ax_ramp.set_ylim(-1.9, 1.9)
ax_ramp.grid(True, ls=":", alpha=0.45)
ax_ramp.legend(fontsize=9, loc="lower right")

fig_lay.suptitle("误差源边界与跨航迹斜坡：低阶窗口校正必须含跨航迹线性项", fontsize=12.5)
fig_lay.tight_layout(rect=(0, 0, 1, 0.95))
fig_lay.savefig("output/论文/figs/fig5_误差源三层与斜坡.png", dpi=160)
plt.close(fig_lay)
print("saved output/论文/figs/fig5_误差源三层与斜坡.png")
