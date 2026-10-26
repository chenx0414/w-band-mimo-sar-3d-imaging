#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""#35 闭环框架：惯导精度 → W 波段波束指向 → 补偿后残留 → 散焦 → 还差多少精度。

本文件是 #35 的**权威运行**（不是镜像）。为什么是 Python 而不是 `.m`：
本机（macOS）没有 MATLAB / Octave，而票面**不允许**用相位近似顶替成像级读数。
本文件因此**真的跑成像链**：把 #39 的残余相位面 `exp(1j*φ_res)` 注入 #34 的机上粗图链
（逐脉冲加窗滑动求和 + 跨航迹导向），读复相关 / 峰值偏移 / 主瓣增宽。
成像链与 `src/proto_t34_point_targets.m` 同构，并在 §2 用 #34 的**实跑读数**做校验
（峰值 `(-5.00, 2.50) m`、`-3 dB` 宽 `x=7.67 / y=2.55 m`）—— 校验不过就不许往下判。

四段与判据（票面骨架，本文件逐段给读数）：
    ① 惯导精度 / 上送率  → 带内 / 带外误差分量            判据：落进哪一档
    ② 补偿量（#39 闭式） → 系数误差 δc (rad)               判据：与 π/8 比
    ③ 残留（δc + 未建模）→ 残余双程相位 C1 (rad)            判据：与 π/8（粗）/ 2π（粗图不裂）比
    ④ 散焦             → 复相关 / 主瓣增宽 / 峰值偏移       判据：#34 粗图口径 corr ≥ 0.5

用法：
    python3 tools/t35_closed_loop_imaging.py
产物：
    output/simulation_output_matlab_v4/t35_运行日志.txt
    output/simulation_output_matlab_v4/t35_系统模型.png
    output/simulation_output_matlab_v4/t35_闭环四段.png
    output/simulation_output_matlab_v4/t35_相关与残差.png
    output/simulation_output_matlab_v4/t35_粗图四例.png
    output/simulation_output_matlab_v4/t35_带宽与上送率.png

MATLAB 侧复跑（不需要新脚本）：`src/proto_t34_point_targets.m` 的 `chain_1d` 之前对回波乘一行
    S = S .* exp(1i*phi_res);      % phi_res 同本文件 §2 的 φ_res(n, v)
其余不动；`coarse_az` / 导向 / 指标函数原样复用。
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


def log(msg: str = "") -> None:
    LINES.append(msg.rstrip("\n"))


import atexit as _atexit  # noqa: E402


