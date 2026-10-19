# -*- coding: utf-8 -*-
"""
生成仿真报告补充分析图（不修改 MATLAB 主脚本）：
  04_三维点云三视图.png   由 三维分维处理结果.mat 的 cube 计算三个正交最大投影
  05_PRF可行区间.png      发射遮蔽（收发同频分时/接收静默）约束下的 PRF 可行区间
  06_近似项相位误差预算.png 各模型近似项引入的相位误差与分层口径 R1/R3 对照
运行： python make_report_figs_extra.py
"""
import os
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
import h5py

plt.rcParams["font.sans-serif"] = ["Microsoft YaHei", "SimHei", "DejaVu Sans"]
plt.rcParams["axes.unicode_minus"] = False
plt.rcParams["font.size"] = 10.5
plt.rcParams["figure.dpi"] = 130

HERE = os.path.dirname(os.path.abspath(__file__))    # output/仿真报告/simulation_report
REPORT_DIR = os.path.dirname(HERE)                   # output/仿真报告
ROOT = os.path.dirname(REPORT_DIR)                   # output（.mat 与图件的公共父目录）
FIGDIR = os.path.join(HERE, "figs")
os.makedirs(FIGDIR, exist_ok=True)

# ---------------------------------------------------------------- 通用常量
C0 = 299792458.0          # 真空光速 (m/s)
FC = 93.6e9               # 载频 (Hz)
LAMBDA = C0 / FC          # 波长 (m)
HP = 5000.0               # 平台高度 (m)
TP = 5.0e-6               # 脉宽 (s)
BR = 800e6                # 调频带宽 (Hz)
KR = BR / TP              # 调频斜率 (Hz/s)
FS = 200e6                # 拍频采样率 (Hz)
NB = 1001                 # 拍频采样点数
LSAR = 12.0               # 合成孔径 (m)
LV = 1.4975               # 虚拟孔径 (m)
VA = 41.6666667           # 平台速度 (m/s)
TAU = 2 * HP / C0         # 5 km 双程时延 (s)


def mip_db(cube, axis, floor=-40.0):
    """沿 axis 取最大幅度投影，并按全局峰值归一化为 dB。"""
    mag = np.max(np.abs(cube), axis=axis)
    peak = np.max(np.abs(cube))
    db = 20 * np.log10(np.maximum(mag / peak, 10 ** (floor / 20)))
    return np.maximum(db, floor)


