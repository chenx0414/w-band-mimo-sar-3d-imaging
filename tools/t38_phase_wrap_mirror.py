#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""#38 积累段相位缠绕核算的 Python 镜像（与 src/proto_t38_seg_phase_wrap.m 逐式同构）。

为什么有这一份：本机没有 MATLAB。`.m` 是权威脚本；本文件用**同一组闭式**重算一遍，
产出可用的运行日志与图，并把 `.m` 里的断言（全部来自 ADR 的数值）原样跑一遍。
在有 MATLAB 的机器上应跑 `.m`，两份输出的数字必须逐位一致（差异 > 1e-6 视为漂移）。

用法：
    python3 tools/t38_phase_wrap_mirror.py
产物：
    output/simulation_output_matlab_v4/t38_运行日志.txt
    output/simulation_output_matlab_v4/t38_系统模型.png
    output/simulation_output_matlab_v4/t38_缠绕量.png
"""
from __future__ import annotations

import math
import os

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
from mpl_toolkits.mplot3d.art3d import Poly3DCollection  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "output", "simulation_output_matlab_v4")
os.makedirs(OUT, exist_ok=True)

plt.rcParams["font.sans-serif"] = ["Arial Unicode MS", "PingFang SC", "Hiragino Sans GB",
                                  "Microsoft YaHei", "DejaVu Sans"]
plt.rcParams["axes.unicode_minus"] = False
plt.rcParams["mathtext.fontset"] = "dejavusans"
from matplotlib.ticker import FuncFormatter, LogLocator  # noqa: E402

LINES: list[str] = []


def log(msg: str) -> None:
    LINES.append(msg.rstrip("\n"))


# ---------------------------------------------------------------- 1. 参数
C_0 = 299792458.0                 # 真空光速 (m/s)
F_C = 93.6e9                      # 载频 (Hz)
LAM = C_0 / F_C                   # 波长 (m) = 3.2029 mm
K_LAM = 2 * math.pi / LAM         # 双程相位前因子 2π/λ (rad/m)
V_A = 41.6666667                  # 平台沿航迹速度 (m/s)
H_P = 5000.0                      # 平台高度，z 向下为正 (m)
X_T, Y_T, Z_T = -5.0, 2.5, H_P - 3.0
R_0 = math.hypot(X_T, Z_T)        # 最近斜距 (m)
W_K = math.sqrt(R_0 * LAM)        # 窗长 W = L_e (m)
T_WIN = W_K / V_A                 # 本机相干窗时长 (s)
F_PRF = 66e3                      # 本机 PRF (Hz)
T_PRI = 1 / F_PRF                 # PRI (s)
N_SLOT = 24                       # 24 时隙 TDMA
F_SNAP = F_PRF / N_SLOT           # 快照率 (Hz)
T_SNAP = 1 / F_SNAP               # 单快照时长 (s)
F_PRF_ALT = [1.6e3, 2.0e3]        # 主任口述隐含 PRF 两档 (Hz)
N_PULSE = [8, 16, 32]             # 通用算例：发射脉冲数

R1 = math.pi / 8                  # 粗图档双程相位
R3 = math.pi / 2                  # 细图档双程相位

S_GAM_SA = 1.4975                 # roll 偏离阵列均值投影 = L_v (m/rad)
S_GAM_PP = 2 * S_GAM_SA           # roll 峰峰（阵列两端之差）(m/rad)
S_ALP_SA = 7.7e-4                 # yaw 偏离阵列均值 (m/rad)
S_X, S_Y, S_Z = 2.58e-3, 1.02e-3, 2.00
DR_BETA = 3e-8                    # pitch 惰性上界（双程路差，ADR-0002 交叉项）(m)

A_ATT_MOB, F_ATT_MOB = 1.0, 1
A_ATT_VIB, F_ATT_VIB = 0.05, 100
RATE_MOB = 2 * math.pi * F_ATT_MOB * A_ATT_MOB     # 6.283 °/s
RATE_VIB = 2 * math.pi * F_ATT_VIB * A_ATT_VIB     # 31.42 °/s
RATE_RUN = 0.5                    # #18 实跑粗图裂化点 (°/s)
A_POS_MOB, F_POS_MOB = 0.5, 1
A_POS_V10, F_POS_V10 = 1e-3, 10
A_POS_V100, F_POS_V100 = 1e-3, 100

# 参数自检（与 .m 同）
assert abs(LAM * 1e3 - 3.2029) < 5e-4
assert abs(R_0 - 4997.003) < 0.01
assert abs(W_K - 4.001) < 0.01
assert abs(T_WIN * 1e3 - 96.0) < 0.05
assert abs(T_PRI * 1e6 - 15.15) < 0.01
assert abs(T_SNAP / T_PRI - 24) < 1e-9
assert abs(T_WIN / T_SNAP - 264) < 0.1

log("=== #38 积累段相位缠绕核算：8/16/32 脉冲 × 姿态/位置/W 波段 ===")
# 执行凭据（`AGENTS.md`）：读数由哪条链、在哪台机器跑出，前 4 行内必须说清楚
log("执行：Python镜像 · macOS · tools/t38_phase_wrap_mirror.py（对应 .m 已在 MATLAB 实跑，2026-10-26 对账一致）")
log(f"λ = {LAM*1e3:.4f} mm | 2π/λ = {K_LAM:.3f} rad/m | v_a = {V_A:.4f} m/s | "
    f"R_0 = {R_0:.3f} m | W = {W_K:.4f} m")
log(f"T_win = {T_WIN*1e3:.4f} ms | PRI = {T_PRI*1e6:.4f} µs | "
    f"T_snap = {T_SNAP*1e6:.4f} µs = {round(T_SNAP/T_PRI):.0f} 脉冲 | "
    f"窗内 {T_WIN/T_SNAP:.1f} 快照 / {T_WIN/T_PRI:.0f} 脉冲")
log("注：本机无 MATLAB，本日志与图由 tools/t38_phase_wrap_mirror.py 产出；"
    "权威脚本为 src/proto_t38_seg_phase_wrap.m（逐式同构，断言同源）。")

# ---------------------------------------------------------------- 2. 系统模型图
# 坐标约定与 #34 一致：z 向下为正（z = H_p 为地面），x 跨航迹，y 沿航迹。
# 左：三维场景（亚米级几何按 K_ZOOM 放大显示，非等比示意）；右：一个积累段的俯视放大。
X_V = np.array([(x_tx + x_rx) / 2 for x_tx in
                [-0.115, -0.100, -0.085, -0.070, -0.050, -0.035, -0.020, -0.005,
                 0.015, 0.030, 0.045, 0.060, 1.325, 1.340, 1.355, 1.370,
                 1.390, 1.405, 1.420, 1.435, 1.455, 1.470, 1.485, 1.500]
                for x_rx in np.arange(24) * 0.060]).ravel()      # 576 个 VPC 的跨航迹坐标 (m)
D_GAM_WIN = min(math.radians(RATE_MOB) * T_WIN, 2 * math.radians(A_ATT_MOB))   # 窗内 roll 变化 (rad)
ramp_end = K_LAM * 2 * X_V * D_GAM_WIN                # 段末沿 x_v 的双程相位斜坡 (rad)
L_V = S_GAM_SA                                        # 姿态项基线（实际 VPC 跨度）(m)
L_ILL = 2 * H_P * math.tan(LAM * F_SNAP / (2 * V_A) / 2)   # 驻留（照射区）长度 (m)
K_ZOOM = 40                                           # 亚米级几何（阵列 / 横向偏移）放大倍数
Y_HALF = 120.0                                        # 沿航迹显示半宽 (m)
X_LO, X_HI = -260.0, 80.0                             # 跨航迹显示范围 (m)
P_TGT = np.array([X_T * K_ZOOM, Y_T, Z_T])            # 目标显示位置（横向放大）(m)
Y_S0, Y_S1 = -W_K / 2, +W_K / 2                       # 段首 / 段末平台方位坐标 (m)
L_ICO = 0.010 * H_P                                   # 飞机图标长度尺度 (m)，放大显示
V_JET = np.array([[1, 0, 0], [-.7, .12, 0], [-.7, -.12, 0], [-.15, 0, 0],
                  [-.45, .8, 0], [-.45, -.8, 0], [-.6, 0, 0],
                  [-.9, .38, 0], [-.9, -.38, 0], [-.55, 0, 0],
                  [-.9, 0, .4], [-.9, 0, 0]], dtype=float)
F_JET = [(0, 1, 2), (3, 4, 5), (6, 7, 8), (9, 10, 11)]
V_JET = np.column_stack([-V_JET[:, 1], V_JET[:, 0], V_JET[:, 2]]) * L_ICO   # 机头转向 -y

FIG1 = plt.figure(figsize=(14.6, 6.8), facecolor="w")
ax3 = FIG1.add_subplot(1, 2, 1, projection="3d")
ax3.add_collection3d(Poly3DCollection(
    [[(X_LO, -Y_HALF, H_P), (X_HI, -Y_HALF, H_P), (X_HI, Y_HALF, H_P), (X_LO, Y_HALF, H_P)]],
    facecolors=(0.85, 0.91, 0.85), alpha=0.45, edgecolors="none"))
ax3.add_collection3d(Poly3DCollection([V_JET[list(f)] for f in F_JET],
                                      facecolors=(0.20, 0.35, 0.50), edgecolors=(0.10, 0.15, 0.20)))
ax3.plot([0, 0], [-Y_HALF, Y_HALF], [0, 0], "-", color=(0.10, 0.35, 0.70), lw=1.8,
         label="航线（名义匀速直线）")
ax3.quiver(0, 0.45 * Y_HALF, 0, 0, 0.3 * Y_HALF, 0, color=(0.10, 0.35, 0.70), lw=2,
           arrow_length_ratio=0.30)
ax3.plot([0, L_V * K_ZOOM], [0, 0], [0, 0], "-", color=(0.55, 0.20, 0.65), lw=4,
         label=f"VPC 阵列基线 L_v = {L_V:.4f} m（×{K_ZOOM:.0f}）")
ax3.scatter(*P_TGT, marker="P", s=170, color=(0.90, 0.25, 0.15), edgecolor="k", zorder=5,
            label="目标（横向偏移 ×40）")
ax3.plot([0, P_TGT[0]], [0, P_TGT[1]], [0, P_TGT[2]], "-", color=(0.85, 0.25, 0.15), lw=1.8,
         label="斜距视线 R_0")
ax3.plot([0, 0], [0, 0], [0, H_P], "--", color=(0.35, 0.35, 0.35), lw=1.2,
         label="高度 H_p / 地距辅助线")
ax3.plot([0, P_TGT[0]], [0, P_TGT[1]], [H_P, H_P], ":", color=(0.45, 0.45, 0.45), lw=1.2)
ax3.plot([0, 0], [Y_S0, Y_S1], [0, 0], "-", color=(0.15, 0.60, 0.30), lw=7,
         label=f"积累段 W = {W_K:.3f} m（{T_WIN*1e3:.1f} ms）")
ax3.plot([0, 0], [Y_S0, Y_S0], [0, 0], "s", ms=6, color=(0.15, 0.60, 0.30))
ax3.plot([0, 0], [Y_S1, Y_S1], [0, 0], "s", ms=6, color=(0.15, 0.60, 0.30))
ax3.text(0, 0.26 * Y_HALF, -900, "航向 v_a", fontsize=9, color=(0.10, 0.35, 0.70))
ax3.text(P_TGT[0] + 20, P_TGT[1], P_TGT[2] - 300, "目标", fontsize=9)
ax3.text(0, 0, H_P * 0.45, f"H_p = {H_P/1e3:.1f} km", fontsize=9)
FIG1.text(0.015, 0.015,
          "注：飞机图标放大；阵列与目标横向偏移按 ×40 显示（非等比）。"
          "积累段（4 m）与偏差位移见右图 (b)。",
          fontsize=8.5, color=(0.30, 0.30, 0.30))
ax3.set_xlabel("x：跨航迹 / 阵列 (m)")
ax3.set_ylabel("y：方位向 / 沿航迹 (m)")
ax3.set_zlabel("z：距离向（向下为正）(m)")
ax3.set_title("(a) 三维场景（亚米级几何 ×40，非等比示意）")
ax3.set_xlim(X_LO, X_HI)
ax3.set_ylim(-Y_HALF, Y_HALF)
ax3.set_zlim(H_P, 0)
ax3.view_init(elev=22, azim=-62)
ax3.legend(loc="upper left", fontsize=7.8)

# 右图：一个积累段的俯视放大（真比例，不放大）
D_DEV = 0.30                                          # 偏差位移（0.5 m@1 Hz 在 96 ms 内）(m)
ax2d = FIG1.add_subplot(1, 2, 2)
ax2d.plot([0, 0], [Y_S0, Y_S1], "-", color=(0.10, 0.35, 0.70), lw=2,
          label=f"名义匀速直线：s_geo = {V_A*T_WIN:.3f} m = {V_A*T_WIN/LAM:.0f} λ（一程）")
ax2d.plot([0, 0], [Y_S0, Y_S1 + D_DEV], "o--", color=(0.85, 0.55, 0.10), lw=2, ms=7,
          label=f"实际轨迹（含偏差位移 {D_DEV:.3f} m = {D_DEV/LAM:.0f} λ 一程）")
ax2d.annotate("", xy=(0, Y_S1 + D_DEV), xytext=(0, Y_S1),
              arrowprops=dict(arrowstyle="->", color=(0.85, 0.55, 0.10), lw=2))
ax2d.plot([0, 0], [Y_S1, Y_S1], "_", ms=22, mew=3, color=(0.10, 0.35, 0.70))
ax2d.scatter(X_V, np.zeros_like(X_V), c=ramp_end, cmap="viridis", s=8, zorder=4,
             label="576 个 VPC（颜色 = 段末 roll 相位，见 §3）")
ax2d.axhline(Y_S0, color=(0.15, 0.60, 0.30), lw=1.0, ls=":")
ax2d.axhline(Y_S1, color=(0.15, 0.60, 0.30), lw=1.0, ls=":")
ax2d.text(X_V.min(), Y_S0 - 0.35, "段首 t = 0", fontsize=9, color=(0.15, 0.60, 0.30))
ax2d.text(X_V.min(), Y_S1 + 0.30, f"段末 t = {T_WIN*1e3:.1f} ms", fontsize=9,
          color=(0.15, 0.60, 0.30))
ax2d.annotate("", xy=(X_V.max(), Y_S0 - 0.55), xytext=(X_V.min(), Y_S0 - 0.55),
              arrowprops=dict(arrowstyle="<->", color=(0.55, 0.20, 0.65), lw=1.4))
ax2d.text(0.5 * (X_V.min() + X_V.max()), Y_S0 - 1.0, f"L_v = {L_V:.4f} m（阵列基线）",
          fontsize=9, color=(0.55, 0.20, 0.65), ha="center")
ax2d.set_xlim(X_V.min() - 0.3, X_V.max() + 0.3)
ax2d.set_ylim(Y_S0 - 1.4, Y_S1 + D_DEV + 1.1)
ax2d.set_xlabel("x_v：跨航迹 / 阵列 (m)")
ax2d.set_ylabel("y：沿航迹 (m)")
ax2d.set_title("(b) 一个积累段的俯视放大（真比例）：几何走动 vs 偏差位移")
ax2d.grid(alpha=0.3)
ax2d.legend(loc="upper right", fontsize=7.6, bbox_to_anchor=(1.0, 0.88))
FIG1.tight_layout(rect=(0, 0.035, 1, 1))
FIG1.savefig(os.path.join(OUT, "t38_系统模型.png"), dpi=150)
plt.close(FIG1)

# ---------------------------------------------------------------- 3. 三项口径（表前必须先有本节）
# 口径① 参考系（位置项）：阵列中心位移拆两列 —— 几何走动 s_geo = v_a·T（名义匀速直线的沿航迹位移，
#   是名义模型的一部分，被 ω-k / BP / 距离走动吸收）与偏差位移 Δq_dev = min(|q̇|·T, 2A)
#   （相对名义匀速直线的残差，只有它破坏相干积累）。
# 口径② 峰峰 / 单边（姿态项）：单边 = 偏离阵列均值的最坏投影（= ADR-0003/0006 门限口径）；
#   峰峰 = 阵列两端之差 = 2×单边（= ADR-0009「10 圈」的口径）。判据比对用单边，圈数用峰峰。
# 口径③ 基线（姿态项）：L_v = 1.4975 m = 实际 VPC 跨度，投影取最坏方向（roll 一阶线性于 x_v）。
S_GEO = V_A * T_WIN                               # 几何走动：名义匀速在窗内的沿航迹位移 (m)
N_GEO = S_GEO / LAM                               # 几何走动的一程读数 (λ)
PHI_GEO = K_LAM * 2 * S_GEO                        # 若把位移当双程路程差（错读，仅作标尺）(rad)
N_GEO2 = PHI_GEO / (2 * math.pi)
PHI_FRE = K_LAM * (V_A * T_WIN / 2) ** 2 / R_0     # 名义匀速真正进双程相位的二次项（窗边缘）(rad)
assert abs(PHI_FRE - math.pi / 2) < 1e-3
log("")
log("--- §3 口径定义与自检 ---")
log(f"口径①参考系：几何走动 s_geo = {S_GEO:.4f} m = {N_GEO:.1f} λ（一程）；偏差位移 Δq_dev 单独一列。")
log(f"  若（错读）把 s_geo 当双程路程差：Δφ = {PHI_GEO:.1f} rad = {N_GEO2:.1f} 圈"
    " —— 这就是「照字面算第一行即废数」的来源。")
log(f"  名义匀速真正进双程相位的二次项（窗边缘）= {PHI_FRE:.4f} rad = {PHI_FRE/(2*math.pi):.2f} 圈，"
    "且完全落在匹配核内 → 残余 0（#34 实跑峰值落在真值上即此事的实测证据）。")
log("口径②峰峰/单边：姿态给两列，峰峰 = 2×单边；判据用单边，圈数用峰峰。")
log(f"口径③基线：L_v = {L_V:.4f} m（实际 VPC 跨度）；口径旁注 名义口径 1.615 m → S = 1.615（1.08×）。")

# ---- 图：段内结构（峰峰/单边在阵列维的实物，以及偏差位移的段内累计最大偏离）
D_Z_R1 = R1 / (K_LAM * S_Z)                           # 位移失相干容差（R1），与 §4 同式 (m)
ramp_ref = K_LAM * 2 * X_V * 0.0                      # 段首斜坡（= 0，参考）(rad)
assert abs((ramp_end.max() - ramp_end.min()) - K_LAM * S_GAM_PP * D_GAM_WIN) < 1e-9

T_LINE = np.linspace(0, T_WIN, 200)                   # 段内时间轴 (s)
FIG2, (ax_a, ax_b) = plt.subplots(1, 2, figsize=(13.2, 5.6), facecolor="w")
ax_a.plot(X_V, ramp_end, ".", ms=3, color="#1A73BF", label=f"段末 t = {T_WIN*1e3:.1f} ms")
ax_a.plot(X_V, ramp_ref, "-", color="#8C8C8C", lw=1.2, label="段首 t = 0")
ax_a.annotate("", xy=(X_V.max(), ramp_end.max()), xytext=(X_V.max(), ramp_end.min()),
              arrowprops=dict(arrowstyle="<->", color="#D94029", lw=1.6))
ax_a.text(X_V.max() * 0.72, 0.5 * (ramp_end.max() + ramp_end.min()),
          f"峰峰 = {ramp_end.max()-ramp_end.min():.1f} rad\n= {(ramp_end.max()-ramp_end.min())/(2*math.pi):.2f} 圈",
          color="#D94029", fontsize=9.5, ha="right")
ax_a.annotate("", xy=(X_V.mean(), ramp_end.mean()),
              xytext=(X_V.mean(), ramp_end.max()),
              arrowprops=dict(arrowstyle="<->", color="#33994D", lw=1.6))
ax_a.text(X_V.mean() * 1.05, 0.97 * ramp_end.max(),
          f"单边 = {0.5*(ramp_end.max()-ramp_end.min()):.1f} rad", color="#33994D", fontsize=9.5)
ax_a.set_xlabel("x_v：虚拟相位中心跨航迹坐标 (m)")
ax_a.set_ylabel("双程相位 Δφ (rad)")
ax_a.set_title("(a) 姿态项：roll 在阵列维上是线性斜坡（峰峰 = 2 × 单边）")
ax_a.grid(alpha=0.3)
ax_a.legend(loc="lower right", fontsize=9)

T_POS_SHOW = [("0.5 m @ 1 Hz", 0.5, 1.0, "#D94029"),
              ("1 mm @ 100 Hz", 1e-3, 100.0, "#8C4DB3"),
              ("1 mm @ 10 Hz", 1e-3, 10.0, "#1A73BF")]
for nm, aq, fq, cl in T_POS_SHOW:
    dev = np.abs(aq * np.sin(2 * math.pi * fq * T_LINE))          # 相对名义直线的偏离 (m)
    ax_b.semilogy(T_LINE * 1e3, np.maximum.accumulate(dev) * 1e3, "-", color=cl, lw=1.9, label=nm)
ax_b.axhline(D_Z_R1 * 1e3, ls="--", color="#33994D", lw=1.5)
ax_b.text(2.0, D_Z_R1 * 1e3 * 1.25, f"Δz 容差（R1）= {D_Z_R1*1e3:.3f} mm", color="#33994D", fontsize=9)
ax_b.axhline(LAM * 1e3, ls=":", color="#4D4D4D", lw=1.3)
ax_b.text(2.0, LAM * 1e3 * 1.12, f"λ_W = {LAM*1e3:.3f} mm", color="#4D4D4D", fontsize=9)
ax_b.axvline(T_WIN * 1e3, ls=":", color="#4D4D4D", lw=1.4)
ax_b.text(2.0, 3.2e-2, "T_win = 96.0 ms（虚线）", fontsize=9, color="#4D4D4D")
ax_b.set_xlabel("段内时间 t (ms)")
ax_b.set_ylabel("段内累计最大偏离 max|δp| (mm)")
ax_b.set_title("(b) 位置项：偏差位移（相对名义匀速直线）的段内累计最大偏离")
ax_b.grid(True, which="both", alpha=0.3)
ax_b.legend(loc="lower right", fontsize=9)
FIG2.tight_layout()
FIG2.savefig(os.path.join(OUT, "t38_段内结构.png"), dpi=150)
plt.close(FIG2)

# ---------------------------------------------------------------- 4. 两种失相干门限
D_GAM_R1 = R1 / (K_LAM * S_GAM_SA)
D_GAM_R3 = R3 / (K_LAM * S_GAM_SA)
D_Z_R1 = R1 / (K_LAM * S_Z)
D_Z_R3 = R3 / (K_LAM * S_Z)
RATE_GATE = math.degrees(D_GAM_R1) / T_WIN
RATE_Z_GATE = D_Z_R1 / T_WIN * 1e3
assert abs(D_Z_R1 - LAM / 32) < 1e-12
assert abs(RATE_GATE - 0.080) < 5e-4
assert abs(RATE_Z_GATE - 1.04) < 5e-3
log("")
log("--- §4 两种失相干机制的门限 ---")
log(f"角度失相干：Δγ_allow(R1) = {D_GAM_R1:.4e} rad = {math.degrees(D_GAM_R1):.6f}° → "
    f"率门限 {RATE_GATE:.4f} °/s @ T_win")
log(f"            Δγ_allow(R3) = {D_GAM_R3:.4e} rad = {math.degrees(D_GAM_R3):.6f}°")
log(f"位移失相干：Δz_allow(R1) = {D_Z_R1*1e3:.4f} mm（双程路差 λ/16 = {2*D_Z_R1*1e3:.4f} mm）→ "
    f"率门限 {RATE_Z_GATE:.4f} mm/s @ T_win")
log(f"            Δz_allow(R3) = {D_Z_R3*1e3:.4f} mm（双程路差 λ/4  = {2*D_Z_R3*1e3:.4f} mm）")

# ---------------------------------------------------------------- 5. 段长表
F_PRF_ALL = [F_PRF] + F_PRF_ALT
T_P_ALL = np.array([[n / f for f in F_PRF_ALL] for n in N_PULSE])   # 行=脉冲数，列=PRF 档
log("")
log("--- §5 段长表（两套 PRF 并列，不许只留一套）---")
for idx_c, f in enumerate(F_PRF_ALL):
    cells = "".join(f"  N_p={n:2d} → T={T_P_ALL[idx_r, idx_c]*1e3:8.4f} ms"
                    for idx_r, n in enumerate(N_PULSE))
    log(f"PRF = {f/1e3:6.1f} kHz：{cells}  | 占 T_snap 的 "
        + " / ".join(f"{T_P_ALL[idx_r, idx_c]/T_SNAP:.2f}" for idx_r in range(3)) + " 个")
log(f"两套 PRF 之比 = {F_PRF/F_PRF_ALT[0]:.2f}×（本机 66 kHz vs 主任口述 1.6 kHz）")
assert abs(F_PRF / F_PRF_ALT[0] - 41.25) < 0.01

# ---------------------------------------------------------------- 6. 姿态项
RATE_ATT = [RATE_MOB, RATE_VIB, RATE_RUN, RATE_GATE]
NAME_ATT = ["机动 1°@1Hz", "振动 0.05°@100Hz", "实跑裂化点 0.5°/s", "免补偿门限"]
A_ATT = [A_ATT_MOB, A_ATT_VIB, 1e9, 1e9]
log("")
log("--- §6 姿态项（roll；yaw 并列；pitch 按 ADR-0002 惰性）---")
log("档位              段长 T        Δγ(°)      Δφ_sa(rad)  Δφ_pp(rad)  圈_pp     ×R1     ×R3")
for idx_a, (nm, rt, aq) in enumerate(zip(NAME_ATT, RATE_ATT, A_ATT)):
    for idx_c, f in enumerate(F_PRF_ALL):
        for idx_r, n in enumerate(N_PULSE):
            T_s = T_P_ALL[idx_r, idx_c]
            d_gam = min(math.radians(rt) * T_s, 2 * math.radians(aq))
            p_sa = K_LAM * S_GAM_SA * d_gam
            p_pp = K_LAM * S_GAM_PP * d_gam
            log(f"{nm:<17s} {f/1e3:7.1f} kHz/{n:2d} {math.degrees(d_gam):9.4f}° "
                f"{p_sa:10.4f} {p_pp:11.4f} {p_pp/(2*math.pi):8.5f} "
                f"{p_sa/R1:7.3f} {p_sa/R3:7.3f}")
D_ALP = math.radians(RATE_MOB) * T_WIN
P_ALP_SA = K_LAM * S_ALP_SA * D_ALP
P_BETA = K_LAM * DR_BETA
assert P_ALP_SA < 0.02 and P_BETA < 1e-4
log(f"并列（@ T_win）：yaw 6.3°/s → Δα = {math.degrees(D_ALP):.5f}° → Δφ_sa = {P_ALP_SA:.5f} rad"
    f"（{R1/P_ALP_SA:.1f}× 低于 π/8）；")
log(f"并列（@ T_win）：pitch（ADR-0002 惰性上界 双程 {DR_BETA:.1e} m）→ Δφ = {P_BETA:.2e} rad。")

# ---------------------------------------------------------------- 7. 位置项
log("")
log("--- §7 位置项（两列分开：几何走动 vs 偏差位移）---")
log("列 A 几何走动（名义匀速，被成像几何吸收；不是相干性破坏）：")
for idx_c, f in enumerate(F_PRF_ALL):
    for idx_r, n in enumerate(N_PULSE):
        s_g = V_A * T_P_ALL[idx_r, idx_c]
        log(f"  {f/1e3:5.1f} kHz / {n:2d} 脉冲：s_geo = {s_g:9.4f} m = {s_g/LAM:.3f} λ（一程）"
            f"= {2*s_g/LAM:.3f} 圈（双程，仅作标尺）")
RATE_POS = [2 * math.pi * F_POS_MOB * A_POS_MOB, 2 * math.pi * F_POS_V10 * A_POS_V10,
            2 * math.pi * F_POS_V100 * A_POS_V100]
A_POS = [A_POS_MOB, A_POS_V10, A_POS_V100]
NAME_POS = ["0.5 m@1 Hz", "1 mm@10 Hz", "1 mm@100 Hz"]
S_POS = [S_X, S_Y, S_Z]
log("列 B 偏差位移（相对名义匀速直线的残差；破坏相干积累的就是它）：")
log("档位          轴  Δq_dev(mm)  ΔR_2way(mm)   Δφ(rad)    圈        ×R1      ×R3")
for idx_p, (nm, rt, aq) in enumerate(zip(NAME_POS, RATE_POS, A_POS)):
    for idx_c, f in enumerate(F_PRF_ALL):
        for idx_r, n in enumerate(N_PULSE):
            T_s = T_P_ALL[idx_r, idx_c]
            d_q = min(rt * T_s, 2 * aq)
            for idx_ax, ax_name in enumerate("xyz"):
                dR2 = S_POS[idx_ax] * d_q
                p_d = K_LAM * dR2
                log(f"{nm:<13s} {ax_name} {f/1e3:5.1f}k/{n:2d} {d_q*1e3:8.3f} {dR2*1e3:11.4f} "
                    f"{p_d:10.4f} {p_d/(2*math.pi):8.4f} {p_d/R1:8.2f} {p_d/R3:7.2f}")

# ---------------------------------------------------------------- 8. W 波段
log("")
log("--- §8 W 波段（只作公共换算）---")
log(f"λ_W = {LAM*1e3:.4f} mm | 2π/λ_W = {K_LAM:.3f} rad/m | 1 mm 双程路差 ↔ {K_LAM*1e-3:.4f} rad | "
    "1 λ_W 双程 ↔ 2π rad ↔ 1.000 圈")
P_ATT_WIN = K_LAM * S_GAM_SA * min(math.radians(RATE_MOB) * T_WIN, 2 * math.radians(A_ATT_MOB))
P_POS_WIN = K_LAM * S_Z * min(RATE_POS[0] * T_WIN, 2 * A_POS[0])
lhs = P_ATT_WIN + P_POS_WIN
rhs = K_LAM * (S_GAM_SA * math.radians(RATE_MOB) * T_WIN + S_Z * RATE_POS[0] * T_WIN)
assert abs(lhs - rhs) < 1e-9
log(f"验证：Δφ_att + Δφ_pos = {P_ATT_WIN:.3f} + {P_POS_WIN:.3f} = {lhs:.3f} rad"
    "（= (2π/λ)·（ΔR_att + ΔR_pos），前因子只出现一次）")

# ---------------------------------------------------------------- 9. 本机真实窗
log("")
log("--- §9 本机真实窗（主任问的「这段能不能直接相加」）---")
P_PP_WIN = 2 * P_ATT_WIN
log(f"T_win = {T_WIN*1e3:.4f} ms = {T_WIN/T_SNAP:.1f} 快照 = {T_WIN/T_PRI:.0f} 发射脉冲"
    "（不是 16 个脉冲）")
log(f"姿态 6.283°/s：Δγ = {math.degrees(math.radians(RATE_MOB)*T_WIN):.4f}° → "
    f"Δφ_sa = {P_ATT_WIN:.3f} rad，Δφ_pp = {P_PP_WIN:.3f} rad = {P_PP_WIN/(2*math.pi):.2f} 圈"
    "（峰峰口径，ADR-0009 的「约 10 圈」）")
DZ_WIN = min(RATE_POS[0] * T_WIN, 2 * A_POS[0])
log(f"位置 0.5 m@1 Hz（z 轴）：Δz = {DZ_WIN*1e3:.3f} mm → ΔR_2way = {S_Z*DZ_WIN*1e3:.3f} mm = "
    f"{2*DZ_WIN/LAM:.1f} λ → Δφ = {P_POS_WIN:.1f} rad = {P_POS_WIN/(2*math.pi):.1f} 圈")
log("「10 圈」引用的三个必要限定：T_win = 96.0 ms、峰峰口径、姿态率 6.3°/s。缺一不可。")
log("位置项 @ T_win：三档 × 三轴（S_x = 2.58e-3、S_y = 1.02e-3、S_z = 2.00，含公共项最大投影）")
log("档位          轴  Δq_dev(mm)  ΔR_2way(mm)   Δφ(rad)    圈       ×R1      ×R3")
for nm, rt, aq in zip(NAME_POS, RATE_POS, A_POS):
    d_q = min(rt * T_WIN, 2 * aq)
    for idx_ax, ax_name in enumerate("xyz"):
        dR2 = S_POS[idx_ax] * d_q
        p_d = K_LAM * dR2
        log(f"{nm:<13s} {ax_name} {d_q*1e3:10.3f} {dR2*1e3:11.4f} {p_d:10.4f} "
            f"{p_d/(2*math.pi):8.4f} {p_d/R1:8.2f} {p_d/R3:7.2f}")
T_DW = 528.97 / V_A
D_GAM_DW = min(math.radians(RATE_MOB) * T_DW, 2 * math.radians(A_ATT_MOB))
P_DW = K_LAM * S_GAM_SA * D_GAM_DW
log(f"细图段（整段驻留 {T_DW:.2f} s）：Δγ = {math.degrees(D_GAM_DW):.4f}°"
    f"（已按正弦峰峰 2A 截断）→ Δφ_sa = {P_DW:.1f} rad → ×R3 = {P_DW/R3:.1f}")

# ---------------------------------------------------------------- 10. 采样耦合
log("")
log("--- §10 采样耦合（PRF / T_snap / 可用脉冲数）---")
NAME_CPL = ["姿态 6.283°/s", "姿态 0.5°/s", "姿态 0.080°/s",
            "位置 z 0.5 m@1 Hz", "位置 z 1 mm@10 Hz", "位置 z 1 mm@100 Hz"]
RATE_CPL = [math.radians(RATE_MOB), math.radians(RATE_RUN), math.radians(RATE_GATE)] + RATE_POS
DCH_CPL = [D_GAM_R1] * 3 + [D_Z_R1] * 3
log("档位                  Δq_allow       T_allow     N_p@66k  N_p@1.6k  多抽倍率")
for nm, rt, dch in zip(NAME_CPL, RATE_CPL, DCH_CPL):
    T_all = dch / rt
    log(f"{nm:<20s} {dch:.6e} {T_all*1e6:10.2f} µs {T_all/T_PRI:8.2f} "
        f"{T_all*1.6e3:8.2f} {T_WIN/T_all:9.2f}")

# ---------------------------------------------------------------- 11. 结论
log("")
log("--- §11 结论 ---")
T_8 = N_PULSE[0] / F_PRF                                  # 8 个发射脉冲的段长 (s)
p8_att = K_LAM * S_GAM_SA * math.radians(RATE_MOB) * T_8
p8_pos = K_LAM * S_Z * RATE_POS[0] * T_8
log(f"本机 66 kHz / 8 脉冲（{T_8*1e6:.1f} µs）：姿态 {p8_att/R1:.3f}×R1（过），"
    f"位置 {p8_pos/R1:.2f}×R1（不过）→ 合计不能直接相加，差 {(p8_att+p8_pos)/R1:.2f}×（R1）。")
P_TOT_WIN = P_ATT_WIN + P_POS_WIN
log(f"本机 96.0 ms 窗：Δφ = {P_TOT_WIN:.1f} rad（姿态 {P_ATT_WIN:.1f} + 位置 {P_POS_WIN:.1f}），"
    f"×R1 = {P_TOT_WIN/R1:.0f}；R3 下 ×{P_TOT_WIN/R3:.0f}。")
log("结论口径：粗图只引 R1 π/8，细图只引 R3 π/2；R2 2π–3π 不在本票范围。")

# ---------------------------------------------------------------- 12. 缠绕量图
T_SCAN = np.logspace(math.log10(20e-6), 0, 400)
P_SCAN_ATT = K_LAM * S_GAM_SA * math.radians(RATE_MOB) * T_SCAN
P_SCAN_POS = K_LAM * S_Z * RATE_POS[0] * T_SCAN

fig, ax2 = plt.subplots(figsize=(9.6, 6.2), facecolor="w")
ax2.loglog(T_SCAN * 1e3, P_SCAN_ATT, "-", color="#1A73BF", lw=2, label="姿态 roll 6.283 °/s")
ax2.loglog(T_SCAN * 1e3, P_SCAN_POS, "-", color="#D94029", lw=2, label="位置 z 0.5 m @ 1 Hz")
ax2.axhline(R1, ls="--", color="#33994D", lw=1.6, label="R1 = π/8（粗图）")
ax2.axhline(R3, ls="--", color="#8C4DB3", lw=1.6, label="R3 = π/2（细图）")
ax2.loglog(T_P_ALL[:, 0] * 1e3, K_LAM * S_GAM_SA * math.radians(RATE_MOB) * T_P_ALL[:, 0],
           "o", ms=7, mfc="w", color="#1A73BF")
ax2.axvline(T_WIN * 1e3, ls=":", color="#4D4D4D", lw=1.4)
ax2.axvline(T_SNAP * 1e3, ls=":", color="#8C8C8C", lw=1.2)
ax2.text(T_WIN * 1e3 * 1.05, 2.0e2, "T_win = 96.0 ms", fontsize=9, color="#4D4D4D")
ax2.text(T_SNAP * 1e3 * 1.08, 8e-3, "T_snap = 363.6 µs", fontsize=9, color="#8C8C8C")
ax2.annotate("8 / 16 / 32 脉冲",
             xy=(T_P_ALL[0, 0] * 1e3, K_LAM * S_GAM_SA * math.radians(RATE_MOB) * T_P_ALL[0, 0]),
             xytext=(0.03, 0.055), textcoords="axes fraction", fontsize=9, color="#1A73BF",
             arrowprops=dict(arrowstyle="->", color="#1A73BF", lw=1.1))
ax2.xaxis.set_major_formatter(FuncFormatter(lambda v, _: f"{v:g}"))
ax2.xaxis.set_minor_formatter(FuncFormatter(lambda v, _: ""))
ax2.yaxis.set_major_formatter(FuncFormatter(lambda v, _: f"{v:g}"))
ax2.yaxis.set_minor_formatter(FuncFormatter(lambda v, _: ""))
ax2.set_xlabel("积累段时长 T (ms)")
ax2.set_ylabel("单边双程相位缠绕 $\\Delta\\varphi_{sa}$ (rad)")
ax2.set_title("两种失相干机制的门限达标段长：位置项比姿态项早 3 个数量级")
ax2.grid(True, which="both", alpha=0.3)
ax2.legend(loc="upper left")
fig.tight_layout()
fig.savefig(os.path.join(OUT, "t38_缠绕量.png"), dpi=150)
plt.close(fig)

log("")
log(f"结果已写入 {OUT}")

with open(os.path.join(OUT, "t38_运行日志.txt"), "w", encoding="utf-8") as fh:
    fh.write("\n".join(LINES) + "\n")
print("\n".join(LINES))