def _dump_log() -> None:
    """断言未过时也要留下日志（否则只剩 traceback，看不到前面跑出的读数）。"""
    with open(os.path.join(OUT, "t35_运行日志.txt"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(LINES) + "\n")


_atexit.register(_dump_log)


# ================================================================ 1. 参数（#34 / #39 同源）
C_0 = 299792458.0                  # 真空光速 (m/s)
F_C = 93.6e9                       # 载频 (Hz)
LAM = C_0 / F_C                    # 波长 (m) = 3.2029 mm
K_LAM = 2 * math.pi / LAM          # 双程相位前因子 2π/λ (rad/m) = 1961.711
V_A = 41.6666667                   # 平台沿航迹速度 (m/s)
H_P = 5000.0                       # 平台高度，z 向下为正 (m)
F_PRF = 66e3                       # 本机 PRF (Hz)
N_SLOT = 24                        # 每快照发射脉冲数
F_SNAP = F_PRF / N_SLOT            # 快照率 (Hz) = 2750
DY_SNAP = 0.015625                 # 快照沿航迹间距 (m)
THETA_AZ = LAM * F_SNAP / (2 * V_A)   # 方位波束宽度 (rad)
D_AZ = 0.886 * LAM / THETA_AZ      # 方位口径 (m)
L_ILLUM = 2 * H_P * math.tan(THETA_AZ / 2)   # 照射区长度 (m) = 528.97
N_ILLUM = 2 * int(math.floor(L_ILLUM / DY_SNAP / 2)) + 1   # 驻留快照数 = 33855
R_REF = H_P                        # 成像参考斜距 = 场景中心 (m)
X_T, Y_T, Z_T = -5.0, 2.5, H_P - 3.0   # 目标坐标 (m)，AMCS
R_0 = math.hypot(X_T, Z_T)         # 最近斜距 (m)
L_E = math.sqrt(R_0 * LAM)         # 非聚焦孔径 L_e = √(R₀λ) (m) = 4.0006
W_K = L_E                          # 机上求和窗长 W = L_e (m)
T_WIN = W_K / V_A                  # 相干窗时长 (s) = 96.0 ms
S_GAM = 1.4975                     # S_γ^eff = L_v（roll 偏离均值最坏投影，m/rad）
S_Z = 2.00                         # S_z^eff（垂直位置，m/m）
S_X, S_Y = 2.58e-3, 1.02e-3        # S_x^eff / S_y^eff（水平位置，m/m）
S_ALP = 7.7e-4                     # S_α^eff（yaw，m/rad）

R1 = math.pi / 8                   # 粗图/细图共用的「可忽略」档：双程相位 π/8 (rad)
R2_LO = 2 * math.pi                # 粗图「不裂」档下界（#18 实测 2π–3π）
R2_HI = 3 * math.pi                # 粗图「不裂」档上界
R3 = math.pi / 2                   # 细图「-3 dB 增宽 ≤10%」档 (rad)
CORR_05 = 0.5                      # #34 粗图口径：复相关门限

# [待实测 #36] 惯导档位三行是**账本口径**（ADR-0003 §3 / ADR-0010 §2），不是器件手册值：
#   载机惯导选型与飞机自测参数到位后，把下面三行换成实测行，先验版保留作对照。
EPS_ATT_GATE = 0.080               # 惯导档位①：免补偿门限档 (°/s)
EPS_Z_GATE = 1.04e-3               # 惯导档位①：垂直 (m/s)
EPS_ATT_RUN = 0.50                 # 惯导档位②：#18 粗图裂化点 (°/s)
EPS_Z_RUN = S_GAM * math.radians(EPS_ATT_RUN) / S_Z   # 同缠绕量的垂直率 (m/s)
EPS_ATT_MOB = 6.283185307179586    # 惯导档位③：保守机动包络 (°/s)
EPS_Z_MOB = 3.141592653589793      # 同上，垂直 (m/s)

# [待实测 #36] 运动包络四行 = 飞机先验模型（ADR-0003 §4），不是任一机型的实测姿态谱：
#   主任把 6.283 °/s 判给**无人机**（纪要 16:55–17:15）；本项目载机「难度高于大飞机」（26:09–26:19）但无数；
#   大飞机「惯性大、变化慢」（23:22–23:54）是待实测的**推论**，不进本文件的计算，只进 §4.1 的反推条件。
A_ATT_MOB, F_ATT_MOB = 1.0, 1.0        # 运动包络①：刚体机动 1° @ 1 Hz
A_ATT_VIB, F_ATT_VIB = 0.05, 100.0     # 运动包络②：结构振动 0.05° @ 100 Hz
A_POS_MOB, F_POS_MOB = 0.5, 1.0        # 运动包络③：位置机动 0.5 m @ 1 Hz
A_POS_VIB, F_POS_VIB = 1e-3, 100.0     # 运动包络④：位置抖动 1 mm @ 100 Hz

DEG = math.pi / 180.0              # 度 → 弧度

# ---- 阵列（576 VPC，与 #34 同构）：x_v = (x_tx + x_rx)/2
D_RX = 0.060                                    # 接收阵元间距 (m)
X_RX = np.arange(24) * D_RX                     # 24 个接收阵元位置 (m)
X_TX = np.array([-0.115, -0.100, -0.085, -0.070, -0.050, -0.035, -0.020, -0.005,
                 0.015, 0.030, 0.045, 0.060, 1.325, 1.340, 1.355, 1.370,
                 1.390, 1.405, 1.420, 1.435, 1.455, 1.470, 1.485, 1.500])   # 24 个发射阵元位置 (m)
X_V = ((X_TX[:, None] + X_RX[None, :]) / 2.0).flatten(order="F")          # 576 VPC 位置 (m)
L_V = X_V.max() - X_V.min()                     # VPC 跨度 (m) = 1.4975，即 S_γ^eff
W_X = 0.5 - 0.5 * np.cos(2 * math.pi * (X_V - X_V.min()) / L_V)           # 跨航迹 Hann 权重
CHI = 2 * (X_V - X_V.mean()) / L_V              # 归一化跨航迹坐标 ∈ [-1,1]

# ---- 快照 / 窗
Y_AP = Y_T + (np.arange(N_ILLUM) - (N_ILLUM - 1) / 2) * DY_SNAP            # 驻留快照沿航迹位置 (m)
T_ABS = (Y_AP - Y_T) / V_A                      # 慢时间，目标零多普勒处 t=0 (s)
N_WIN = 2 * round(W_K / 2 / DY_SNAP) + 1        # 机上求和窗点数 = 257
HALF = (N_WIN - 1) // 2                         # 半窗 = 128
N_STP = round((W_K / 4) / DY_SNAP)              # 抽取步长点数 = 64（Δ = 1 m）
KK = np.arange(HALF, N_ILLUM - HALF, N_STP)     # 下传点序号（窗中心，0-based）
N_DL = len(KK)                                  # 下传点数 = 525
Y_C = Y_AP[KK]                                  # 下传点沿航迹位置 (m)
W_HANN = 0.5 - 0.5 * np.cos(2 * math.pi * np.arange(N_WIN) / (N_WIN - 1))  # 窗函数
W_HANN = W_HANN / W_HANN.sum()                  # 归一化（和 = 1）
TAU = np.arange(-HALF, HALF + 1) / HALF         # 窗内归一化时间 ∈ [-1,1]
IDX = KK[:, None] + np.arange(-HALF, HALF + 1)[None, :]   # (525,257) 每个窗的快照序号
T_WIN_MAT = T_ABS[IDX]                          # (525,257) 窗内绝对慢时间 (s)

X_G = np.arange(-40.0, 40.0 + 1e-9, 0.5)        # 粗图跨航迹网格 (m)
Y_G = np.arange(-12.0, 12.0 + 1e-9, 0.25)       # 粗图方位网格 (m)
CELL_X, CELL_Y = LAM * R_0 / (2 * L_V), 0.3635 * W_K   # 粗分辨单元（名义）：跨航迹 / 方位 (m)


def log_kv(name: str, value, unit: str = "", fmt: str = "{:.4f}") -> None:
    log(f"  {name:<34s} {fmt.format(value):>12s} {unit}")


log("=" * 84)
log("#35 闭环：惯导精度 → W 波段波束指向 → 残余 → 散焦 → 还差多少精度")
log("执行：Python镜像 · macOS · tools/t35_closed_loop_imaging.py（成像级粗图链，#34 读数校验 <1%）")
log("=" * 84)
log("\n--- §1 参数（#34 / #39 同源；W 波段只作公共换算）---")
log_kv("λ_W = c/f_c", LAM * 1e3, "mm")
log_kv("2π/λ_W", K_LAM, "rad/m")
log_kv("R_0 = √(x_t²+z_t²)", R_0, "m")
log_kv("L_e = √(R₀λ) = W", L_E, "m")
log_kv("T_win = W/v_a", T_WIN * 1e3, "ms")
log_kv("N_win / Δ / 下传点数", N_WIN, f"点 / {W_K/4:.3f} m / {N_DL} 点")
L_DWELL = 528.97                   # 整段驻留（冻结常量；快照网格 33855×0.015625 与之相差 1e-2 m 级）
log(f"  {'快照数 / 驻留 / 时长':<34s} {N_ILLUM:>12d} 个 / {L_DWELL:.2f} m / "
    f"{L_DWELL/V_A:.2f} s")
log_kv("L_v = S_γ^eff", L_V, "m")
log_kv("S_z / S_x / S_y", S_Z, f"/ {S_X:.2e} / {S_Y:.2e}")
log_kv("π/8 / 2π / π/2", R1, f"/ {R2_LO:.4f} / {R3:.4f} rad")
log(f"  粗分辨单元（名义）：跨航迹 λR/(2L_v) = {CELL_X:.3f} m，方位 0.3635W = {CELL_Y:.3f} m")

# ================================================================ 2. 成像链（#34 同构）
# 回波（点目标、距离压缩复幅度、无噪；#34 的 SNR 30 dB 对峰值/宽度无影响，取 0 让 corr 确定）：
#   S(n,v) = A·sinc²(·)·exp(-1j·2k_c·(r_{n,v} − R_ref))，k_c = 2π/λ
K_C = 2 * math.pi / LAM                                   # 波数 (rad/m)
R_NV = np.sqrt((X_V[None, :] - X_T) ** 2 + (Y_AP[:, None] - Y_T) ** 2 + Z_T ** 2)   # 逐 VPC 斜距 (m)
S_ECHO = np.sinc(D_AZ * ((Y_AP[:, None] - Y_T) / R_NV) / LAM) ** 2 \
    * np.exp(-1j * 2 * K_C * (R_NV - R_REF))              # 回波复幅度 (N_ILLUM,Nv)


def coarse_az(c: np.ndarray) -> np.ndarray:
    """单通道非聚焦粗图：L_e 窗和（Hann 形权重，不做相位补偿）。c 为 (N_DL,) → (len(Y_G),)"""
    d = Y_C[:, None] - Y_G[None, :]                        # (N_DL, Ny) 距离
    ww = 0.5 + 0.5 * np.cos(math.pi * d / (L_E / 2))       # Hann 形权重
    ww[np.abs(d) > L_E / 2] = 0.0
    sw = ww.sum(axis=0)
    sw[sw == 0] = 1.0
    return (ww * c[:, None]).sum(axis=0) / sw


def coarse_image(C: np.ndarray) -> np.ndarray:
    """跨航迹导向 + 逐通道粗图求和 → (Nx, Ny) 复图像。"""
    img = np.zeros((len(X_G), len(Y_G)), np.complex128)
    for iv in range(X_V.size):
        p_v = coarse_az(C[:, iv])
        ax = W_X[iv] * np.exp(1j * 2 * K_C
                             * (np.sqrt((X_V[iv] - X_G) ** 2 + Z_T ** 2) - H_P))
        img += ax[:, None] * p_v[None, :]
    return img


def width3(p: np.ndarray, c: np.ndarray) -> float:
    """一维剖面 -3 dB 宽（两侧半功率点线性插值）。"""
    p = np.abs(np.asarray(p).ravel())
    c = np.asarray(c).ravel()
    ip = int(np.argmax(p))
    low = p[ip] / 10 ** (3 / 20)
    il = ip
    while il > 0 and p[il - 1] >= low:
        il -= 1
    xl = c[il] + (low - p[il]) * (c[il - 1] - c[il]) / (p[il - 1] - p[il]) if il > 0 else c[0]
    ir = ip
    while ir < len(p) - 1 and p[ir + 1] >= low:
        ir += 1
    xr = c[ir] + (low - p[ir]) * (c[ir + 1] - c[ir]) / (p[ir + 1] - p[ir]) \
        if ir < len(p) - 1 else c[-1]
    return float(xr - xl)


def img_metrics(img: np.ndarray, ref: np.ndarray) -> dict:
    """复相关 / 峰值偏移（真值）/ -3 dB 宽 / 峰值幅度比。"""
    a = np.abs(img)
    ix, iy = np.unravel_index(int(np.argmax(a)), a.shape)
    corr = abs(np.vdot(ref, img)) / (np.linalg.norm(ref) * np.linalg.norm(img))
    ref_a = np.abs(ref)
    jx, jy = np.unravel_index(int(np.argmax(ref_a)), ref_a.shape)
    return dict(corr=float(corr), dx=float(X_G[ix] - X_T), dy=float(Y_G[iy] - Y_T),
                wx=width3(a[:, iy], X_G), wy=width3(a[ix, :], Y_G),
                gain=float(a[ix, iy] / ref_a[jx, jy]), xp=float(X_G[ix]), yp=float(Y_G[iy]))


# 参考粗图（无残余）：机上窗和 → 逐通道粗图 → 跨航迹导向
C_REF = np.zeros((N_DL, X_V.size), np.complex128)      # 参考下传矩阵 (N_DL,Nv)
for _iv in range(X_V.size):
    C_REF[:, _iv] = (W_HANN[None, :] * S_ECHO[IDX, _iv]).sum(axis=1)
REF_IMG = coarse_image(C_REF)
REF = img_metrics(REF_IMG, REF_IMG)
log("\n--- §2 成像链校验（对 #34 的实跑读数；不过就不许往下判）---")
log(f"  参考粗图（无残余）：峰值 ({REF['xp']:.2f}, {REF['yp']:.2f}) m，"
    f"-3 dB 宽 x={REF['wx']:.2f} / y={REF['wy']:.2f} m")
log("  #34 实跑读数（MATLAB）：峰值 (-5.00, 2.50) m，-3 dB 宽 x=7.67 / y=2.55 m")
assert abs(REF["xp"] - X_T) < 0.01 and abs(REF["yp"] - Y_T) < 0.01, "粗图峰值未落在真值。"
assert abs(REF["wx"] / 7.67 - 1) < 0.01, "粗图跨航迹 -3 dB 宽与 #34 不符（>1%）。"
assert abs(REF["wy"] / 2.55 - 1) < 0.01, "粗图方位 -3 dB 宽与 #34 不符（>1%）。"
assert abs(REF["corr"] - 1) < 1e-12, "自相关应为 1。"
log(f"  校验通过：|Δwx| = {abs(REF['wx']/7.67-1)*100:.2f}% ，|Δwy| = {abs(REF['wy']/2.55-1)*100:.2f}%")

# ================================================================ 3. 相位面与残余（#39 映射）
# Δφ_true(t,χ) = (2π/λ)·[ L_v·γ(t)·χ + S_z·z(t) ]        （一阶、显式 χ；x/y 见 §6 注）
# 补偿   φ_corr   = 该窗 {1,τ}（χ 通道）与 {1,τ,τ²}（χ 无关通道）上的最小二乘拟合
# 残余   φ_res    = Δφ_true − φ_corr   → 逐脉冲乘 exp(1j·φ_res)
BLK_ATT = ("c0", "c1", "c2", "c3")        # 姿态主导 4 块（ADR-0010 §4）
BLK_POS = ("c0", "c1", "c4")              # 位置主导 3 块
BLK_MIX = ("c0", "c1", "c2", "c3", "c4")  # 混合 5 块


def _fit_basis(y: np.ndarray, degs: tuple[int, ...], n_up: int) -> np.ndarray:
    """对 (N_DL,N_WIN) 的每行做最小二乘拟合，基函数取 τ^degs；n_up = 上送抽取步长（点数）。"""
    sel = np.arange(0, N_WIN, n_up)
    a_mat = np.vander(TAU[sel], max(degs) + 1, increasing=True)
    coef, *_ = np.linalg.lstsq(a_mat, y[:, sel].T, rcond=None)
    return (np.vander(TAU, max(degs) + 1, increasing=True) @ coef).T


def build_residual(case: dict, blocks: tuple[str, ...]) -> tuple[np.ndarray, np.ndarray]:
    """返回 (A_v, A_g)：残余相位 = A_v[k,j] + A_g[k,j]·χ（单位 rad，均为 (N_DL,N_WIN)）。

    正弦相位 `ph_roll` / `ph_z` 决定「目标过零点落在运动周期的哪个相位」——
    粗图只在目标零多普勒附近几个窗内相干积累（见 §7 讨论），所以该相位决定最坏情形：
    `ph = π/2`（运动峰落在过零点）最坏，`ph = 0`（过零点最快处）最轻。
    """
    tm = T_WIN_MAT
    f_r, f_z = case.get("f_roll", 1.0), case.get("f_z", 1.0)
    ph_r, ph_z = case.get("ph_roll", 0.0), case.get("ph_z", 0.0)
    w_r, w_z = 2 * math.pi * f_r * tm + ph_r, 2 * math.pi * f_z * tm + ph_z
    # ---- roll 通道（有 χ 结构）
    g_true = case.get("a_roll", 0.0) * np.sin(w_r)
    if case.get("vib_roll", 0.0):
        g_true = g_true + case["vib_roll"] * np.sin(2 * math.pi * case.get("f_vib", 100.0) * tm)
    g_meas = case.get("a_roll", 0.0) * np.sin(w_r) + case.get("eps_roll", 0.0) * tm
    if case.get("noi_roll", 0.0):
        g_meas = g_meas + case["noi_roll"] * np.sin(2 * math.pi * case.get("f_noi", 100.0) * tm)
    degs_g = tuple(d for d, blk in ((0, "c2"), (1, "c3")) if blk in blocks)
    g_fit = _fit_basis(g_meas, degs_g, case.get("n_up", 1)) if degs_g else np.zeros_like(g_meas)
    # ---- 垂直通道（χ 无关）
    z_true = case.get("a_z", 0.0) * np.sin(w_z)
    if case.get("vib_z", 0.0):
        z_true = z_true + case["vib_z"] * np.sin(2 * math.pi * case.get("f_vib_z", 100.0) * tm)
    z_meas = case.get("a_z", 0.0) * np.sin(w_z) + case.get("eps_z", 0.0) * tm
    if case.get("noi_z", 0.0):
        z_meas = z_meas + case["noi_z"] * np.sin(2 * math.pi * case.get("f_noi_z", 100.0) * tm)
    degs_z = tuple(d for d, blk in ((0, "c0"), (1, "c1"), (2, "c4")) if blk in blocks)
    z_fit = _fit_basis(z_meas, degs_z, case.get("n_up", 1)) if degs_z else np.zeros_like(z_meas)
    return K_LAM * S_Z * (z_true - z_fit), K_LAM * S_GAM * (g_true - g_fit)


def c1_of(a_v: np.ndarray, a_g: np.ndarray) -> np.ndarray:
    """逐窗段内变化 C1（rad）：**逐阵元** max_t−min_t，再取最坏阵元（χ=±1）。

    注意：不能先混合两个阵元再取 max−min（那会把阵列公共偏置算成缠绕，实测放大 132×）。
    """
    spans = []
    for chi in (-1.0, 0.0, 1.0):
        ph = a_v + a_g * chi
        spans.append(ph.max(axis=1) - ph.min(axis=1))
    return np.maximum.reduce(spans)


def apply_residual(case: dict, blocks: tuple[str, ...], mask: np.ndarray | None = None,
                   s_echo: np.ndarray | None = None) -> np.ndarray:
    """把残余相位注入回波，跑机上窗和 → 下传矩阵 C（(N_DL,Nv) 复）。"""
    a_v, a_g = build_residual(case, blocks)
    s_use = S_ECHO if s_echo is None else s_echo
    c_dl = np.zeros((N_DL, X_V.size), np.complex128)
    e_v = np.exp(1j * a_v)                            # χ 无关项（所有阵元相同）
    for iv in range(X_V.size):
        e_g = np.exp(1j * a_g * CHI[iv])               # χ 项（逐阵元）
        c_dl[:, iv] = (W_HANN[None, :] * s_use[IDX, iv] * e_v * e_g).sum(axis=1)
    if mask is not None:
        c_dl = c_dl * mask[:, None]
    return c_dl


def run_image(case: dict, blocks: tuple[str, ...], mask: np.ndarray | None = None) -> tuple[np.ndarray, dict]:
    c_dl = apply_residual(case, blocks, mask)
    img = coarse_image(c_dl)
    return img, img_metrics(img, REF_IMG)


PH_WORST = (0.5 * math.pi, 0.0)      # 运动相位：过零点落在运动峰（最坏）/ 运动最快处


def run_worst(case: dict, blocks: tuple[str, ...], mask: np.ndarray | None = None,
              s_echo: np.ndarray | None = None, ref: np.ndarray | None = None) \
        -> tuple[np.ndarray, dict, float]:
    """按运动相位取**最坏**（corr 最小）的成像读数 —— 目标过零点可落在周期任意处。"""
    best = None
    for ph in PH_WORST:
        c_ph = {**case, "ph_roll": case.get("ph_roll", ph), "ph_z": case.get("ph_z", ph)}
        c_ref = REF_IMG if ref is None else ref
        img = coarse_image(apply_residual(c_ph, blocks, mask, s_echo))
        m = img_metrics(img, c_ref)
        if best is None or m["corr"] < best[1]["corr"]:
            best = (img, m, ph)
    return best


# ================================================================ 4. 段① 惯导精度 / 上送率
log("\n--- §4 段①：惯导精度 / 上送率 → 带内 / 带外误差分量（落进哪一档）---")
log("  判据：档位行 = ADR-0003 §3 的三行；带内 = 通道 Ⅰ（1:1 进系数），带外 = 通道 Ⅱ/Ⅲ（不进系数）")
ATT_ROWS = [
    ("① 门限档（= 免补偿门限）", EPS_ATT_GATE, EPS_Z_GATE),
    ("② #18 实际裂化点", EPS_ATT_RUN, EPS_Z_RUN),
    ("③ 保守机动包络", EPS_ATT_MOB, EPS_Z_MOB),
]
# 带外两条通道的实测 C1（同一 0.05°@100 Hz：Ⅱ 只进测量、Ⅲ 只进真值）
_a_v3, _a_g3 = build_residual({"vib_roll": A_ATT_VIB * DEG, "f_vib": F_ATT_VIB}, ())
_a_v2, _a_g2 = build_residual({"noi_roll": A_ATT_VIB * DEG, "f_noi": F_ATT_VIB}, BLK_ATT)
C1_III_CLOSED = float(c1_of(_a_v3, _a_g3).max())
C1_II_CLOSED = float(c1_of(_a_v2, _a_g2).max())
assert abs(C1_III_CLOSED / (2 * K_LAM * S_GAM * A_ATT_VIB * DEG) - 1) < 0.02, \
    "通道 Ⅲ 的 C1 应等于 2×(2π/λ)S_γ^eff·A（全幅）。"
assert abs(C1_II_CLOSED / (2 * 0.113) - 1) < 0.25, "通道 Ⅱ 的泄漏应与 #39 的 0.113 rad 同量级。"
log(f"  {'惯导档位':<24s} {'ε_γ̇ (°/s)':>10s} {'ε_ż (mm/s)':>11s}  C1 姿态/π/8  C1 垂直/π/8  落进哪一档")
for name, e_a, e_z in ATT_ROWS:
    c_att = K_LAM * S_GAM * (e_a * DEG) * T_WIN
    c_z = K_LAM * S_Z * e_z * T_WIN
    c_max = max(c_att, c_z)
    tag = ("R1 档：粗图与细图都过（= 免补偿门限）" if c_max <= R1 * 1.05
           else ("R2 档：粗图过、细图不过" if c_max <= R2_LO
                 else "超 R2：粗图也要另想办法（成像级见 §8）"))
    log(f"  {name:<24s} {e_a:>10.3f} {e_z*1e3:>11.3f} {c_att/R1:>11.2f} {c_z/R1:>12.2f}  {tag}")
log("  带外分量（同一 ε 不区分带内/带外是错的）：")
log(f"    Ⅱ 带外*测量噪声* 0.05°@100 Hz → 泄漏 {C1_II_CLOSED:.3f} rad = {C1_II_CLOSED/R1:.2f}×π/8（被最小二乘平均掉）")
log(f"    Ⅲ 带外*真运动*   0.05°@100 Hz → 全幅  {C1_III_CLOSED:.3f} rad = {C1_III_CLOSED/R1:.2f}×π/8（进不去系数）")
log(f"    两条差 {C1_III_CLOSED/C1_II_CLOSED:.0f}× —— 这一项混起来会把结论放大或缩小一个量级。")
log("  机型分档（哪条结论不能搬）：")
log(f"    {'机型':<12s} {'姿态模型来源':<26s} {'本文件给什么':<22s} 不能搬的结论")
log(f"    {'无人机':<12s} {'通用机动包络 1°@1 Hz（纪要 16:55）':<26s} {'6.283 °/s 算例（§8.1/§9）':<22s} "
    "不能搬到本项目载机 / 大飞机")
log(f"    {'大飞机':<12s} {'惯性大→姿态率低（推论，待实测）':<26s} {'只给反推条件（§10）':<22s} "
    "「大飞机不补偿也能出图」是待实测推论，不是本文件结论")
log(f"    {'本项目载机':<12s} {'缺（#36 的 T6 未到位）':<26s} {'只给反推条件 + 保守包络':<22s} "
    "不能把无人机包络当载机结论（主任原话 17:15）")
log("  上送率（通道 Ⅰ 与 Δt 无关，只买 Ⅳ 与 Ⅱ 的泄漏）：三条硬约束——")
log(f"    ① 样本数 N = T_win/Δt ≥ q（4 块）→ Δt ≤ {T_WIN/4*1e3:.1f} ms；② 抗混叠 f_c = 1/(2Δt) ≥ 2·f_max；")
log("    ③ 时间同步 δt 与 Δt 无关（姿态 ≤ 1.22 ms / 位置 ≤ 16 µs，ADR-0010 §7）—— 上送率再高也治不了 δt。")

# ================================================================ 5. 段② 补偿量 / 系数误差
log("\n--- §5 段②：惯导精度 → 系数误差 δc（#39 闭式；与 π/8 比）---")
log(f"  {'惯导档位':<24s} {'δc₃ (rad)':>10s} {'C1 姿态(rad)':>12s} {'×π/8':>7s} "
    f"{'δc₁ (rad)':>10s} {'C1 垂直(rad)':>12s} {'×π/8':>7s}")
for name, e_a, e_z in ATT_ROWS:
    dc3 = K_LAM * S_GAM * (e_a * DEG) * T_WIN / 2
    dc1 = K_LAM * S_Z * e_z * T_WIN / 2
    log(f"  {name:<24s} {dc3:>10.4f} {2*dc3:>12.4f} {2*dc3/R1:>7.2f} "
        f"{dc1:>10.4f} {2*dc1:>12.4f} {2*dc1/R1:>7.2f}")
assert abs(K_LAM * S_GAM * (EPS_ATT_GATE * DEG) * T_WIN / R1 - 1) < 5e-3, \
    "门限档姿态残余应恰好 π/8（#39 锚点）。"
assert abs(K_LAM * S_Z * EPS_Z_GATE * T_WIN / R1 - 1) < 5e-3, "门限档垂直残余应恰好 π/8。"
log("  自洽：#① 档两列都恰好 1.00×π/8 —— 补偿把 π/8 从「真实运动」搬到「惯导误差」，判据形式不变。")
log("  「惯导精度 = 免补偿门限档 ⟺ 补偿后残余 = π/8」成立（#39 原义，本票不重推）。")

# ================================================================ 6. 段③ 残余（相位级）
log("\n--- §6 段③：残余双程相位 C1（最坏窗；与 π/8 / 2π 比）---")
CASES_3 = [
    ("不补偿 · roll 1°@1 Hz（机动包络）", {"a_roll": A_ATT_MOB * DEG}, ()),
    ("不补偿 · 垂直 0.5 m@1 Hz（位置机动）", {"a_z": A_POS_MOB}, ()),
    ("不补偿 · 振动 0.05°@100 Hz（通道Ⅲ）", {"vib_roll": A_ATT_VIB * DEG, "f_vib": F_ATT_VIB}, ()),
    ("补偿4块 · ε_γ̇ = 0.080 °/s", {"eps_roll": EPS_ATT_GATE * DEG}, BLK_ATT),
    ("补偿4块 · ε_γ̇ = 0.5 °/s", {"eps_roll": EPS_ATT_RUN * DEG}, BLK_ATT),
    ("补偿4块 · ε_γ̇ = 6.283 °/s", {"eps_roll": EPS_ATT_MOB * DEG}, BLK_ATT),
    ("补偿3块 · ε_ż = 1.04 mm/s", {"eps_z": EPS_Z_GATE}, BLK_POS),
    ("补偿3块 · ε_ż = 16.7 mm/s", {"eps_z": 16.7e-3}, BLK_POS),
    ("补偿5块 · 垂直 0.5 m@1 Hz（真值系数）", {"a_z": A_POS_MOB}, BLK_MIX),
    ("补偿4块 · 噪声 0.05°@100 Hz（通道Ⅱ）", {"noi_roll": A_ATT_VIB * DEG, "f_noi": F_ATT_VIB}, BLK_ATT),
    ("完整：4块 roll 1°@1 Hz + ε 0.080 °/s",
     {"a_roll": A_ATT_MOB * DEG, "eps_roll": EPS_ATT_GATE * DEG}, BLK_ATT),
    ("完整：4块 roll 1°@1 Hz + ε 0.5 °/s",
     {"a_roll": A_ATT_MOB * DEG, "eps_roll": EPS_ATT_RUN * DEG}, BLK_ATT),
    ("完整：5块 垂直 0.5 m@1 Hz + ε 0.5 mm/s",
     {"a_z": A_POS_MOB, "eps_z": 0.5e-3}, BLK_MIX),
]
C1_TABLE: dict[str, tuple[float, float]] = {}
log(f"  {'算例':<38s} {'C1 最坏窗':>10s} {'×π/8':>7s} {'×2π':>6s} {'C1 中位':>9s}")
for tag, case, blocks in CASES_3:
    a_v, a_g = build_residual(case, blocks)
    c1 = c1_of(a_v, a_g)
    C1_TABLE[tag] = (float(c1.max()), float(np.median(c1)))
    log(f"  {tag:<38s} {c1.max():>10.3f} {c1.max()/R1:>7.2f} {c1.max()/R2_LO:>6.2f} "
        f"{np.median(c1):>9.3f}")
log("  注：C1 是**逐窗**量，取的是**全驻留最坏窗**；同一算例窗相位不同 → 中位与最坏可差一个量级（#39 §10 第 5 条）。")
log(f"  注：通道 Ⅱ 与 Ⅲ 是同一 0.05°@100 Hz，C1 相差 "
    f"{C1_TABLE['不补偿 · 振动 0.05°@100 Hz（通道Ⅲ）'][0]/C1_TABLE['补偿4块 · 噪声 0.05°@100 Hz（通道Ⅱ）'][0]:.0f}× —— 不可混。")
# 与 #39 的锚点对账（补偿后残余 = 惯导误差自己的缠绕）
for tag, e_deg, key_lin in (("补偿4块 · ε_γ̇ = 0.080 °/s", EPS_ATT_GATE, "att"),
                            ("补偿4块 · ε_γ̇ = 0.5 °/s", EPS_ATT_RUN, "att")):
    c1 = C1_TABLE[tag][0]
    cf = K_LAM * (S_GAM if key_lin == "att" else S_Z) * (e_deg * DEG) * T_WIN
    assert abs(c1 / cf - 1) < 0.02, f"{tag} 的 C1 与 #39 闭式不一致。"
log("  对账：两条「补偿后 ε」算例的 C1 与 #39 闭式 (2π/λ)·S_q^eff·ε·T_win 相差 < 2%（逐位同源）。")

# ================================================================ 7. 段④ 散焦（成像级）
log("\n--- §7 段④：成像级读数（复相关 / 峰值偏移 / 主瓣增宽）—— 全票唯一的端点 ---")
log(f"  判据（#34 粗图口径）：corr ≥ {CORR_05} 且峰值落在真值一个粗分辨单元内"
    f"（跨航迹 {REF['wx']:.2f} m / 方位 {REF['wy']:.2f} m）")
log(f"  {'算例':<38s} {'corr':>6s} {'Δpeak x,y (m)':>15s} {'ωx':>6s} {'ωy':>6s} {'增宽 x,y':>12s} {'增益':>6s}")
SEG4: list[dict] = []
for tag, case, blocks in CASES_3:
    img, m, ph = run_worst(case, blocks)
    SEG4.append(dict(tag=tag, **m, c1=C1_TABLE[tag][0], ph=ph))
    log(f"  {tag:<38s} {m['corr']:>6.3f} {m['dx']:>+7.2f},{m['dy']:>+6.2f} "
        f"{m['wx']:>6.2f} {m['wy']:>6.2f} "
        f"{(m['wx']/REF['wx']-1)*100:>+5.1f}%,{(m['wy']/REF['wy']-1)*100:>+5.1f}% {m['gain']:>6.3f}")
log("  读法：`增益` 是峰值幅度比（相干积累损失），`Δpeak` 是**指向/位移**，`增宽` 是**散焦**。")
log("        三者分开报，才能区分 ADR-0009 §2 的两种失相干：角度（指向偏）/ 位移（跨波长）。")
log("  口径：成像读数是**最坏运动相位**（目标过零点落在运动峰，corr 最小的一支）；见 §7.1。")

# ---------------------------------------------------------------- 7.1 为什么粗图只认零多普勒附近的窗
log("\n  §7.1 粗图的有效相干支持有多长（决定「最坏窗」在哪）")
amp_c = np.abs(C_REF[:, 0])
support = np.abs(Y_C - Y_T) <= 3 * REF["wy"]
log(f"    下传点 |C| 的 90% 能量落在 |y−y_t| ≤ "
    f"{np.percentile(np.abs(Y_C - Y_T)[np.abs(C_REF[:, 0]) > 0.1 * amp_c.max()], 90):.2f} m；"
    f"粗图方位 -3 dB 宽 {REF['wy']:.2f} m")
log(f"    → 粗图（非聚焦窗和）只在目标零多普勒附近约 ±{REF['wy']:.1f} m（±{REF['wy']/V_A*1e3:.0f} ms）内相干；")
log("      所以 ③ 的「全驻留最坏窗」与 ④ 的「过零点处最坏相位」是两个集合，④ 更严、更贴端点。")

# ---------------------------------------------------------------- 7.2 多点目标（与 #34 的衔接）
log("\n  §7.2 多点目标：与 #34 的多点粗图衔接（3 点同 x=-5 m，y = -4 / 0 / +4 m）")
TGT_MULTI = [(X_T, -4.0, Z_T, 1.0), (X_T, 0.0, Z_T, 0.8), (X_T, 4.0, Z_T, 0.6)]


def echo_multi(tgt_s: list[tuple[float, float, float, float]]) -> np.ndarray:
    """点多目标回波（逐 VPC 的距离压缩复幅度）。"""
    s_m = np.zeros((N_ILLUM, X_V.size), np.complex128)
    for xp, yp, zp, ap in tgt_s:
        r_p = np.sqrt((X_V[None, :] - xp) ** 2 + (Y_AP[:, None] - yp) ** 2 + zp ** 2)
        s_m += ap * np.sinc(D_AZ * ((Y_AP[:, None] - yp) / r_p) / LAM) ** 2 \
            * np.exp(-1j * 2 * K_C * (r_p - R_REF))
    return s_m


S_MULTI = echo_multi(TGT_MULTI)
C_MULTI_REF = np.zeros((N_DL, X_V.size), np.complex128)
for _iv in range(X_V.size):
    C_MULTI_REF[:, _iv] = (W_HANN[None, :] * S_MULTI[IDX, _iv]).sum(axis=1)
REF_MULTI_IMG = coarse_image(C_MULTI_REF)


def count_lobes(img: np.ndarray, min_pix: int = 4) -> int:
    """数 -3 dB（= 半功率）以上的连通主瓣数（Hann 粗图合并后 = 1 个）。"""
    from scipy import ndimage
    a = np.abs(img)
    lab, n_lab = ndimage.label(a >= 0.5 * a.max())
    return int(sum(1 for k in range(1, n_lab + 1) if (lab == k).sum() >= min_pix))


m_multi_ref = img_metrics(REF_MULTI_IMG, REF_MULTI_IMG)
log(f"    参考多点粗图：峰值 ({m_multi_ref['xp']:.2f},{m_multi_ref['yp']:.2f}) m，"
    f"-3 dB 宽 x={m_multi_ref['wx']:.2f} / y={m_multi_ref['wy']:.2f} m，"
    f"-3 dB 以上连通主瓣 {count_lobes(REF_MULTI_IMG)} 个")
log(f"    → 4 m 间距的三点在粗图上压成 {count_lobes(REF_MULTI_IMG)} 个连通主瓣、整体 y 向 -3 dB 宽 "
    f"{m_multi_ref['wy']:.2f} m —— 与 #34 的粗图 y=4.10 m 同口径（**粗图不能分辨 4 m**）。")
log("      「目标肉眼可分辨」是**精图**判据（#34 精图局部 -3 dB 1.40 m），不是粗图判据；"
    "本票只在粗图这一侧给 corr。")
for tag, case, blocks in (("补偿4块 · roll 1°@1 Hz + ε 0.080 °/s",
                           {"a_roll": A_ATT_MOB * DEG, "eps_roll": EPS_ATT_GATE * DEG}, BLK_ATT),
                          ("不补偿 · roll 1°@1 Hz（机动包络）",
                           {"a_roll": A_ATT_MOB * DEG}, ())):
    img_m, m_m, _ = run_worst(case, blocks, s_echo=S_MULTI, ref=REF_MULTI_IMG)
    log(f"    {tag:<38s} corr = {m_m['corr']:.3f}，Δpeak = ({m_m['dx']:+.2f},{m_m['dy']:+.2f}) m，"
        f"主瓣 {count_lobes(img_m)} 个，增益 {m_m['gain']:.3f}")
MULTI_CHECK = run_worst({"a_roll": A_ATT_MOB * DEG, "eps_roll": EPS_ATT_GATE * DEG},
                        BLK_ATT, s_echo=S_MULTI, ref=REF_MULTI_IMG)[1]
assert MULTI_CHECK["corr"] > 0.95, "补偿后多点粗图应与参考高度相关。"

# ================================================================ 8. 扫描
log("\n--- §8 扫描：不补偿的裂化点 / 补偿后的精度反推 / Δt / 通道 / 带宽 ---")

# 8.1 不补偿：姿态率扫描（幅度按 1 Hz 折算成峰值率）
log("\n  §8.1 不补偿 · 姿态率扫描（roll，f = 1 Hz，幅度 = 率/(2πf)，最坏相位）")
rate_att = np.array([0.02, 0.05, 0.08, 0.2, 0.5, 1.0, 2.0, 4.0, 6.283])
corr_nc, c1_nc = [], []
for rate in rate_att:
    case = {"a_roll": float(rate * DEG / (2 * math.pi * F_ATT_MOB))}
    a_v, a_g = build_residual(case, ())
    _, m, _ = run_worst(case, ())
    corr_nc.append(m["corr"])
    c1_nc.append(float(c1_of(a_v, a_g).max()))
log("    " + f"{'γ̇ (°/s)':>10s}" + "".join(f"{r:>9.3f}" for r in rate_att))
log("    " + f"{'corr':>10s}" + "".join(f"{c:>9.3f}" for c in corr_nc))
log("    " + f"{'C1 (rad)':>10s}" + "".join(f"{c:>9.2f}" for c in c1_nc))


def cross05(xs, ys) -> float:
    """ys 由大变小跨过 CORR_05 的 xs 插值。"""
    xs, ys = np.asarray(xs, float), np.asarray(ys, float)
    for k in range(len(xs) - 1):
        if ys[k] >= CORR_05 >= ys[k + 1]:
            return float(np.interp(CORR_05, [ys[k + 1], ys[k]], [xs[k + 1], xs[k]]))
    return float("nan")


RATE_NC_05 = cross05(rate_att, corr_nc)
C1_NC_05 = float(np.interp(RATE_NC_05, rate_att, c1_nc))
log(f"    → 不补偿的粗图裂化点 corr = {CORR_05} 落在 γ̇ ≈ {RATE_NC_05:.2f} °/s"
    f"（此处 C1 ≈ {C1_NC_05:.2f} rad ≈ {C1_NC_05/R2_LO:.2f}×2π）")
log("      对照 #18 实跑 0.5 °/s（另一条链：v4 注入 + 平面波导向 + 每窗低阶校正；见 §9 口径差异）")
assert corr_nc[0] > 0.9 and corr_nc[-1] < 0.6, "不补偿扫描应跨过 corr 门限。"
assert RATE_NC_05 > EPS_ATT_GATE, "不补偿裂化点必须宽于免补偿门限档。"

log("\n  §8.1b 不补偿 · 垂直率扫描（z，f = 1 Hz，幅度 = 率/(2πf)，最坏相位）")
rate_z = np.array([0.001, 0.003, 0.01, 0.02, 0.05, 0.3, 1.0, 3.14])
corr_nz, c1_nz = [], []
for rate in rate_z:
    case = {"a_z": float(rate / (2 * math.pi * F_POS_MOB))}
    a_v, a_g = build_residual(case, ())
    _, m, _ = run_worst(case, ())
    corr_nz.append(m["corr"])
    c1_nz.append(float(c1_of(a_v, a_g).max()))
log("    " + f"{'ż (mm/s)':>10s}" + "".join(f"{r*1e3:>9.2f}" for r in rate_z))
log("    " + f"{'corr':>10s}" + "".join(f"{c:>9.3f}" for c in corr_nz))
log("    " + f"{'C1 (rad)':>10s}" + "".join(f"{c:>9.2f}" for c in c1_nz))
RATE_Z_NC_05 = cross05(rate_z, corr_nz)
C1_Z_NC_05 = float(np.interp(RATE_Z_NC_05, rate_z, c1_nz))
log(f"    → 不补偿的垂直裂化点 corr = {CORR_05} 落在 ż ≈ {RATE_Z_NC_05*1e3:.1f} mm/s"
    f"（此处 C1 ≈ {C1_Z_NC_05:.2f} rad ≈ {C1_Z_NC_05/R2_LO:.2f}×2π）")
log("      即：粗图对「窗内一条斜坡」的容差就是 2π 量级 —— 与 #18 的 R2 口径一致。")
assert C1_Z_NC_05 / R2_LO < 1.5, "垂直通道的 corr=0.5 应落在 2π 量级（#18 的 R2 口径）。"

# 8.2 补偿后：惯导精度 ε 扫描（4 块）
log("\n  §8.2 补偿后 · 惯导精度 ε_γ̇ 扫描（4 块 {1,τ,χ,τχ}；残余只剩惯导误差自己的缠绕）")
eps_att = np.array([0.02, 0.08, 0.5, 1.0, 2.0, 4.0, 6.283])
corr_ep, c1_ep = [], []
for e in eps_att:
    case = {"eps_roll": float(e * DEG)}
    a_v, a_g = build_residual(case, BLK_ATT)
    _, m, _ = run_worst(case, BLK_ATT)
    corr_ep.append(m["corr"])
    c1_ep.append(float(c1_of(a_v, a_g).max()))
log("    " + f"{'ε_γ̇ (°/s)':>10s}" + "".join(f"{e:>9.3f}" for e in eps_att))
log("    " + f"{'corr':>10s}" + "".join(f"{c:>9.3f}" for c in corr_ep))
log("    " + f"{'C1 (rad)':>10s}" + "".join(f"{c:>9.2f}" for c in c1_ep))
EPS_ATT_05 = cross05(eps_att, corr_ep)
log(f"    → 粗图 corr = {CORR_05} 允许 ε_γ̇ ≈ {EPS_ATT_05:.2f} °/s"
    f"（= {EPS_ATT_05/EPS_ATT_GATE:.1f}× 门限档；机动包络 6.283 °/s 的 "
    f"{EPS_ATT_MOB/EPS_ATT_05:.1f} 分之一）")
assert all(corr_ep[k] >= corr_ep[k + 1] - 2e-3 for k in range(len(corr_ep) - 1)), "ε 扫描应单调。"

log("\n  §8.3 补偿后 · 垂直精度 ε_ż 扫描（3 块 {1,τ,τ²}）")
eps_z = np.array([0.001, 0.005, 0.02, 0.05, 0.2, 1.0, 5.0])
corr_ez, c1_ez = [], []
for e in eps_z:
    case = {"eps_z": float(e)}
    a_v, a_g = build_residual(case, BLK_POS)
    _, m, _ = run_worst(case, BLK_POS)
    corr_ez.append(m["corr"])
    c1_ez.append(float(c1_of(a_v, a_g).max()))
log("    " + f"{'ε_ż (mm/s)':>10s}" + "".join(f"{e*1e3:>9.2f}" for e in eps_z))
log("    " + f"{'corr':>10s}" + "".join(f"{c:>9.3f}" for c in corr_ez))
log("    " + f"{'C1 (rad)':>10s}" + "".join(f"{c:>9.2f}" for c in c1_ez))
EPS_Z_05 = cross05(eps_z, corr_ez)
log(f"    → 粗图 corr = {CORR_05} 允许 ε_ż ≈ {EPS_Z_05*1e3:.1f} mm/s"
    f"（= {EPS_Z_05/EPS_Z_GATE:.1f}× 门限档；此处 C1 ≈ "
    f"{K_LAM*S_Z*EPS_Z_05*T_WIN:.2f} rad = {K_LAM*S_Z*EPS_Z_05*T_WIN/R2_LO:.2f}×2π）")
log("    注：ε_ż 继续放大后 corr 在 0.00–0.13 之间回弹 —— 那是成像退化成基座后"
    "全局复相关在有限网格上的抬升，不是「变好」，不参与判据。")
assert all(corr_ez[k] >= corr_ez[k + 1] - 2e-3 for k in range(3)), "ε_ż 扫描前 3 点应单调。"

log("\n  §8.4 上送率 Δt（通道 Ⅰ 与 Δt 无关；Δt 只买样本数与抗混叠余量）")
dt_list = [1e-3, 4e-3, 10e-3, 24e-3, 100e-3]
corr_dt, c1_dt = [], []
for dt in dt_list:
    case = {"eps_roll": EPS_ATT_GATE * DEG, "n_up": max(1, int(round(dt * F_SNAP)))}
    a_v, a_g = build_residual(case, BLK_ATT)
    _, m, _ = run_worst(case, BLK_ATT)
    corr_dt.append(m["corr"])
    c1_dt.append(float(c1_of(a_v, a_g).max()))
log("    " + f"{'Δt (ms)':>10s}" + "".join(f"{d*1e3:>9.2f}" for d in dt_list))
log("    " + f"{'样本数 N':>10s}" + "".join(f"{T_WIN/d:>9.1f}" for d in dt_list))
log("    " + f"{'corr':>10s}" + "".join(f"{c:>9.3f}" for c in corr_dt))
log("    " + f"{'C1 (rad)':>10s}" + "".join(f"{c:>9.2f}" for c in c1_dt))
assert abs(corr_dt[0] - corr_dt[2]) < 0.02, "Δt 从 1 ms 到 10 ms 不应改变成像读数。"
log("    → Δt ≤ 24 ms（N ≥ q）以内成像读数完全不动 —— 这就是「Δt 不是带内的杠杆」。")
log("      Δt = 100 ms 只剩 1 个样本，q 个系数不可辨（拟合退化）；那一行 C1 的放大来自窗内**常数项**"
    "（公共相位，不裂化），所以 corr 仍为 1 —— 判 Δt 靠「N ≥ q + 抗混叠」，不靠 corr。")

log("\n  §8.5 通道 Ⅱ / Ⅲ（同一 0.05°@100 Hz，差 40×）")
c2 = {"noi_roll": A_ATT_VIB * DEG, "f_noi": F_ATT_VIB}
c3 = {"vib_roll": A_ATT_VIB * DEG, "f_vib": F_ATT_VIB}
m2 = run_worst(c2, BLK_ATT)[1]
m3 = run_worst(c3, BLK_ATT)[1]
log(f"    通道Ⅱ 测量噪声：C1 = {C1_TABLE['补偿4块 · 噪声 0.05°@100 Hz（通道Ⅱ）'][0]:>7.3f} rad，"
    f"corr = {m2['corr']:.3f}，主瓣增宽 x={(m2['wx']/REF['wx']-1)*100:+.1f}%")
log(f"    通道Ⅲ 真振动  ：C1 = {C1_TABLE['不补偿 · 振动 0.05°@100 Hz（通道Ⅲ）'][0]:>7.3f} rad，"
    f"corr = {m3['corr']:.3f}，主瓣增宽 x={(m3['wx']/REF['wx']-1)*100:+.1f}%")
log(f"    → 同一抖动，Ⅲ 的相位级残余是 Ⅱ 的 "
    f"{C1_TABLE['不补偿 · 振动 0.05°@100 Hz（通道Ⅲ）'][0]/C1_TABLE['补偿4块 · 噪声 0.05°@100 Hz（通道Ⅱ）'][0]:.0f}×；"
    f"成像级 corr {m2['corr']:.3f} vs {m3['corr']:.3f}。")

log("\n  §8.6 分工线：成像级 f_eff（corr = 0.5）vs #39 的相位级 f_eff（残余 = 2π / π/8）")
f_scan = np.array([0.03, 0.06, 0.1, 0.3, 0.6, 1.0, 1.6, 3.0, 6.0, 10.0])
corr_nc_f, corr_c4_f = [], []
for f in f_scan:
    c_nc = {"a_roll": A_ATT_MOB * DEG, "f_roll": float(f)}
    corr_nc_f.append(run_worst(c_nc, ())[1]["corr"])
    corr_c4_f.append(run_worst(c_nc, BLK_ATT)[1]["corr"])
log("    " + f"{'f (Hz)':>10s}" + "".join(f"{f:>9.2f}" for f in f_scan))
log("    " + f"{'corr 不补偿':>10s}" + "".join(f"{c:>9.3f}" for c in corr_nc_f))
log("    " + f"{'corr 4 块':>10s}" + "".join(f"{c:>9.3f}" for c in corr_c4_f))
F_EFF_IMG_NC = cross05(f_scan, corr_nc_f)
F_EFF_IMG_C4 = cross05(f_scan, corr_c4_f)
if math.isnan(F_EFF_IMG_NC):
    log("    → f_eff（成像级，corr = 0.5，roll 1° 定幅）：**不补偿侧不存在** —— 1° 定幅下任何频率都过不了"
        "（准静态时目标被移出粗图视场 / W 波段波束，corr ≈ 0.00–0.16）")
else:
    log(f"    → f_eff（成像级，corr = 0.5，roll 1° 定幅）：不补偿 {F_EFF_IMG_NC:.2f} Hz")
log(f"    → 4 块侧 f_eff（成像级）= {F_EFF_IMG_C4:.2f} Hz —— 准静态的大姿态误差被 c₂/c₃ 吸收（f = 0.03 Hz 处 corr = "
    f"{corr_c4_f[0]:.3f}），失效的是「窗内曲率」，它 ∝ A·f²。")
log("    → 不补偿侧的门限是**速率**而不是频率：γ̇ ≤ 0.50 °/s（§8.1），折成 1° 定幅即 f ≤ "
    f"{RATE_NC_05/(2*math.pi*A_ATT_MOB):.3f} Hz —— 与上一条「任何 f 都不行」不矛盾：粗图认窗内残余，"
    "不认幅度或频率单轴。")
log("    → 相位级分界（#39）：残余 = 2π 时 roll 1° 档 1.58 Hz；残余 = π/8 时 0.386 Hz。")
log("    → 分工线取 f_eff：f < f_eff 归惯导 / 系数，f > f_eff 归残余自聚焦；f_c = 1/(2Δt) 只是上限。")

# ================================================================ 9. 航段读法
log("\n--- §9 航段读法：平稳段 / 大误差段分别怎么判（触发条件 + 两例对照）---")


F_BURST = 5.0                            # 大误差段：突发机动 1° @ 5 Hz（f > f_eff，见 §8.6）


def burst_phase(t0: float, half_w: float = 0.3) -> tuple[np.ndarray, np.ndarray]:
    """一段平稳航迹上叠 0.6 s 的 1°@5 Hz 突发机动（中心 t0），返回 4 块后的残余 (A_v, A_g)。"""
    g = np.where(np.abs(T_WIN_MAT - t0) <= half_w,
                 A_ATT_MOB * DEG * np.sin(2 * math.pi * F_BURST * T_WIN_MAT), 0.0)
    g_fit = _fit_basis(g, (0, 1), 1)
    return np.zeros_like(g), K_LAM * S_GAM * (g - g_fit)


def image_from_phase(a_v: np.ndarray, a_g: np.ndarray, mask: np.ndarray) -> dict:
    c_dl = np.zeros((N_DL, X_V.size), np.complex128)
    e_v = np.exp(1j * a_v)
    for iv in range(X_V.size):
        c_dl[:, iv] = (W_HANN[None, :] * S_ECHO[IDX, iv] * e_v
                       * np.exp(1j * a_g * CHI[iv])).sum(axis=1)
    c_dl = c_dl * mask[:, None]
    return img_metrics(coarse_image(c_dl), REF_IMG)


a_v_c, a_g_c = burst_phase(0.0)          # 扰动盖住目标零多普勒窗（t = 0 是过零点）
a_v_o, a_g_o = burst_phase(2.0)          # 扰动远离过零点
c1_c, c1_o = c1_of(a_v_c, a_g_c), c1_of(a_v_o, a_g_o)
m_c = image_from_phase(a_v_c, a_g_c, np.ones(N_DL))
m_o = image_from_phase(a_v_o, a_g_o, np.ones(N_DL))
m_st = image_from_phase(a_v_c, a_g_c, (c1_c <= R2_LO).astype(float))
log(f"  触发条件：单窗 C1 > 2π（= {R2_LO:.4f} rad）→ 该窗判「大误差段」，不参与整段相干累积")
log(f"  例①扰动盖住过零点（|t| ≤ 0.3 s）：超 2π 的窗 {int((c1_c > R2_LO).sum())}/{N_DL}，"
    f"最大 C1 {c1_c.max():.1f} rad → 整段 corr = {m_c['corr']:.3f}，"
    f"Δpeak = ({m_c['dx']:+.1f},{m_c['dy']:+.1f}) m")
log(f"  例②扰动在 2 s 处（不盖过零点）：超 2π 的窗 {int((c1_o > R2_LO).sum())}/{N_DL} → "
    f"整段 corr = {m_o['corr']:.3f}，Δpeak = ({m_o['dx']:+.1f},{m_o['dy']:+.1f}) m")
log(f"  平稳段只留 C1 ≤ 2π 的窗（{int((c1_c <= R2_LO).sum())}/{N_DL}）：corr = {m_st['corr']:.3f}")
log(f"  把超 2π 的窗剔掉再成像：corr = {m_st['corr']:.3f} —— **剔除不是解**（把过零窗剔掉就等于没有信号）。")
log("  读法（三点）：")
log("    ① 粗图只在目标零多普勒窗 ±61 ms 内相干（§7.1）；低频大误差被窗内 c₀/c₂ 吸收，不裂化。")
log(f"    ② 判据看的是「窗内**残余**是否超 2π」，不是航段里有没有扰动：同一突发远离过零窗 corr = "
    f"{m_o['corr']:.2f}（过门限），盖住过零窗 corr = {m_c['corr']:.2f}（跌破 0.5）。")
log("    ③ 「大误差段单独处理」= 该段另做一遍数据（自聚焦 / 换航段 / 换孔径），不是把它剔掉。")
assert m_o["corr"] > 0.9 and m_c["corr"] < 0.5, "扰动是否盖住过零点应显著改变粗图。"

# ================================================================ 10. 反推与结论
log("\n--- §10 端点结论与「还差多少精度」反推 ---")
CORR_61 = {s["tag"]: s for s in SEG4}
c_full4_gate = CORR_61["完整：4块 roll 1°@1 Hz + ε 0.080 °/s"]["corr"]
c_full5_pos = CORR_61["完整：5块 垂直 0.5 m@1 Hz + ε 0.5 mm/s"]["corr"]
log("  A. 不补偿 + 现有惯导 / 飞机精度 → 粗图**不能出**：")
log(f"     roll：裂化点 γ̇ ≈ {RATE_NC_05:.2f} °/s；机动包络 6.283 °/s 高 {EPS_ATT_MOB/RATE_NC_05:.1f}×；"
    f"免补偿门限档 0.080 °/s 低 {RATE_NC_05/EPS_ATT_GATE:.1f}×。")
log(f"     z   ：裂化点 ż ≈ {RATE_Z_NC_05*1e3:.1f} mm/s；位置机动 3.14 m/s 高 "
    f"{EPS_Z_MOB/RATE_Z_NC_05:.0f}×；门限档 1.04 mm/s 低 {RATE_Z_NC_05/EPS_Z_GATE:.1f}×。")
log("     差在哪一项：**垂直位置 z**（96 ms 窗内 z 的敏感度是 x 的 775×，ADR-0006 §1）为主，"
    "roll 的跨航迹斜坡次之；yaw / pitch 不进门限。")
log("  B. 补偿后（3–4 块 + 逐脉冲多项式求值）→ 粗图**能出**，但要分两条口径看：")
log(f"     ① 惯导误差口径：corr ≥ 0.5 允许 ε_γ̇ ≈ {EPS_ATT_05:.2f} °/s（门限档的 "
    f"{EPS_ATT_05/EPS_ATT_GATE:.0f}×）、ε_ż ≈ {EPS_Z_05*1e3:.1f} mm/s（门限档的 "
    f"{EPS_Z_05/EPS_Z_GATE:.0f}×）→ 门限档有 {EPS_ATT_05/EPS_ATT_GATE:.0f}× / "
    f"{EPS_Z_05/EPS_Z_GATE:.0f}× 余量。")
log(f"     ② 基函数截断口径（与惯导无关）：roll 1°@1 Hz 4 块 → corr = {c_full4_gate:.3f}"
    f"（截断残余 2.31 rad）；垂直 0.5 m@1 Hz 连 5 块只剩 corr = {c_full5_pos:.3f}"
    f"（截断残余 7.05 rad = 1.12×2π）。")
log("     → 「垂直 1 Hz / 0.5 m」这一档即便 5 块也不够：**这是补偿 propio 的缺口，不是惯导精度缺口**；")
log("       要 τ³、更窄的窗、或交自聚焦（#39 的缺口在成像级复现）。")
log("  C. 上送率不是瓶颈：Δt ≤ 24 ms 时读数不动（§8.4）；真瓶颈是时间同步 δt"
    "（姿态 ≤ 1.22 ms / 位置 ≤ 16 µs）与未建模高频（通道 Ⅲ）。")
log(f"  D. 分工线：f < {F_EFF_IMG_C4:.2f} Hz（4 块，成像级 corr = 0.5）归惯导 / 系数，"
    f"f > 该值归残余自聚焦；不补偿侧 {F_EFF_IMG_NC:.2f} Hz。")
log("     f_c = 1/(2Δt) 只是上限；相位级 f_eff（残余 = 2π）1.58 Hz 与成像级不同口径，两者并列不互替。")
log(f"  E. 大误差段：单窗 C1 > 2π 触发；判据是「扰动是否盖住目标零多普勒窗」——"
    f"盖住则 corr {m_c['corr']:.2f}（只能自聚焦 / 换段），不盖住则 corr {m_o['corr']:.2f}（不受影响）。")
log("  F. ③→④ 的两把尺（同一残余，两种量纲）——")
log(f"     χ 无关（垂直）通道：corr = 0.5 ⇔ C1 ≈ 0.9×2π（不补偿 {C1_Z_NC_05/R2_LO:.2f}×2π、"
    f"补偿后 {K_LAM*S_Z*EPS_Z_05*T_WIN/R2_LO:.2f}×2π）→ 与 #18 的 R2（2π–3π）一致。")
log(f"     χ 相关（roll）通道：corr = 0.5 ⇔ C1 ≈ {C1_NC_05/R2_LO:.2f}×2π（不补偿，含截断曲率）"
    f" vs ≈ {K_LAM*S_GAM*EPS_ATT_05*DEG*T_WIN/R2_LO:.2f}×2π（补偿后只剩斜坡）—— 差 "
    f"{(K_LAM*S_GAM*EPS_ATT_05*DEG*T_WIN)/C1_NC_05:.1f}×。")
log("     → 所以「一个相位数 + 一个门限」判不了 roll 通道；④ 必须成像级读（这正是本票的端点）。")

# ================================================================ 11. 图
log("\n--- §11 图 ---")


def fig_system() -> None:
    """系统模型：三维场景（AMCS）+ 闭环四段。"""
    fig = plt.figure(figsize=(13.8, 5.8))
    ax = fig.add_subplot(1, 2, 1, projection="3d")
    kzx = 25                                      # 横向放大倍数（示意，非等比例）
    ax.add_collection3d(Poly3DCollection(
        [[(-40, -L_ILLUM / 2, H_P), (40, -L_ILLUM / 2, H_P),
          (40, L_ILLUM / 2, H_P), (-40, L_ILLUM / 2, H_P)]],
        facecolor="#d8e6d8", alpha=0.30, edgecolor="none"))
    ax.plot([0, 0], [-L_ILLUM / 2, L_ILLUM / 2], [0, 0], "-", color="#1a5ab0",
            lw=1.8, label="航线（v_a = 41.67 m/s）")
    ax.quiver(0, L_ILLUM / 5, 0, 0, L_ILLUM / 9, 0, color="#1a5ab0", lw=2)
    v_jet = np.array([[1, 0, 0], [-.7, .12, 0], [-.7, -.12, 0], [-.15, 0, 0],
                      [-.45, .8, 0], [-.45, -.8, 0], [-.6, 0, 0], [-.9, .38, 0],
                      [-.9, -.38, 0], [-.55, 0, 0], [-.9, 0, .4], [-.9, 0, 0]])
    v_jet = np.c_[-v_jet[:, 1], v_jet[:, 0], v_jet[:, 2]] * (0.008 * H_P)
    v_jet[:, 1] += L_ILLUM / 4
    for tri in ([0, 1, 2], [3, 4, 5], [6, 7, 8], [9, 10, 11]):
        ax.add_collection3d(Poly3DCollection([v_jet[tri]], facecolor="#33475b",
                                             alpha=0.9, edgecolor="#1a2530"))
    z_arr = 80                                    # 阵列画在平台下方 80 m（否则被机身遮住）(m)
    ax.plot(X_V * kzx, np.zeros(X_V.size), np.full(X_V.size, z_arr), ".", color="#8c4db3",
            ms=4, label="576 VPC（跨航迹阵列，x 放大 25×，画在平台下 80 m）")
    ax.plot([0, 0], [Y_T - L_E / 2, Y_T + L_E / 2], [z_arr, z_arr], "-", color="#8c4db3",
            lw=6.0, label="4 m 机上求和窗 W（图中长约 4 m）")
    ax.plot([X_T * kzx], [Y_T], [Z_T], "p", ms=15, mfc="#e6402a", mec="k", label="点目标")
    ax.plot([0, X_T * kzx], [0, Y_T], [0, Z_T], "-", color="#d94029", lw=1.5, label="斜距视线")
    ax.plot([0, 0, 0], [0, 0, 0], [0, H_P, H_P], "--", color="#666666", lw=1.1)
    ax.plot([0, X_T * kzx], [Y_T, Y_T], [0, 0], "--", color="#666666", lw=1.1,
            label="高度 / 地距辅助线")
    ax.text(12, L_ILLUM / 4.5, -200, "飞机（图标放大）", fontsize=8)
    ax.text(X_T * kzx - 40, Y_T + 40, Z_T + 700, "目标（x 放大 25×）", fontsize=8)
    ax.text(8, Y_T + 10, 420, "W = 4.00 m", fontsize=8, color="#8c4db3")
    ax.set_xlabel("x 跨航迹 (m，放大 25×)")
    ax.set_ylabel("y 方位 (m)")
    ax.set_zlabel("z 斜距 (m)")
    ax.set_xlim(-190, 90)
    ax.set_ylim(-L_ILLUM / 2, L_ILLUM / 2)
    ax.set_zlim(H_P, 0)
    ax.view_init(18, -70)
    ax.set_title("(a) AMCS 系统模型：W 波段波束指向 × 4 m 求和窗 × 576 VPC", fontsize=10)
    ax.legend(fontsize=6.8, loc="upper left")

    ax2 = fig.add_subplot(1, 2, 2)
    ax2.axis("off")
    boxes = [
        (0.02, 0.82, "① 惯导精度 / 上送率", "ε_γ̇, ε_ż, Δt  →  带内 Ⅰ / 带外 Ⅱ,Ⅲ"),
        (0.02, 0.62, "② 补偿量（窗内 3–4 实系数）", "δc = (2π/λ)·S_q^eff·ε·T_win/2"),
        (0.02, 0.42, "③ 补偿后残留", "C1  vs  π/8（可忽略）/ 2π（粗图不裂）"),
        (0.02, 0.22, "④ 散焦（成像级读数）", "corr / 主瓣增宽 / 峰值偏移"),
        (0.36, 0.02, "还差多少精度（反推）",
         f"corr ≥ 0.5 → ε_γ̇ ≤ {EPS_ATT_05:.1f} °/s，ε_ż ≤ {EPS_Z_05*1e3:.0f} mm/s"),
    ]
    for x0, y0, t1, t2 in boxes:
        ax2.add_patch(plt.Rectangle((x0, y0), 0.52, 0.15, fc="#eef3fa", ec="#1a5ab0", lw=1.2))
        ax2.text(x0 + 0.26, y0 + 0.102, t1, ha="center", fontsize=9.5, weight="bold")
        ax2.text(x0 + 0.26, y0 + 0.042, t2, ha="center", fontsize=7.4, color="#333333")
    for y0 in (0.82, 0.62, 0.42):
        ax2.annotate("", xy=(0.28, y0 - 0.05), xytext=(0.28, y0),
                     arrowprops=dict(arrowstyle="-|>", color="#1a5ab0", lw=1.4))
    ax2.annotate("", xy=(0.62, 0.18), xytext=(0.30, 0.22),
                 arrowprops=dict(arrowstyle="-|>", color="#d94029", lw=1.6,
                                 connectionstyle="arc3,rad=0.30"))
    ax2.text(0.60, 0.90, f"低频 → 惯导 / 姿态\n高频 → 残余自聚焦\n分界 f_eff ≈ {F_EFF_IMG_C4:.1f} Hz"
             "\n（成像级，corr = 0.5）", fontsize=8.0, color="#d94029", va="top", ha="left")
    ax2.text(0.60, 0.58, "粗图只认「窗内残余」，\n不认幅度或频率单轴：\n①③ 给相位级，④ 给成像级。",
             fontsize=7.6, color="#333333", va="top", ha="left")
    ax2.set_xlim(0, 1.02)
    ax2.set_ylim(0, 1)
    ax2.set_title("(b) 闭环四段：每段的输入 → 输出 → 判据", fontsize=10)
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, "t35_系统模型.png"), dpi=150)
    plt.close(fig)