# ---------------------------------------------------------------- 图：三视图
def fig_three_views():
    with h5py.File(os.path.join(ROOT, "simulation_output_matlab",
                                "三维分维处理结果.mat"), "r") as f:
        cube = f["cube"][...]                      # (h, y, x) 复数
        cube = (cube["real"] + 1j * cube["imag"]).transpose(2, 1, 0)   # -> (x, y, h)
        x = f["x_3"][...].ravel()
        y = f["y_3"][...].ravel()
        h = f["h_gate"][...].ravel()
        tgt = f["tgt_3"][...]                      # (4, n) -> [x, y, h, amp]

    xy = mip_db(cube, 2)                           # 沿 h 投影 -> (x, y)
    xh = mip_db(cube, 1)                           # 沿 y 投影 -> (x, h)
    yh = mip_db(cube, 0)                           # 沿 x 投影 -> (y, h)

    fig, ax = plt.subplots(1, 3, figsize=(14.5, 4.3))
    ext_xy = [x[0], x[-1], y[0], y[-1]]
    ext_xh = [x[0], x[-1], h[0], h[-1]]
    ext_yh = [y[0], y[-1], h[0], h[-1]]

    m0 = ax[0].imshow(xy.T, origin="lower", extent=ext_xy, aspect="auto",
                      cmap="turbo", vmin=-40, vmax=0)
    ax[0].plot(tgt[0, :], tgt[1, :], "w*", ms=11, mec="k", mew=0.6,
               label="真实目标")
    ax[0].set_xlabel("方位向 x (m)")
    ax[0].set_ylabel("距离向 y (m)")
    ax[0].set_title("(a) 沿高度向最大投影")
    ax[0].set_xlim(-6, 6); ax[0].set_ylim(-22, 22)
    ax[0].legend(loc="upper right", fontsize=9)

    ax[1].imshow(xh.T, origin="lower", extent=ext_xh, aspect="auto",
                 cmap="turbo", vmin=-40, vmax=0)
    ax[1].plot(tgt[0, :], tgt[2, :], "w*", ms=11, mec="k", mew=0.6)
    ax[1].set_xlabel("方位向 x (m)")
    ax[1].set_ylabel("高度 h (m)")
    ax[1].set_title("(b) 沿距离向最大投影")
    ax[1].set_xlim(-6, 6); ax[1].set_ylim(h[0], h[-1])

    im = ax[2].imshow(yh.T, origin="lower", extent=ext_yh, aspect="auto",
                      cmap="turbo", vmin=-40, vmax=0)
    ax[2].plot(tgt[1, :], tgt[2, :], "w*", ms=11, mec="k", mew=0.6)
    ax[2].set_xlabel("距离向 y (m)")
    ax[2].set_ylabel("高度 h (m)")
    ax[2].set_title("(c) 沿方位向最大投影")
    ax[2].set_xlim(-22, 22); ax[2].set_ylim(h[0], h[-1])

    for a in ax:
        a.grid(alpha=0.25)
    cb = fig.colorbar(im, ax=ax, fraction=0.025, pad=0.015)
    cb.set_label("归一化幅度 (dB)")
    fig.suptitle("图 5-2  三维体数据沿三个正交方向的最大投影（-10 dB 目标清晰可辨）",
                 fontsize=12, y=1.02)
    fig.savefig(os.path.join(FIGDIR, "04b_三维点云三视图.png"),
                bbox_inches="tight")
    plt.close(fig)


# ---------------------------------------------------------------- 图：PRF 可行区间
def fig_prf():
    prf = np.linspace(10e3, 100e3, 9001)
    pri = 1.0 / prf
    # 回波（跨度 Tp）相对本脉冲起点的到达时刻
    t0 = np.mod(TAU, pri)
    ok = (t0 >= TP) & (t0 + TP <= pri)
    # 若接收在发射段 [0, Tp] 静默，则回波 [t0, t0+Tp] 未被遮蔽的时长
    win = np.maximum(0.0, np.minimum(t0 + TP, pri) - np.maximum(t0, TP))

    fig, ax = plt.subplots(2, 1, figsize=(9.2, 6.6), sharex=True,
                           gridspec_kw=dict(height_ratios=[1.05, 1.0]))

    ax[0].fill_between(prf / 1e3, 0, 1, where=ok, color="#4c9a52",
                       alpha=0.35, step="mid", label="完全可观测（无发射遮蔽）")
    ax[0].fill_between(prf / 1e3, 0, 1, where=~ok, color="#c0504d",
                       alpha=0.28, step="mid", label="回波落入发射静默段")
    for f0, col, lab, ha, dx in [(66.0, "#c0504d", "设计 PRF 66 kHz", "left", 0.8),
                                 (54.4, "#e69138", "方案表值 54.4 kHz", "right", -0.8)]:
        ax[0].axvline(f0, color=col, ls="--", lw=1.4)
        ax[0].text(f0 + dx, 0.06, lab, color=col, ha=ha, va="bottom",
                   fontsize=9)
    ax[0].set_ylim(0, 1.0)
    ax[0].set_yticks([])
    ax[0].set_ylabel("时序可用性")
    ax[0].set_title("PRF 可行区间：双程时延 %.2f $\\mu$s、脉宽 %.0f $\\mu$s"
                    % (TAU * 1e6, TP * 1e6), fontsize=10.5)
    ax[0].legend(loc="lower right", fontsize=9, ncol=1)

    ax[1].plot(prf / 1e3, win * 1e6, color="#2f5597", lw=1.6)
    ax[1].axhline(TP * 1e6, color="k", ls=":", lw=1.2)
    ax[1].text(12, TP * 1e6 + 0.08, "完整脉宽 %.0f $\\mu$s" % (TP * 1e6),
               fontsize=9)
    ax[1].axvline(66.0, color="#c0504d", ls="--", lw=1.4)
    ax[1].annotate("66 kHz：仅剩 %.2f $\\mu$s" % 3.05, xy=(66, 3.05),
                   xytext=(70, 1.2), fontsize=9, color="#c0504d",
                   arrowprops=dict(arrowstyle="->", color="#c0504d", lw=1.1))
    ax[1].set_xlabel("脉冲重复频率 PRF (kHz)")
    ax[1].set_ylabel("未被遮蔽的脉宽 ($\\mu$s)")
    ax[1].set_ylim(0, 5.6)
    ax[1].grid(alpha=0.3)
    ax[1].set_title("发射静默假设下可用的相干观测窗长度", fontsize=10.5)

    fig.suptitle("图 6-2  PRF 与收发时序相容性分析（假设接收在发射段静默）",
                 fontsize=12, y=0.995)
    fig.tight_layout(rect=[0, 0, 1, 0.95])
    fig.savefig(os.path.join(FIGDIR, "05_PRF可行区间.png"), bbox_inches="tight")
    plt.close(fig)


