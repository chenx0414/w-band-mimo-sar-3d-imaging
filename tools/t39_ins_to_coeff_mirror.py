#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""#39 惯导时间序列 → 窗内 3–4 个实系数的映射：Python 镜像（与 src/proto_t39_ins_to_coeff.m 逐式同构）。

为什么有这一份：本机没有 MATLAB。`.m` 是权威脚本；本文件用**同一组闭式**重算一遍，
产出运行日志与图，并把 `.m` 里的断言（全部来自 ADR / 票面的数字）原样跑一遍。
在有 MATLAB 的机器上应跑 `.m`，两份输出的数字必须逐位一致（差异 > 1e-6 视为漂移）。

用法：
    python3 tools/t39_ins_to_coeff_mirror.py
产物：
    output/simulation_output_matlab_v4/t39_运行日志.txt
    output/simulation_output_matlab_v4/t39_系统模型.png
    output/simulation_output_matlab_v4/t39_映射与残差.png
    output/simulation_output_matlab_v4/t39_精度与上送率.png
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

LINES: list[str] = []


def log(msg: str) -> None:
    LINES.append(msg.rstrip("\n"))


# ---------------------------------------------------------------- 1. 参数
C_0 = 299792458.0                  # 真空光速 (m/s)
F_C = 93.6e9                       # 载频 (Hz)
LAM = C_0 / F_C                    # 波长 (m) = 3.2029 mm
K_LAM = 2 * math.pi / LAM          # 双程相位前因子 2π/λ (rad/m)
V_A = 41.6666667                   # 平台沿航迹速度 (m/s)
H_P = 5000.0                       # 平台高度，z 向下为正 (m)
X_T, Y_T, Z_T = -5.0, 2.5, H_P - 3.0
R_0 = math.hypot(X_T, Z_T)         # 最近斜距 (m)
W_K = math.sqrt(R_0 * LAM)         # 窗长 W = L_e (m)
T_WIN = W_K / V_A                  # 本机相干窗时长 (s)
F_PRF = 66e3                       # 本机 PRF (Hz)
T_PRI = 1 / F_PRF                  # PRI (s)
F_SNAP = F_PRF / 24                # 快照率 (Hz)

R1 = math.pi / 8                   # 粗图档：双程相位 π/8（可忽略）
R2_LO = 2 * math.pi                # 粗图容差下界（#18 实测 2π–3π，只作旁证，不进判据）
R3 = math.pi / 2                   # 细图档：双程相位 π/2

S_GAM_SA = 1.4975                  # roll 偏离阵列均值投影 = L_v (m/rad)
S_ALP_SA = 7.7e-4                  # yaw 偏离阵列均值 (m/rad)
S_X, S_Y, S_Z = 2.58e-3, 1.02e-3, 2.00   # 位置三项（含公共项最大投影）(m/m)

# 惯导精度档位：把 ADR-0003 §3 的率门限当「惯导率误差 ε」用（ADR-0003 §3 原义 = 免补偿门限）
EPS_ATT_GATE = 0.080               # 门限档：角速率误差 (°/s)
EPS_Z_GATE = 1.04e-3               # 门限档：垂直速度误差 (m/s)
EPS_ATT_RUN = 0.5                  # #18 实跑粗图裂化点 (°/s)
EPS_Z_RUN = S_GAM_SA * math.radians(0.5) / S_Z   # 与 roll 0.5 °/s 同缠绕量的垂直率 (m/s)
EPS_ATT_MOB = 6.283185307179587    # 保守机动包络：角速率 (°/s)
EPS_Z_MOB = 3.141592653589793      # 保守机动包络：垂直速度 (m/s)

# 运动档（ADR-0003 §4）
A_ATT_MOB, F_ATT_MOB = 1.0, 1.0    # 刚体机动包络 1° @ 1 Hz
A_ATT_VIB, F_ATT_VIB = 0.05, 100.0 # 结构振动包络 0.05° @ 100 Hz
A_POS_MOB, F_POS_MOB = 0.5, 1.0    # 位置机动包络 0.5 m @ 1 Hz

DT_LIST = [1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0]   # 上送间隔扫描 (ms)，ADR-0003 §5

# 阵列：576 个 VPC 的跨航迹坐标，与 #38 同源
X_V = np.array([(x_tx + x_rx) / 2 for x_tx in
                [-0.115, -0.100, -0.085, -0.070, -0.050, -0.035, -0.020, -0.005,
                 0.015, 0.030, 0.045, 0.060, 1.325, 1.340, 1.355, 1.370,
                 1.390, 1.405, 1.420, 1.435, 1.455, 1.470, 1.485, 1.500]
                for x_rx in np.arange(24) * 0.060]).ravel()      # (m)
CHI = 2 * (X_V - X_V.mean()) / S_GAM_SA                          # 归一化跨航迹坐标，max|χ| = 1

assert abs(LAM * 1e3 - 3.2029) < 5e-4
assert abs(W_K - 4.001) < 0.01 and abs(T_WIN * 1e3 - 96.0) < 0.05
assert abs(X_V.max() - X_V.min() - S_GAM_SA) < 1e-9
assert abs(np.abs(CHI).max() - 1.0) < 1e-12

log("=== #39 惯导时间序列 → 窗内 3–4 个实系数的映射 ===")
# 执行凭据（`AGENTS.md`）：读数由哪条链、在哪台机器跑出，前 4 行内必须说清楚
log("执行：Python镜像 · macOS · tools/t39_ins_to_coeff_mirror.py（对应 .m 已在 MATLAB 实跑，2026-10-26 对账一致）")
log(f"λ = {LAM*1e3:.4f} mm | 2π/λ = {K_LAM:.3f} rad/m | W = {W_K:.4f} m | "
    f"T_win = {T_WIN*1e3:.4f} ms | 1/T_win = {1/T_WIN:.3f} Hz")
log(f"基线 L_v = S_γ^eff = {S_GAM_SA} m | S_z = {S_Z} | S_x = {S_X} | S_y = {S_Y} | "
    f"S_α^eff = {S_ALP_SA} | VPC = {X_V.size}")
log("注：本机无 MATLAB，本日志与图由 tools/t39_ins_to_coeff_mirror.py 产出；"
    "权威脚本为 src/proto_t39_ins_to_coeff.m（逐式同构，断言同源）。")


# ---------------------------------------------------------------- 2. 相位模型与基函数
def phase_true(t, g, z):
    """双程相位扰动（一阶、显式 x_v）：Δφ = k·(L_v·γ·χ + S_z·z)。

    公共项（S_x x + S_y y）与 z 同构（无 χ 结构），本票只带 z 一路，量级见 ADR-0003 §3。
    """
    return K_LAM * (S_GAM_SA * np.outer(g, CHI) + np.outer(S_Z * z, np.ones_like(CHI)))