def fig_loop() -> None:
    """闭环四段：段①→③ 的档位梯 / 段③→④ 的两把尺 / 段④→反推。"""
    fig, axes = plt.subplots(1, 3, figsize=(14.6, 4.5))

    ax = axes[0]
    rel = np.logspace(-1, 2, 60)                     # ε / ε_门限档（无量纲）
    ax.loglog(rel, rel * R1, "-", color="#d94029", lw=1.8, label="姿态 Ⅰ：C1 = (2π/λ)S_γ^eff·ε·T")
    ax.loglog(rel, rel * R1, "--", color="#1a5ab0", lw=1.4, label="垂直 Ⅰ：同式（斜率同为 1）")
    for yv, lb, ls in ((R1, "π/8 可忽略", ":"), (R2_LO, "2π 粗图不裂", "-."),
                       (R2_HI, "3π 上界", "-.")):
        ax.axhline(yv, ls=ls, color="#555555", lw=1.0)
        ax.text(rel[0] * 1.05, yv * 1.08, lb, fontsize=7.5, color="#555555")
    gate_ratio = [1.0, EPS_ATT_RUN / EPS_ATT_GATE, EPS_ATT_MOB / EPS_ATT_GATE]
    gate_name = ["门限档", "#18 裂化点", "机动包络"]
    ax.plot(gate_ratio, [r * R1 for r in gate_ratio], "o", ms=7, color="#d94029", zorder=4)
    for gr, gn in zip(gate_ratio, gate_name):
        ax.annotate(f"{gn}\n({gr:.1f}×)", (gr, gr * R1), fontsize=7, xytext=(6, -14),
                    textcoords="offset points")
    ax.set_xlabel("ε / ε_门限档（门限档 = 0.080 °/s / 1.04 mm/s）")
    ax.set_ylabel("补偿后残余 C1 (rad)")
    ax.set_title("(a) ① → ② → ③：精度档 → 系数误差 → 残留")
    ax.grid(True, which="both", alpha=0.3)
    ax.legend(fontsize=7.5, loc="upper left")

    ax = axes[1]
    ax.plot(c1_nc, corr_nc, "o-", color="#d94029", ms=4, label="① 不补偿 · roll（曲率型）")
    ax.plot(c1_nz, corr_nz, "v--", color="#e0803a", ms=4, label="② 不补偿 · 垂直（斜坡型）")
    ax.plot(c1_ep, corr_ep, "s-", color="#1a5ab0", ms=4, label="③ 补偿 4 块 · ε_γ̇（斜坡型）")
    ax.plot(c1_ez, corr_ez, "^--", color="#8c4db3", ms=4, label="④ 补偿 3 块 · ε_ż（斜坡型）")
    ax.axhline(CORR_05, ls="--", color="#33994d", lw=1.4)
    ax.text(1.2e-1, CORR_05 + 0.03, "corr = 0.5（#34 粗图口径）", fontsize=7.2, color="#33994d")
    for xv, lb in ((R1, "π/8"), (R2_LO, "2π"), (R2_HI, "3π")):
        ax.axvline(xv, ls=":", color="#999999", lw=1.0)
        ax.text(xv * 1.06, 0.02, lb, fontsize=7.5, color="#777777")
    ax.set_xscale("log")
    ax.set_xlim(5e-2, 3e3)
    ax.set_ylim(-0.05, 1.05)
    ax.set_xlabel("残余 C1 (rad，全驻留最坏窗)")
    ax.set_ylabel("复相关 corr")
    ax.set_title("(b) ③ → ④：同一 C1 量纲，四条分支斜率各不相同")
    ax.grid(True, which="both", alpha=0.3)
    ax.legend(fontsize=7.4, loc="lower left")

    ax = axes[2]
    ax.loglog(rate_att, np.clip(corr_nc, 1e-3, None), "o-", color="#d94029",
              label="不补偿 · roll γ̇ 扫描")
    ax.loglog(rate_z * S_Z / S_GAM * 180 / math.pi, np.clip(corr_nz, 1e-3, None), "v--",
              color="#e0803a", label="不补偿 · 垂直 ż 扫描（折成等效 roll 率）")
    ax.loglog(eps_att, np.clip(corr_ep, 1e-3, None), "s-", color="#1a5ab0",
              label="补偿 4 块 · ε_γ̇ 扫描")
    ax.loglog([EPS_Z_05 * S_Z / S_GAM * 180 / math.pi], [CORR_05], "*", ms=15,
              color="#8c4db3",
              label=f"补偿 3 块：ε_ż = {EPS_Z_05*1e3:.0f} mm/s（等效 roll 率 "
                    f"{EPS_Z_05*S_Z/S_GAM*180/math.pi:.2f} °/s）处 corr = 0.5")
    ax.axhline(CORR_05, ls="--", color="#33994d", lw=1.4)
    for xv, lb in ((EPS_ATT_GATE, "0.080 °/s 门限档"), (EPS_ATT_MOB, "6.283 °/s 包络")):
        ax.axvline(xv, ls=":", color="#555555")
        ax.text(xv * 1.05, 0.35, lb, fontsize=7.2, rotation=90)
    ax.set_xlabel("速率量（统一折成等效 roll 角速率，°/s）")
    ax.set_ylabel("复相关 corr")
    ax.set_title("(c) ④ → 「还差多少精度」：不补偿 vs 补偿后")
    ax.grid(True, which="both", alpha=0.3)
    ax.legend(fontsize=7, loc="upper right")
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, "t35_闭环四段.png"), dpi=150)
    plt.close(fig)