# ---------------------------------------------------------------- 图：相位误差预算
def fig_error_budget():
    items = [
        ("停走近似残差\n(脉冲内二次项)", 1.0e-3, True),
        ("跨航迹阵列二次相位\n(散焦分量，已去线性)", 0.22, False),
        ("双基地\u2192单基地残差\n($\\Delta^2/4R$，$\\Delta\\leq1.5$ m)", 0.221, False),
        ("方位向二次相位\n($x_p=6$ m)", 14.12, True),
        ("残余视频相位 RVP\n($\\Delta R=-3$ m)", 671.0, True),
    ]
    labels = [it[0] for it in items]
    vals = np.array([it[1] for it in items])
    comp = np.array([it[2] for it in items])

    fig, ax = plt.subplots(figsize=(9.6, 5.0))
    ypos = np.arange(len(items))
    colors = ["#4c9a52" if c else "#c0504d" for c in comp]
    ax.barh(ypos, vals, color=colors, alpha=0.82, log=True, height=0.62)
    ax.axvline(np.pi / 8, color="#2f5597", ls=":", lw=1.5)
    ax.text(np.pi / 8 * 0.90, -0.62,
            r"R1 $\pi/8\approx0.393$ rad",
            fontsize=9.5, ha="right", va="center", color="#2f5597")
    ax.axvline(np.pi / 2, color="k", ls="--", lw=1.5)
    ax.text(np.pi / 2 * 1.10, -0.62,
            r"ADR-0001 静态门限 $\pi/2\approx1.571$ rad",
            fontsize=9.5, ha="left", va="center")
    ax.set_ylim(-0.9, len(items) - 0.35)
    for i, (v, c) in enumerate(zip(vals, comp)):
        ax.text(v * 1.25, i, ("%.3g rad" % v) + ("（已补偿）" if c else "（未建模）"),
                va="center", fontsize=9)
    ax.set_yticks(ypos)
    ax.set_yticklabels(labels, fontsize=9.5)
    ax.set_xlabel("相位误差幅值 (rad，对数坐标)")
    ax.set_xlim(5e-4, 1e4)
    ax.grid(axis="x", alpha=0.3)
    ax.set_title("各模型近似项的相位误差与分层口径对照\n"
                 "（点线 R1 $\pi/8$ 可忽略档；虚线 ADR-0001 静态门限 $\pi/2$；绿色=已补偿/可忽略；红色=未建模或必须补偿）", fontsize=11.5)
    fig.tight_layout()
    fig.savefig(os.path.join(FIGDIR, "06_近似项相位误差预算.png"),
                bbox_inches="tight")
    plt.close(fig)


if __name__ == "__main__":
    fig_three_views()
    fig_prf()
    fig_error_budget()
    print("补充图件已写入：", FIGDIR)