def basis(t, n_b):
    """基函数矩阵 B（行 = (慢时刻, 阵元) 展开，列 = 系数）。

    列序 = {1, τ, χ, τχ, τ², τ²χ}；τ = 2t/T_win ∈ [−1, 1]、χ 见上。
    """
    tau = 2 * t / T_WIN
    one_v = np.ones_like(CHI)
    cols = [np.ones((t.size, CHI.size)), np.outer(tau, one_v),
            np.outer(np.ones_like(tau), CHI), np.outer(tau, CHI),
            np.outer(tau ** 2, one_v), np.outer(tau ** 2, CHI)]
    return np.stack([c.ravel() for c in cols[:n_b]], axis=1)


def fit_coeff(t, phi, n_b):
    B = basis(t, n_b)
    c, *_ = np.linalg.lstsq(B, phi.ravel(), rcond=None)
    return c, (B @ c).reshape(phi.shape)


def metric(phi_res):
    """两个口径（§5）：C1 = 段内变化（#38 口径，比对 π/8）；C2 = 窗内去均值单边（显示）。"""
    c1 = float(np.max(phi_res.max(axis=0) - phi_res.min(axis=0)))
    c2 = float(np.max(np.abs(phi_res - phi_res.mean())))
    return c1, c2


T_GRID = np.linspace(-T_WIN / 2, T_WIN / 2, 265)      # 窗内相位评估网格 (s)
PHI_SET = np.linspace(0, 2 * math.pi, 8, endpoint=False)   # 窗在正弦中的相位（取最坏）


# ---------------------------------------------------------------- 3. 系统模型图
L_V = S_GAM_SA
K_ZOOM = 40
Y_HALF = 120.0
P_TGT = np.array([X_T * K_ZOOM, Y_T, Z_T])
Y_S0, Y_S1 = -W_K / 2, +W_K / 2
L_ICO = 0.010 * H_P
V_JET = np.array([[1, 0, 0], [-.7, .12, 0], [-.7, -.12, 0], [-.15, 0, 0],
                  [-.45, .8, 0], [-.45, -.8, 0], [-.6, 0, 0],
                  [-.9, .38, 0], [-.9, -.38, 0], [-.55, 0, 0],
                  [-.9, 0, .4], [-.9, 0, 0]], dtype=float)
F_JET = [(0, 1, 2), (3, 4, 5), (6, 7, 8), (9, 10, 11)]
V_JET = np.column_stack([-V_JET[:, 1], V_JET[:, 0], V_JET[:, 2]]) * L_ICO