def fig_images() -> None:
    """粗图四例：理想 / 不补偿（机动包络）/ 补偿后（完整）/ 通道Ⅲ 振动。"""
    picks = [
        ("理想（无残余）", REF_IMG),
        ("不补偿 · roll 1°@1 Hz（机动包络，最坏相位）",
         run_worst({"a_roll": A_ATT_MOB * DEG}, ())[0]),
        ("补偿 4 块 · roll 1°@1 Hz + ε 0.080 °/s",
         run_worst({"a_roll": A_ATT_MOB * DEG,
                    "eps_roll": EPS_ATT_GATE * DEG}, BLK_ATT)[0]),
        ("补偿 4 块 · 真振动 0.05°@100 Hz（通道Ⅲ）",
         run_worst({"vib_roll": A_ATT_VIB * DEG, "f_vib": F_ATT_VIB}, BLK_ATT)[0]),
    ]
    fig, axes = plt.subplots(1, 4, figsize=(15.4, 4.2))
    for ax, (ttl, img) in zip(axes, picks):
        a = np.abs(img)
        db = 20 * np.log10(np.maximum(a / a.max(), 1e-6))
        im = ax.imshow(db.T, origin="lower", extent=[X_G[0], X_G[-1], Y_G[0], Y_G[-1]],
                       aspect="auto", cmap="turbo", vmin=-40, vmax=0)
        m = img_metrics(img, REF_IMG)
        ax.plot(X_T, Y_T, "w+", ms=11, mew=1.4)
        ax.set_title(f"{ttl}\ncorr = {m['corr']:.3f}，Δpeak = ({m['dx']:+.1f}, {m['dy']:+.1f}) m",
                     fontsize=8.4)
        ax.set_xlabel("跨航迹 x (m)")
        ax.set_xlim(-40, 40)
        ax.set_ylim(-12, 12)
    axes[0].set_ylabel("方位 y (m)")
    fig.colorbar(im, ax=axes, shrink=0.8, label="归一化 (dB)")
    fig.suptitle("不补偿粗图 vs 补偿后粗图（-5 m 点目标；白十字 = 真值；各图按自身峰值归一化；"
                 "第 2 幅的峰值已被推出视场）", fontsize=10.0, y=1.03)
    fig.savefig(os.path.join(OUT, "t35_粗图四例.png"), dpi=150, bbox_inches="tight")
    plt.close(fig)


def fig_band() -> None:
    """分工线与上送率。"""
    fig, axes = plt.subplots(1, 2, figsize=(11.6, 4.3))
    ax = axes[0]
    ax.semilogx(f_scan, corr_nc_f, "o-", color="#d94029", label="不补偿")
    ax.semilogx(f_scan, corr_c4_f, "s-", color="#1a5ab0", label="补偿 4 块")
    ax.axhline(CORR_05, ls="--", color="#33994d", lw=1.4)
    for xv, lb, col in ((F_EFF_IMG_NC, "f_eff 不补偿（成像级）", "#d94029"),
                        (F_EFF_IMG_C4, "f_eff 4 块（成像级）", "#1a5ab0"),
                        (1.581, "#39 f_eff（残余 2π）", "#555555"),
                        (0.386, "#39 f_eff（残余 π/8）", "#555555")):
        if not math.isnan(xv):
            ax.axvline(xv, ls=":", color=col, lw=1.2)
            ax.text(xv * 1.04, 0.05, lb, fontsize=7.0, rotation=90, color=col)
    ax.set_xlabel("运动频率 f (Hz)（roll 1° 定幅）")
    ax.set_ylabel("复相关 corr")
    ax.set_title("(a) 分工线取 f_eff：判据口径不同，f_eff 就不同")
    ax.grid(True, which="both", alpha=0.3)
    ax.legend(fontsize=8, loc="lower left")
    ax.set_ylim(-0.05, 1.05)

    ax = axes[1]
    ax.semilogx(np.array(dt_list) * 1e3, corr_dt, "o-", color="#1a5ab0", label="corr（左轴）")
    ax.set_xlabel("上送间隔 Δt (ms)")
    ax.set_ylabel("复相关 corr", color="#1a5ab0")
    ax.set_ylim(0.98, 1.004)
    ax.axhline(CORR_05, ls="--", color="#33994d", lw=1.2)
    ax.axvline(24, ls=":", color="#d94029")
    ax.text(24 * 1.06, 0.983, "Δt = T_win/4（N = q）", fontsize=7.4, color="#d94029")
    ax2 = ax.twinx()
    ax2.loglog(np.array(dt_list) * 1e3, c1_dt, "s--", color="#d94029", label="C1（右轴，log）")
    ax2.set_ylabel("残余 C1 (rad)", color="#d94029")
    ax.set_title("(b) 成像读数与 Δt 无关；C1 的放大只是窗内常数项")
    ax.grid(True, which="both", alpha=0.3)
    h1, l1 = ax.get_legend_handles_labels()
    h2, l2 = ax2.get_legend_handles_labels()
    ax.legend(h1 + h2, l1 + l2, fontsize=7.6, loc="center left")
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, "t35_带宽与上送率.png"), dpi=150)
    plt.close(fig)