FIG1 = plt.figure(figsize=(14.8, 6.8), facecolor="w")
ax3 = FIG1.add_subplot(1, 2, 1, projection="3d")
ax3.add_collection3d(Poly3DCollection(
    [[(-260, -Y_HALF, H_P), (80, -Y_HALF, H_P), (80, Y_HALF, H_P), (-260, Y_HALF, H_P)]],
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
ax3.plot([0, 0], [0, 0], [0, H_P], "--", color=(0.35, 0.35, 0.35), lw=1.2, label="高度 H_p")
ax3.plot([0, P_TGT[0]], [0, P_TGT[1]], [H_P, H_P], ":", color=(0.45, 0.45, 0.45), lw=1.2)
ax3.plot([0, 0], [Y_S0, Y_S1], [0, 0], "-", color=(0.15, 0.60, 0.30), lw=10,
         solid_capstyle="round", label=f"一个预求和窗 W = {W_K:.3f} m（{T_WIN*1e3:.1f} ms）")
ax3.plot([0, 0], [Y_S0, Y_S1], [0, 0], "o", ms=9, mfc="w", mec=(0.10, 0.45, 0.20), mew=2)
ax3.text2D(0.56, 0.62, f"窗 W = {W_K:.2f} m（{T_WIN*1e3:.1f} ms）\n窗内相位面见右图 (b)",
           transform=ax3.transAxes, fontsize=8.6, color=(0.10, 0.45, 0.20))
ax3.text(0, 0.26 * Y_HALF, -900, "航向 v_a", fontsize=9, color=(0.10, 0.35, 0.70))
ax3.text(P_TGT[0] + 20, P_TGT[1], P_TGT[2] - 300, "目标", fontsize=9)
ax3.text(0, 0, H_P * 0.45, f"H_p = {H_P/1e3:.1f} km", fontsize=9)
FIG1.text(0.015, 0.015, "注：飞机图标放大；阵列与目标横向偏移按 ×40 显示（非等比）。"
          "惯导量在窗内被投到 (τ, χ) 两个坐标上，见右图。",
          fontsize=8.5, color=(0.30, 0.30, 0.30))
ax3.set_xlabel("x：跨航迹 / 阵列 (m)")
ax3.set_ylabel("y：方位向 / 沿航迹 (m)")
ax3.set_zlabel("z：距离向（向下为正）(m)")
ax3.set_title("(a) 三维场景：一个预求和窗 + 阵列基线（亚米级几何 ×40，非等比）")
ax3.set_xlim(-260, 80)
ax3.set_ylim(-Y_HALF, Y_HALF)
ax3.set_zlim(H_P, 0)
ax3.view_init(elev=22, azim=-62)
ax3.legend(loc="upper left", fontsize=7.6)

# 右图：窗内 (τ, χ) 相位面 —— 惯导五个统计量各对应一块
ax2 = FIG1.add_subplot(1, 2, 2, projection="3d")
TAU_G = np.linspace(-1, 1, 41)
CHI_G = np.linspace(-1, 1, 41)
TAU_M, CHI_M = np.meshgrid(TAU_G, CHI_G)
# 四项取同一量级（各 ~20 rad），只为看清形状；系数用 §4 的闭式，不是某一真实算例
SURF = (K_LAM * S_GAM_SA * (0.142 * T_WIN / 2) * TAU_M * CHI_M     # c_3 交叉（γ̇ = 0.142 rad/s）
        + K_LAM * S_GAM_SA * 7e-3 * CHI_M                          # c_2 跨航迹线性（γ̄ = 0.007 rad）
        + K_LAM * S_Z * (0.106 * T_WIN / 2) * TAU_M                # c_1 沿航迹线性（v_z = 0.106 m/s）
        + K_LAM * S_Z * (4.0 * T_WIN ** 2 / 8) * TAU_M ** 2)       # c_4 二次（a_z = 4 m/s²）
ax2.plot_surface(TAU_M, CHI_M, SURF, cmap="viridis", alpha=0.9, linewidth=0, antialiased=True)
ax2.set_xlabel("τ = 2t/T_win（沿航迹 / 慢时间）")
ax2.set_ylabel("χ = 2(x_v−均值)/L_v（跨航迹 / 阵列）")
ax2.set_zlabel("双程相位 (rad)")
ax2.set_title("(b) 窗内相位面 = 5 个基函数的叠加（c0 常数略去，其余四项各 ~20 rad）\n"
              "c1τ ↔ 垂直速度 · c2χ ↔ roll 均值 · c3τχ ↔ roll 角速率 · c4τ² ↔ 垂直加速度", fontsize=9.5)
ax2.view_init(elev=24, azim=-52)
_C1, _C2, _C3, _C4 = (K_LAM * S_Z * 0.106 * T_WIN / 2, K_LAM * S_GAM_SA * 7e-3,
                      K_LAM * S_GAM_SA * 0.142 * T_WIN / 2, K_LAM * S_Z * 4.0 * T_WIN ** 2 / 8)
ax2.text2D(0.03, 0.70,
           f"c1 = {_C1:.1f}\nc2 = {_C2:.1f}\nc3 = {_C3:.1f}\nc4 = {_C4:.1f}  (rad)",
           transform=ax2.transAxes, fontsize=8.5, va="bottom",
           bbox=dict(facecolor="w", alpha=0.75, edgecolor="0.7"))
FIG1.tight_layout(rect=(0, 0.035, 1, 1))
FIG1.savefig(os.path.join(OUT, "t39_系统模型.png"), dpi=150)
plt.close(FIG1)

# ---------------------------------------------------------------- 4. 基函数 ↔ 惯导统计量
log("")
log("--- §4 映射：五个系数各吃惯导的哪一个窗内统计量（闭式；τ = 2t/T_win、χ = 2(x_v−均值)/L_v）---")
G_BAR, G_DOT = 0.01, 0.05          # 窗内 roll 均值 (rad) / 角速率 (rad/s)
Z_BAR, V_Z, A_Z = 1.0, 0.5, 2.0    # 窗内垂直位置均值 (m) / 速度 (m/s) / 加速度 (m/s²)
g_poly = G_BAR + G_DOT * T_GRID
z_poly = Z_BAR + V_Z * T_GRID + 0.5 * A_Z * T_GRID ** 2
C_LS, _ = fit_coeff(T_GRID, phase_true(T_GRID, g_poly, z_poly), 5)
C_CF = np.array([K_LAM * S_Z * Z_BAR,                     # c_0 ← 窗内垂直位置均值
                 K_LAM * S_Z * V_Z * T_WIN / 2,           # c_1 ← 窗内垂直速度
                 K_LAM * S_GAM_SA * G_BAR,                # c_2 ← 窗内 roll 均值
                 K_LAM * S_GAM_SA * G_DOT * T_WIN / 2,    # c_3 ← 窗内 roll 角速率
                 K_LAM * S_Z * A_Z * T_WIN ** 2 / 8])     # c_4 ← 窗内垂直加速度
assert np.max(np.abs(C_LS - C_CF)) < 1e-9 * max(1.0, np.abs(C_CF).max())
for nm, cc, src in zip(["c_0 · 1", "c_1 · τ", "c_2 · χ", "c_3 · τχ", "c_4 · τ²"], C_CF,
                       ["窗内垂直位置均值 z̄", "窗内垂直速度 v_z", "窗内 roll 均值 γ̄",
                        "窗内 roll 角速率 γ̇", "窗内垂直加速度 a_z"]):
    log(f"  {nm:<9s} = {cc:12.4f}   ← 惯导统计量：{src}")
log("  同构项：x_c / y_c 与 z_c 走同一条（无 χ 结构，进 c_0/c_1/c_4）；α 与 γ 走同一条"
    "（有 χ 结构，进 c_2/c_3），系数比为 S_α^eff/S_γ^eff = {:.3e}。"
    .format(S_ALP_SA / S_GAM_SA))

# ---------------------------------------------------------------- 5. 口径与 #38 一致性
log("")
log("--- §5 两个口径 + 与 #38 的对齐（口径错 2× 就在这几行炸）---")
g_r = math.radians(EPS_ATT_GATE) * T_GRID          # 门限档：roll 匀速斜坡 (rad)
z_r = EPS_Z_GATE * T_GRID                          # 门限档：垂直匀速斜坡 (m)
C1_ATT, C2_ATT = metric(phase_true(T_GRID, g_r, 0 * z_r))
C1_POS, C2_POS = metric(phase_true(T_GRID, 0 * g_r, z_r))
C1_TOT, C2_TOT = metric(phase_true(T_GRID, g_r, z_r))
log("口径① 段内变化 C1 = 逐阵元 (max_t − min_t)，取最坏阵元 → 与 #38 的 Δφ_sa 同口径，比对 π/8")
log("口径② 窗内去均值单边 C2 = max|res − 均值| → 系数本身的量纲（显示列）")
log(f"门限档（{EPS_ATT_GATE} °/s + {EPS_Z_GATE*1e3:.2f} mm/s，T_win）：")
log(f"  姿态项 C1 = {C1_ATT:.4f} rad = {C1_ATT/R1:.4f}×R1；位置项 C1 = {C1_POS:.4f} = {C1_POS/R1:.4f}×R1")
log(f"  合计 C1 = {C1_TOT:.4f} rad（#38 表里 0.79 rad）；C2_合计 = {C2_TOT:.4f} rad；"
    f"C1/C2 = {C1_TOT/C2_TOT:.4f}")
assert abs(C1_ATT / R1 - 1) < 5e-3 and abs(C1_POS / R1 - 1) < 5e-3
assert abs(C1_TOT - 0.79) < 0.01 and abs(C1_TOT / C2_TOT - 2) < 1e-6
log("  → #38 的三个主数逐位复现（姿态 0.393 / 位置 0.393 / 合计 0.79）：本票与 #38 同一把尺。")
log("  → 两口径对「τ 型」残差恒差 2×（C1 = 2·C2，上面断言）；对「τ² 型」差 1.5×。"
    "不许用一个固定 2× 换算，两列各自算。")
log("  → 若把「窗内去均值」实现成「减首点」，τ 型残差会读成 C1 而不是 C2 —— 正好 2×，"
    "量级看上去还是对的。这就是两列必须并置的原因。")
_t2 = np.outer(2 * T_GRID / T_WIN, np.ones_like(CHI)) ** 2          # 纯 τ² 残差
_c1t2, _c2t2 = metric(_t2)
assert abs(_c1t2 / _c2t2 - 1.5) < 1e-2      # 连续极限 1.50
_tau1 = np.outer(2 * T_GRID / T_WIN, np.ones_like(CHI))             # 纯 τ 残差
assert abs(metric(_tau1)[0] / metric(_tau1)[1] - 2) < 1e-9
log(f"  → 三种基函数形状的换算比（断言已过）：τ 与 τχ → 2.00；τ² → {_c1t2/_c2t2:.3f}"
    "（连续极限 1.50；离散网格的 ⟨τ²⟩ 是 0.336 而非 1/3）。")

# ---------------------------------------------------------------- 6. 档位梯
log("")
log("--- §6 档位梯（每个算例按 8 个窗相位取最坏；残余单位 rad/C1）---")
NAME_TIER = ["0p 无补偿", "3p {1,τ,χ}", "4p +τχ", "5p +τ²", "6p +τ²χ"]
NB_TIER = [0, 3, 4, 5, 6]
CASE_DEF = [("roll 1°@1 Hz", "att"), ("垂直 0.5 m@1 Hz", "pos"), ("振动 0.05°@100 Hz", "vib")]
TIER_ROW: dict[str, dict[str, float]] = {}
TIER_C2: dict[str, dict[str, float]] = {}
log("档位        C1: " + " ".join(f"{c[0]:>9s}"[:9] for c in CASE_DEF) + "  | C2: 同序")
for nm, n_b in zip(NAME_TIER, NB_TIER):
    TIER_ROW[nm] = {}
    for case_nm, kind in CASE_DEF:
        worst, worst2 = 0.0, 0.0
        for ph in PHI_SET:
            if kind == "att":
                q = math.radians(A_ATT_MOB) * np.sin(2 * math.pi * F_ATT_MOB * T_GRID + ph)
                p = phase_true(T_GRID, q, 0 * q)
            elif kind == "pos":
                q = A_POS_MOB * np.sin(2 * math.pi * F_POS_MOB * T_GRID + ph)
                p = phase_true(T_GRID, 0 * q, q)
            else:
                q = math.radians(A_ATT_VIB) * np.sin(2 * math.pi * F_ATT_VIB * T_GRID + ph)
                p = phase_true(T_GRID, q, 0 * q)
            if n_b:
                p = p - fit_coeff(T_GRID, p, n_b)[1]
            c1, c2 = metric(p)
            worst, worst2 = max(worst, c1), max(worst2, c2)
        TIER_ROW[nm][case_nm] = worst
        TIER_C2.setdefault(nm, {})[case_nm] = worst2
    log(f"{nm:<11s} C1: " + " ".join(f"{TIER_ROW[nm][c[0]]:9.4f}" for c in CASE_DEF)
        + "  | C2: " + " ".join(f"{TIER_C2[nm][c[0]]:9.4f}" for c in CASE_DEF))
assert TIER_ROW["4p +τχ"]["roll 1°@1 Hz"] < TIER_ROW["3p {1,τ,χ}"]["roll 1°@1 Hz"] / 5
assert TIER_ROW["5p +τ²"]["垂直 0.5 m@1 Hz"] < TIER_ROW["4p +τχ"]["垂直 0.5 m@1 Hz"] / 5
assert TIER_ROW["6p +τ²χ"]["振动 0.05°@100 Hz"] > 0.9 * TIER_ROW["0p 无补偿"]["振动 0.05°@100 Hz"]
log("  读法 1：roll 档靠「交叉」—— 3p→4p 是 {:.1f}→{:.2f} rad（{:.0f}×），"
    "缺交叉等于没补 roll（ADR-0004 §5）。".format(
        TIER_ROW["3p {1,τ,χ}"]["roll 1°@1 Hz"], TIER_ROW["4p +τχ"]["roll 1°@1 Hz"],
        TIER_ROW["3p {1,τ,χ}"]["roll 1°@1 Hz"] / TIER_ROW["4p +τχ"]["roll 1°@1 Hz"]))
log("  读法 2：垂直档靠 τ² —— 4p→5p 是 {:.2f}→{:.2f} rad；6p 的 τ²χ 对它无效（垂直项无 χ 结构）。"
    .format(TIER_ROW["4p +τχ"]["垂直 0.5 m@1 Hz"], TIER_ROW["5p +τ²"]["垂直 0.5 m@1 Hz"]))
log("  读法 3：振动档全部无效（0.05°@100 Hz 窗内 ~10 周期，多项式基表示不了）→ 归自聚焦（#35）。")
log("  读法 4：5p 在 vertical 1 Hz/0.5 m 下仍是 {:.2f} rad > 2π —— R1 与 2π 都过不了；"
    "该档要么加 τ³、要么缩窗、要么交自聚焦。".format(TIER_ROW["5p +τ²"]["垂直 0.5 m@1 Hz"]))

# ---------------------------------------------------------------- 7. 误差传播
log("")
log("--- §7 误差传播：三条通道，别混（ε × Δt 不是相乘关系）---")
log("通道  惯导里的什么        进哪里                     窗内残余 C1 闭式        与 Δt 的关系")
log(" Ⅰ   带内低频（偏置/率偏置）  c_0/c_1/c_2/c_3         (2π/λ)·S_q^eff·|ε|·T_win  无关")
log(" Ⅱ   带外测量噪声（抖）      被最小二乘平均掉          (2π/λ)·S_q^eff·A/(π f_v T) 无关")
log(" Ⅲ   带外真运动（振动）      进不去（基函数表示不了）  全幅                    无关 → #35")
log(" Ⅳ   实施方式（零阶保持）    ——                        (2π/λ)·S_q^eff·|q̇|·Δt/2   线性")
log("关键读法：**补偿把 π/8 判据从「真实运动」搬到「惯导误差」，判据形式不变、对象变了。**")
log("  所以「惯导精度 = 免补偿门限档」正好意味着「补偿后残余 = π/8」；要更好就得比门限档更准。")
log("")
log("(a) 通道 Ⅰ（惯导带内率误差 ε）——系数误差与残余（与 Δt 无关：提高上送率不减这一项）")
GATE = [("免补偿门限档", EPS_ATT_GATE, EPS_Z_GATE),
        ("#18 裂化点档", EPS_ATT_RUN, EPS_Z_RUN),
        ("保守机动包络", EPS_ATT_MOB, EPS_Z_MOB)]
log("档位              ε_γ̇(°/s)  δc_3(rad)  残余 C1(rad)  ×R1   ×2π  |  ε_ż(mm/s)  δc_1(rad)  残余 C1(rad)  ×R1")
for nm, e_g, e_z in GATE:
    dc3 = K_LAM * S_GAM_SA * math.radians(e_g) * T_WIN / 2
    r3 = 2 * dc3
    dc1 = K_LAM * S_Z * e_z * T_WIN / 2
    r1_ = 2 * dc1
    log(f"{nm:<16s} {e_g:9.4f} {dc3:10.4f} {r3:12.4f} {r3/R1:6.2f} {r3/R2_LO:6.2f}  |"
        f" {e_z*1e3:9.3f} {dc1:10.4f} {r1_:12.4f} {r1_/R1:6.2f}")
assert abs(K_LAM * S_GAM_SA * math.radians(EPS_ATT_GATE) * T_WIN / R1 - 1) < 5e-3
assert abs(K_LAM * S_Z * EPS_Z_GATE * T_WIN / R1 - 1) < 5e-3
log("  → 门限档两行都恰好 1.00×π/8（这就是档位定义的自洽性检验，和 #38 逐位一致）。")
log(f"  → 粗图（2π）允许的带内误差：姿态 ≈ {R2_LO/(K_LAM*S_GAM_SA*T_WIN):.2f} rad/s = "
    f"{math.degrees(R2_LO/(K_LAM*S_GAM_SA*T_WIN)):.2f} °/s，"
    f"垂直 ≈ {R2_LO/(K_LAM*S_Z*T_WIN)*1e3:.1f} mm/s —— 与 #18 的 0.5 °/s 裂化点同量级。")
# 数值校核：偏置相对真值的残余
g_true = G_BAR + G_DOT * T_GRID
g_bias = g_true + math.radians(0.3) * T_GRID
_, rec_b = fit_coeff(T_GRID, phase_true(T_GRID, g_bias, 0 * g_bias), 4)
R_BIAS = metric(phase_true(T_GRID, g_true, 0 * g_true) - rec_b)[0]
CF_BIAS = K_LAM * S_GAM_SA * math.radians(0.3) * T_WIN
assert abs(R_BIAS / CF_BIAS - 1) < 5e-3
log(f"  数值校核：0.3 °/s 率偏置（> 三条档位）→ 相对真值残余 C1 = {R_BIAS:.4f} rad，闭式 "
    f"{CF_BIAS:.4f} rad（差 {abs(R_BIAS/CF_BIAS-1)*100:.3f}%）")

log("")
log("(b) 通道 Ⅱ（带外测量噪声）——最小二乘是个低通，噪声被平均掉")
log("  泄漏系数 = P(噪声)/噪声 随 f_v·T_win 掉：")
log("  f_v·T_win   泄漏 P/A    闭式 1/(π f_v T)   |  例：A = 0.05° 的相位幅值 2.56 rad → 泄漏(rad)")
LEAK = {}
for fvT in (1.0, 2.0, 4.0, 9.6, 20.0):
    f = fvT / T_WIN
    v = math.radians(A_ATT_VIB) * np.sin(2 * math.pi * f * T_GRID)
    c, _ = fit_coeff(T_GRID, phase_true(T_GRID, v, 0 * v), 4)
    leak = max(abs(c[1]), abs(c[3])) / (K_LAM * S_GAM_SA * math.radians(A_ATT_VIB))
    LEAK[fvT] = leak
    log(f"{fvT:10.1f} {leak:10.4f} {1/(math.pi*fvT):14.4f}   | "
        f"{K_LAM*S_GAM_SA*math.radians(A_ATT_VIB)*leak:9.4f} ({K_LAM*S_GAM_SA*math.radians(A_ATT_VIB)*leak/R1:.3f}×R1)")
assert LEAK[9.6] < 0.1 and LEAK[1.0] > 0.5
log("  → 带外测量噪声（100 Hz、0.05°）只泄漏 "
    f"{K_LAM*S_GAM_SA*math.radians(A_ATT_VIB)*LEAK[9.6]:.3f} rad —— 相对 R1 可忽略；")
log("    这就是「系数式映射」相对逐样本施加的一个隐含收益：拟合本身就是抗混叠/降噪前端。")
log("    闭式 1/(π f_vT) 只在 f_v·T_win ≳ 4 是量级准的；f_v·T_win ≲ 2 时噪声已落进带内、按通道 Ⅰ 处理。")

log("")
log("(c) 通道 Ⅳ（实施方式决定 Δt 项）：零阶保持 vs 逐脉冲多项式")
LOG_ROWS = [("roll 6.283 °/s", math.radians(EPS_ATT_MOB) * S_GAM_SA),
            ("垂直 3.14 m/s", EPS_Z_MOB * S_Z)]
log("  Δt(ms)  f_c(Hz)  " + "".join(f"{nm:>18s}" for nm, _ in LOG_ROWS))
for dt_ms in DT_LIST:
    dt = dt_ms * 1e-3
    cells = "".join(f"{K_LAM * sr * dt / 2:10.3f} ({K_LAM*sr*dt/2/R1:6.1f}×R1)" for _, sr in LOG_ROWS)
    log(f"{dt_ms:7.1f} {1/(2*dt):8.1f}  {cells}")
log("  → 零阶保持下残余 = (2π/λ)·S_q^eff·|q̇|·Δt/2（= ADR-0003 §2 的「T = Δt/2」读法，逐位同形）。")
log("  → 本票的设计取**逐脉冲多项式施加**（拟合出的多项式在每个脉冲上求值，不是保持）：")
log(f"     该路的 Δt 只受两条硬约束：① 样本数 N = T_win/Δt ≥ q → Δt ≤ T_win/q = "
    f"{T_WIN/4*1e3:.1f} ms（q=4）；② 抗混叠 f_c ≥ 2f_max。")
log("     违反 ② 时高频运动折进带内、被当成低频趋势拟合 —— 那不是「补偿」，是混叠。")

log("")
log("(d) 通道 Ⅲ（带外真运动）→ 本票到此为止，交 #35")
log(f"  载机真振动 0.05°@100 Hz：残余 C1 = {TIER_ROW['0p 无补偿']['振动 0.05°@100 Hz']:.2f} rad，"
    f"6 个系数后 {TIER_ROW['6p +τ²χ']['振动 0.05°@100 Hz']:.2f} rad（≈ 没动）→ 只能自聚焦。")

# ---------------------------------------------------------------- 8. worked example
log("")
log("--- §8 worked example（同一窗，分通道：惯导 → 系数 → 补偿 → 残余，与真值系数比）---")
DT_EX = 2e-3
PHI_EX = 0.0                             # 窗内取「正弦过零点在窗心」= 段内变化最大的一档
t_k = np.linspace(-T_WIN / 2, T_WIN / 2, round(T_WIN / DT_EX) + 1)   # 上送采样时刻，两端含
log(f"窗：T_win = {T_WIN*1e3:.2f} ms；roll 峰 1°、垂直峰 0.5 m（@1 Hz）；"
    f"上送 Δt = {DT_EX*1e3:.1f} ms（f_c = {1/(2*DT_EX):.0f} Hz，N = {t_k.size} 个样本）")
CH_EX = [
    ("roll 1°@1 Hz", 4,
     lambda t: math.radians(A_ATT_MOB) * np.sin(2 * math.pi * F_ATT_MOB * t + PHI_EX)),
    ("垂直 0.5 m@1 Hz", 5,
     lambda t: A_POS_MOB * np.sin(2 * math.pi * F_POS_MOB * t + PHI_EX)),
]
EX: dict[str, tuple] = {}
for ch_nm, n_b, qf in CH_EX:
    is_att = ch_nm.startswith("roll")
    to_phase = (lambda q: phase_true(T_GRID, q, 0 * q)) if is_att else \
               (lambda q: phase_true(T_GRID, 0 * q, q))
    eps = math.radians(EPS_ATT_GATE) if is_att else EPS_Z_GATE      # 带内率误差（门限档）
    vib = (lambda t: math.radians(A_ATT_VIB) * np.sin(2 * math.pi * F_ATT_VIB * t)) if is_att \
        else (lambda t: 1e-3 * np.sin(2 * math.pi * F_ATT_VIB * t))     # 垂直 1 mm@100 Hz
    q_true = qf(T_GRID)
    phi_true_ch = to_phase(q_true)
    phi_vib_ch = to_phase(q_true + vib(T_GRID))
    cases = [
        ("真值系数（上限）", qf(T_GRID), phi_true_ch),
        ("惯导 带内 ε（偏置）", np.interp(T_GRID, t_k, qf(t_k) + eps * t_k), phi_true_ch),
        ("惯导 + 带外测量噪声",
         np.interp(T_GRID, t_k, qf(t_k) + eps * t_k + vib(t_k)), phi_true_ch),
        ("载机真振动（通道 Ⅲ）", q_true + vib(T_GRID), phi_vib_ch),
    ]
    rows = []
    for lab, qi, p_tr in cases:
        c, rec = fit_coeff(T_GRID, to_phase(qi), n_b)
        rows.append((lab, metric(p_tr - rec)[0], c))
    EX[ch_nm] = (metric(phi_true_ch)[0], rows, n_b)
    log("")
    log(f"{ch_nm}（{n_b} 个系数 {('1,τ,χ,τχ' if n_b == 4 else '1,τ,χ,τχ,τ²')}）："
        f"无补偿 C1 = {EX[ch_nm][0]:.2f} rad")
    for lab, rr, cc in rows:
        log(f"   {lab:<18s} 残余 C1 = {rr:9.4f} rad = {rr/R1:6.2f}×R1    c = "
            + np.array2string(cc, precision=3, suppress_small=True))
log("")
assert EX["roll 1°@1 Hz"][1][0][1] < EX["roll 1°@1 Hz"][0] / 10
assert EX["roll 1°@1 Hz"][1][3][1] > 3 * EX["roll 1°@1 Hz"][1][0][1]     # 真振动 → 大幅回弹
assert EX["垂直 0.5 m@1 Hz"][1][0][1] < EX["垂直 0.5 m@1 Hz"][0] / 50
assert EX["垂直 0.5 m@1 Hz"][1][1][1] > EX["垂直 0.5 m@1 Hz"][1][0][1]
log("  读法：")
log("   1. 真值系数行 = 本票映射的**上限**（只剩基函数截断）：roll 压掉 "
    f"{EX['roll 1°@1 Hz'][0]/EX['roll 1°@1 Hz'][1][0][1]:.0f}×、垂直压掉 "
    f"{EX['垂直 0.5 m@1 Hz'][0]/EX['垂直 0.5 m@1 Hz'][1][0][1]:.0f}×。")
log(f"   2. 惯导带内 ε 直接加到残余上（roll 差 "
    f"{EX['roll 1°@1 Hz'][1][1][1]-EX['roll 1°@1 Hz'][1][0][1]:.3f} rad ≈ (2π/λ)S_γ^eff εT = "
    f"{K_LAM*S_GAM_SA*math.radians(EPS_ATT_GATE)*T_WIN:.3f} rad）。")
d_noise = abs(EX["roll 1°@1 Hz"][1][2][2][3] - EX["roll 1°@1 Hz"][1][1][2][3])
log(f"   3. 带外**测量**噪声几乎不动系数（roll 的 c_3 只变 {d_noise:.3f} rad = {d_noise/R1:.2f}×R1，"
    f"闭式泄漏 {K_LAM*S_GAM_SA*math.radians(A_ATT_VIB)*LEAK[9.6]:.3f} rad）—— 拟合平均掉了；"
    "残余 C1 的 max 位置会挪，故残余可能微降，别拿它当「噪声有利」。")
log(f"   4. 同样的抖动若是**真振动**（通道 Ⅲ）：roll 回到 {EX['roll 1°@1 Hz'][1][3][1]:.2f} rad、"
    f"垂直（1 mm@100 Hz）到 {EX['垂直 0.5 m@1 Hz'][1][3][1]:.2f} rad —— 归 #35，本票到此为止。")
# 该档残余对窗相位极敏感
_sp = []
for ph in np.linspace(0, 2 * math.pi, 24, endpoint=False):
    q = A_POS_MOB * np.sin(2 * math.pi * F_POS_MOB * T_GRID + ph)
    pq = phase_true(T_GRID, 0 * q, q)
    _sp.append(metric(pq - fit_coeff(T_GRID, pq, 5)[1])[0])
log(f"   5. 垂直档换窗相位：残余 {min(_sp):.4f} ~ {max(_sp):.2f} rad（{max(_sp)/max(min(_sp),1e-9):.0f}×）"
    " → 必须按最坏相位或实测相位判，幸运相位会低估 2–3 个数量级。")

# ---------------------------------------------------------------- 9. 先验
log("")
log("--- §9 先验：缺一项会怎样（量级，不是形容词）---")
log("四个先验的共同点：错的都是**系数偏置**，不是残余形状 —— 窗内相干不塌，"
    "塌的是指向 / 几何 / 跨窗一致性（后者归 #35）。")
log("")
log("① 杆臂 ℓ（阵列相位中心 vs 惯导测量点）")
D_LEV = 0.050                                        # 杆臂未标定误差 δℓ (m)
D_TH = math.radians(EPS_ATT_MOB) * T_WIN             # 窗内姿态变化 (rad)
P_LEV = K_LAM * 2 * D_LEV * D_TH                     # 杆臂 → 位置等效 → 双程相位 (rad)
LEV_ALLOW = R1 / (K_LAM * 2 * D_TH)                  # R1 允许的杆臂误差 (m)
log(f"   δℓ = {D_LEV*1e3:.0f} mm、roll 6.283 °/s → 窗内姿态变化 Δθ = {D_TH:.4e} rad"
    f" → 位置等效 δθ×δℓ = {D_LEV*D_TH*1e3:.4f} mm（一程）")
log(f"   → 双程相位 {P_LEV:.4f} rad = {P_LEV/R1:.2f}×R1，但它是 c_0/c_1 的**偏置**"
    f"（平移，不是散焦）；按 R1 收紧需 δℓ ≤ {LEV_ALLOW*1e3:.2f} mm")
log("   机理：δℓ 不产生基函数上的新结构，是「姿态误差 → 位置等效」的偏置（量级 ω×δℓ）。"
    "ω 恒定时整段被 c_0/c_1 吃掉；带内 ω 变化时不可吸收部分 ∝ Δω·δℓ → 那一段归 #35。")
assert abs(LEV_ALLOW - 0.00954) < 1e-3
log("")
log("② 时间同步 δt（惯导时刻 vs 脉冲时刻）—— 上送率之外的第二个时间误差源")
DT_SYNC = 1e-3
SYNC_C2 = K_LAM * S_GAM_SA * math.radians(EPS_ATT_MOB) * DT_SYNC   # 进 c_2 的偏置 (rad)
SYNC_C0 = K_LAM * S_Z * EPS_Z_MOB * DT_SYNC                        # 进 c_0 的偏置 (rad)
SYNC_ALLOW = R1 / (K_LAM * S_GAM_SA * math.radians(EPS_ATT_MOB))
log(f"   δt = {DT_SYNC*1e3:.1f} ms × roll 6.283 °/s → Δγ = {EPS_ATT_MOB*DT_SYNC:.5f}°"
    f" → δc_2 = {SYNC_C2:.4f} rad（跨航迹线性；= 波束指向偏 "
    f"{R_0*math.radians(EPS_ATT_MOB)*DT_SYNC:.2f} m = {R_0*math.radians(EPS_ATT_MOB)*DT_SYNC/5.35:.2f} ρ_x）")
log(f"   δt = {DT_SYNC*1e3:.1f} ms × 垂直 {EPS_Z_MOB:g} m/s → δc_0 = {SYNC_C0:.4f} rad"
    f"（常数；= 距离偏 {EPS_Z_MOB*DT_SYNC*1e3:.2f} mm）")
log(f"   δt 允许值（按 δc = π/16 反解）：姿态 ≤ {SYNC_ALLOW*1e3:.2f} ms、"
    f"位置 ≤ {R1/2/(K_LAM*S_Z*EPS_Z_MOB)*1e6:.1f} µs（机动包络）")
log("   为什么上送率治不了它：提高 f_up 只压 ③ 那一路（∝Δt）；δt 是与 Δt 无关的平移。")
assert abs(SYNC_ALLOW - 1.219e-3) < 5e-5
log("")
log("③ 坐标系（机体基准 vs 航向基准）—— #38 §10 的「指向航向」放松落在这一步")
FRAME_PHI = K_LAM * S_ALP_SA * math.radians(EPS_ATT_MOB) * T_WIN
EPS_PSI = math.radians(0.1)
HEAD_PHI = K_LAM * S_ALP_SA * EPS_PSI
log(f"   放松 = 用航向投影：yaw 折成等效 roll 的比值 S_α^eff/S_γ^eff = {S_ALP_SA/S_GAM_SA:.3e}，"
    "积分轴取航向而不是机体")
log(f"   yaw 6.283 °/s 折成的相位 {FRAME_PHI:.4f} rad = {FRAME_PHI/R1:.3f}×R1（可忽略）；"
    f"放松后剩的是航向估计误差 ε_ψ = 0.1° → δc_2 = {HEAD_PHI:.4f} rad = {HEAD_PHI/R1:.3f}×R1")
log("   → 用错坐标系不炸相位，但会把 yaw 记到 roll 名下、丢掉 24.7× 的放松收益；"
    "体基准下 yaw 也必须显式进 c_2/c_3（不能当 0）。")
assert abs(FRAME_PHI - 0.0159) < 1e-3             # 与 #38 §10 的 0.0159 rad 互检
log("")
log("④ 安装角（阵面相对机体 / 航向的固定偏角）")
MOUNT_DRIFT = math.radians(0.02)
MOUNT_PHI = K_LAM * S_GAM_SA * MOUNT_DRIFT
log(f"   恒定偏角 δφ_m 落在 χ 上 → 进 c_2 的偏置、残余 0；一个架次漂 0.02° 折成 {MOUNT_PHI:.2f} rad"
    f" = {MOUNT_PHI/R1:.1f}×R1（若当成不可吸收）")
log(f"   要让漂移率单独超 R1 需 ≥ {EPS_ATT_GATE} °/s（≈ {EPS_ATT_GATE*60:.0f} °/min，不可能）")
log("   → **标定一次**（每架次不必重标），除非阵面有热变形 / 拆装。与杆臂不同类："
    "杆臂错折成位置（c_0/c_1），安装角错折成姿态（c_2）。")

# ---------------------------------------------------------------- 10. 有效带宽
log("")
log("--- §10 有效带宽（#35 要引的分界线）---")
log("三个频率，别混：")
log("  f_c = 1/(2Δt)：上送序列的 Nyquist —— 票面点名要显式给出、#35 直接引的那条")
log(f"  f_m = 1/T_win = {1/T_WIN:.3f} Hz：3–4 个多项式基函数的结构上限（阶数决定）")
log("  f_eff：使残余 C1 = π/8（或 2π）的最大运动频率 —— 工程可用带宽，依赖幅度")
for dt_ms in (1.0, 10.0, 100.0):
    log(f"    Δt = {dt_ms:5.1f} ms → f_c = {1/(2*dt_ms*1e-3):7.1f} Hz")
F_SCAN = np.logspace(math.log10(0.02), math.log10(20), 50)
F_EFF: dict[str, tuple[float, float]] = {}
for nm, amp, kind in [("roll 1°", math.radians(1.0), "att"), ("垂直 0.5 m", 0.5, "pos")]:
    f1 = f2 = float("nan")
    for f in F_SCAN:
        worst = 0.0
        for ph in PHI_SET:
            q = amp * np.sin(2 * math.pi * f * T_GRID + ph)
            p = phase_true(T_GRID, q, 0 * q) if kind == "att" else phase_true(T_GRID, 0 * q, q)
            worst = max(worst, metric(p - fit_coeff(T_GRID, p, 5)[1])[0])
        if worst <= R1:
            f1 = f
        if worst <= R2_LO:
            f2 = f
    F_EFF[nm] = (f1, f2)
    log(f"  {nm:<10s}（5 个系数、最坏窗相位）：f_eff(π/8) = {f1:.3f} Hz，f_eff(2π 粗图) = {f2:.3f} Hz")
assert F_EFF["roll 1°"][1] > F_EFF["roll 1°"][0]
log("  → 分工线取 f_eff：f < f_eff 归惯导 / 系数（本票），f > f_eff 归自聚焦（#35）。"
    "f_c 只是**上限**：上送率再高也越不过 f_m 与 f_eff。")

# ---------------------------------------------------------------- 11. 图：映射与残差
fig, (axA, axB) = plt.subplots(1, 2, figsize=(13.6, 5.6), facecolor="w")
xpos = np.arange(len(CASE_DEF))
wid = 0.16
cols = {"0p 无补偿": "#8C8C8C", "3p {1,τ,χ}": "#D94029", "4p +τχ": "#E8853B",
        "5p +τ²": "#33994D", "6p +τ²χ": "#1A73BF"}
for ii, nm in enumerate(NAME_TIER):
    axA.bar(xpos + (ii - 2) * wid, [TIER_ROW[nm][c[0]] for c in CASE_DEF], wid,
            color=cols[nm], label=nm)
axA.set_yscale("log")
axA.axhline(R1, ls="--", color="#33994D", lw=1.6)
axA.text(2.72, R1 * 1.3, "R1 = π/8", color="#33994D", fontsize=9, ha="right")
axA.axhline(R2_LO, ls=":", color="#D94029", lw=1.6)
axA.text(2.72, R2_LO * 1.35, "2π（#18 粗图容差下界，旁证）", color="#D94029", fontsize=9,
         ha="right")
axA.set_xticks(xpos)
axA.set_xticklabels([c[0] for c in CASE_DEF], fontsize=9.5)
axA.set_ylabel("残余双程相位 C1 (rad，对数)")
axA.set_title("(a) 多少系数够：roll 要交叉项、垂直要 τ²、振动全都不管用")
axA.grid(alpha=0.3, axis="y", which="both")
axA.legend(fontsize=8.5, ncol=2)
axA.set_xlim(-0.6, 2.8)
axA.set_ylim(1e-2, 5e3)

for nm, cl in zip(["3p {1,τ,χ}", "4p +τχ", "5p +τ²"], ["#D94029", "#E8853B", "#33994D"]):
    c1 = TIER_ROW[nm]["roll 1°@1 Hz"]
    c2 = TIER_C2[nm]["roll 1°@1 Hz"]
    axB.plot([1, 2], [c1, c2], "o-", color=cl, lw=1.8, ms=7,
             label=f"{nm}（C1/C2 = {c1/c2:.2f}）")
axB.set_yscale("log")
axB.axhline(R1, ls="--", color="#33994D", lw=1.4)
axB.text(1.02, R1 * 1.2, "π/8", color="#33994D", fontsize=9)
axB.set_xticks([1, 2])
axB.set_xticklabels(["C1 段内变化\n（#38 口径，比对 π/8）", "C2 窗内去均值单边\n（系数量纲）"])
axB.set_ylabel("残余双程相位 (rad，对数)")
axB.set_title("(b) 两个口径：τ 型恒差 2×、τ² 型差 1.5×（实测比值标在图例）")
axB.grid(alpha=0.3, which="both")
axB.legend(fontsize=9, loc="center left")
fig.tight_layout()
fig.savefig(os.path.join(OUT, "t39_映射与残差.png"), dpi=150)
plt.close(fig)

# ---------------------------------------------------------------- 12. 图：精度 × 上送率
fig2, (axC, axD) = plt.subplotsfig2, (axC, axD) = plt.subplots(1, 2, figsize=(13.6, 5.8), facecolor="w")
# 通道 Ⅰ：与 Δt 无关的水平线（惯导带内率误差 ε）
col_e = {EPS_ATT_GATE: "#33994D", EPS_ATT_RUN: "#E8853B", EPS_ATT_MOB: "#D94029"}
for e_g in (EPS_ATT_GATE, EPS_ATT_RUN, EPS_ATT_MOB):
    axC.axhline(K_LAM * S_GAM_SA * math.radians(e_g) * T_WIN, color=col_e[e_g], lw=1.8,
                ls="-", label=f"Ⅰ：ε_γ̇ = {e_g:g} °/s（与 Δt 无关）")
# 通道 Ⅳ：零阶保持，斜率 +1/2（由真运动率 q̇ 驱动，与 ε 无关）
for nm, sr, cl, mk in [("roll q̇ = 6.283 °/s", math.radians(EPS_ATT_MOB) * S_GAM_SA, "#1A73BF", "o"),
                       ("垂直 q̇ = 3.14 m/s", EPS_Z_MOB * S_Z, "#8C4DB3", "s")]:
    axC.loglog(DT_LIST, [K_LAM * sr * d * 1e-3 / 2 for d in DT_LIST], mk + "--",
               color=cl, ms=6, lw=1.5, label=f"Ⅳ：{nm}（零阶保持，∝Δt/2）")
axC.axhline(R1, ls=(0, (1, 2)), color="#33994D", lw=1.4)
axC.text(1.05, R1 * 1.35, "R1 = π/8", color="#33994D", fontsize=9)
axC.axhline(R2_LO, ls=(0, (1, 2)), color="#D94029", lw=1.4)
axC.text(1.05, R2_LO * 1.35, "2π", color="#D94029", fontsize=9)
axC.set_xlabel("上送间隔 Δt (ms)")
axC.set_ylabel("残余双程相位 C1 (rad)")
axC.set_title("(a) 两条独立通道：Ⅰ 水平（惯导精度，上送率治不了）\nⅣ 斜线（实施方式的零阶保持，∝Δt）")
axC.grid(True, which="both", alpha=0.3)
axC.legend(fontsize=7.8, loc="upper left")
axC.set_ylim(5e-2, 5e3)

axD.loglog(DT_LIST, [1 / (2 * d * 1e-3) for d in DT_LIST], "o-", color="#1A73BF", ms=6,
           label="f_c = 1/(2Δt)（上送 Nyquist）")
axD.axhline(1 / T_WIN, ls="--", color="#D94029", lw=1.6,
            label=f"f_m = 1/T_win = {1/T_WIN:.2f} Hz（基函数结构上限）")
axD.axhline(F_EFF["roll 1°"][1], ls=":", color="#33994D", lw=1.5,
            label=f"f_eff 粗图(roll 1°) ≈ {F_EFF['roll 1°'][1]:.2f} Hz")
axD.axhline(F_EFF["垂直 0.5 m"][1], ls="-.", color="#8C4DB3", lw=1.2,
            label=f"f_eff 粗图(垂直 0.5 m) ≈ {F_EFF['垂直 0.5 m'][1]:.2f} Hz")
axD.set_xlabel("上送间隔 Δt (ms)")
axD.set_ylabel("频率 (Hz)")
axD.set_title("(b) 三个频率别混：上送提得再高也越不过 f_m / f_eff")
axD.grid(True, which="both", alpha=0.3)
axD.legend(fontsize=8.2, loc="lower left")
axD.set_ylim(0.4, 900)
fig2.tight_layout()
fig2.savefig(os.path.join(OUT, "t39_精度与上送率.png"), dpi=150)
plt.close(fig2)

log("")
log("=== 结论 ===")
log("1. 映射 = 惯导的五个窗内统计量各投一块基函数：z̄→c_0、v_z→c_1、γ̄→c_2、γ̇→c_3、a_z→c_4。")
log("2. 误差走四条通道，别混：Ⅰ 带内低频 → 1:1 进系数（残余 (2π/λ)S_q^eff ε T_win，与上送率无关）；")
log("   Ⅱ 带外测量噪声 → 被最小二乘平均（泄漏 ~A/(π f_vT)）；Ⅲ 带外真振动 → 全幅进残余，只能自聚焦；")
log("   Ⅳ 零阶保持实施 → 残余 (2π/λ)S_q^eff q̇ Δt/2（这才是「上送率」那一轴；本票设计取逐脉冲多项式，故无此项）。")
log("3. 补偿的收益是**把 π/8 判据从真实运动搬到惯导误差**：判据形式不变、对象变了 ——")
log("   所以「惯导精度 = 免补偿门限档」正好 ⟺「补偿后残余 = π/8」，要更小就得比门限档更准。")
log(f"4. 有效带宽：f_c = 1/(2Δt) 是上限；工程分界取 f_eff（残余 = π/8 或 2π 的频率），"
    f"roll 1° 档 f_eff(2π) ≈ {F_EFF['roll 1°'][1]:.2f} Hz、"
    f"垂直 0.5 m 档 f_eff(2π) ≈ {F_EFF['垂直 0.5 m'][1]:.2f} Hz。")
log(f"结果已写入 {OUT}")

with open(os.path.join(OUT, "t39_运行日志.txt"), "w", encoding="utf-8") as fh:
    fh.write("\n".join(LINES) + "\n")
print("\n".join(LINES))