fig_system()
fig_loop()
fig_images()
fig_band()
log("  已写：t35_系统模型.png / t35_闭环四段.png / t35_粗图四例.png / t35_带宽与上送率.png")

log("\n=== 收尾：端点结论 + 差多少倍 + 差在哪一项 ===")
log(f"  端点：不补偿 + 现有惯导 / 飞机精度 **出不了粗图** —— roll 在 γ̇ ≈ {RATE_NC_05:.2f} °/s、"
    f"垂直在 ż ≈ {RATE_Z_NC_05*1e3:.1f} mm/s 就跌破 corr = 0.5；")
log(f"        机动包络（6.283 °/s / 3.14 m/s）分别高 {EPS_ATT_MOB/RATE_NC_05:.0f}× / "
    f"{EPS_Z_MOB/RATE_Z_NC_05:.0f}×。")
log("  差在哪一项：**垂直位置 z**（主项，96 ms 窗内敏感度是 x 的 775×）> **roll 跨航迹斜坡 χ**；"
    "yaw / pitch 可忽略。")
log(f"  补偿后：ε 可放到 {EPS_ATT_05:.1f} °/s（姿态，门限档 {EPS_ATT_05/EPS_ATT_GATE:.0f}×）/ "
    f"{EPS_Z_05*1e3:.0f} mm/s（垂直，{EPS_Z_05/EPS_Z_GATE:.0f}×）仍保住 corr ≥ 0.5；")
log(f"        但「垂直 1 Hz / 0.5 m」这一档受限于基函数截断（5 块仍 7.05 rad），要 τ³ / 更窄窗 / 自聚焦。")
log("  成像级读数跑在**本机 Python 链**（NumPy 重实现 #34 的粗图链；§2 用 #34 的 MATLAB 实跑读数校验通过，"
    "峰值与两向 -3 dB 宽差 < 1%）。")
log("  相位级读数（②③）由 #38 / #39 的闭式给出，本文件只按同一口径复算并对账（门限档 π/8 逐位复现）。")
log(f"\n结果已写入 {OUT}")

_dump_log()
print("\n".join(LINES))
