# -*- coding: utf-8 -*-
"""
阵元方向图与阵列因子校验（对应 sim2_mimo_20and15mm_test.m 的 5 张图，重绘为规范图件）
生成：
  07_阵列布阵对比.png       布阵方法1 / 方法2 的收发阵元与等效相位中心
  08_等效阵元间隔.png       两种布阵的等效阵元间隔分布
  09_单元方向图.png         子阵单元（9 mm 孔径，Taylor -30 dB）一程方向图
  10_阵因子.png             两程阵因子（0° / 11°），标注满幅栅瓣
  11_两程阵列俯仰方向图.png 单元方向图 x 阵因子（0° / 11°），标注栅瓣抑制与 3 dB 宽度
模型与参数与 sim2 脚本一致：等效相位中心 (tx+rx)/2，两程相位 2*kc，
阵列加权 sqrt-Hann（按阵元空间位置），子阵单元 Taylor(4,-30 dB)。
主结果按报告口径取 f = 93.6 GHz；同时输出 sim2 原参数（93 GHz、按序号加窗）的复现值。
"""
import os
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from scipy.signal import windows, find_peaks

plt.rcParams["font.sans-serif"] = ["Microsoft YaHei", "SimHei", "DejaVu Sans"]
plt.rcParams["axes.unicode_minus"] = False
plt.rcParams["font.size"] = 10.5
plt.rcParams["figure.dpi"] = 130

HERE = os.path.dirname(os.path.abspath(__file__))
FIGDIR = os.path.join(HERE, "figs")
os.makedirs(FIGDIR, exist_ok=True)

c0 = 3e8
H = 5000.0

# 收发阵元位置（方案表6-1~6-4）
rx = np.arange(0, 24) * 0.060                                   # 接收阵元 24 个，60 mm
tx1 = np.array([-0.140, -0.120, -0.100, -0.075, -0.055, -0.035, -0.010, 0.010,
                0.030, 0.055, 0.075, 0.095, 1.300, 1.320, 1.340, 1.365,
                1.385, 1.405, 1.430, 1.450, 1.470, 1.495, 1.515, 1.535])   # 表6-2 方法1
tx2 = np.array([-0.115, -0.100, -0.085, -0.070, -0.050, -0.035, -0.020, -0.005,
                0.015, 0.030, 0.045, 0.060, 1.325, 1.340, 1.355, 1.370,
                1.390, 1.405, 1.420, 1.435, 1.455, 1.470, 1.485, 1.500])   # 表6-4 方法2

# 子阵单元方向图模型（sim2：9 mm 孔径，Taylor 4,-30 dB）
xp0 = np.arange(-4.5, 4.5 + 1e-9, 0.1) * 1e-3
I0 = windows.taylor(len(xp0), 4, 30)


def pc_of(tx):
    p = np.sort(((tx[:, None] + rx[None, :]) / 2).ravel())
    return p


def elem_pattern(az_deg, fc):
    ph = -1j * 2 * np.pi * fc / c0 * np.outer(np.sin(np.radians(az_deg)), xp0)
    return np.abs(np.exp(ph) @ I0)


def af_pattern(pc, az_deg, az0, fc, win="pos"):
    kc = 2 * np.pi * fc / c0
    if win == "pos":
        w = (0.5 - 0.5 * np.cos(2 * np.pi * (pc - pc.min()) / (pc.max() - pc.min()))) ** 0.5
    else:
        w = np.hanning(len(pc)) ** 0.5
    st = w * np.exp(1j * 2 * kc * pc * np.sin(np.radians(az0)))
    return np.abs(np.exp(-1j * 2 * kc * np.outer(np.sin(np.radians(az_deg)), pc)) @ st)


def two_way_3db(pc, az0, fc):
    az = np.arange(az0 - 3, az0 + 3 + 1e-9, 0.0002)
    af = af_pattern(pc, az, az0, fc)
    prod = af * elem_pattern(az, fc) ** 2
    db = 20 * np.log10(prod / prod.max())
    m = db >= -3
    w3 = az[m].max() - az[m].min()
    return w3, 2 * H * np.tan(np.radians(w3 / 2))


# ---------------------------------------------------------------- 图 5-5 布阵对比
def fig_layout():
    fig, ax = plt.subplots(figsize=(11.0, 3.6))
    for k, (tx, nm, col) in enumerate([(tx1, "布阵方法1（表6-2，阵列 1.675 m）", "#2f5597"),
                                       (tx2, "布阵方法2（表6-4，阵列 1.615 m）", "#c0504d")]):
        pc = pc_of(tx) - pc_of(tx).mean()
        yo = 0.022 * (1 if k == 0 else -1)
        ax.plot(tx, np.full_like(tx, yo), "*", color=col, ms=10,
                label=nm + " 发射阵元")
        ax.plot(rx - rx.mean(), np.full_like(rx, -yo), "o", color=col, ms=5,
                mfc="none", label=nm + " 接收阵元")
        ax.plot(pc, np.zeros_like(pc), ".", color=col, ms=2.2, alpha=0.55,
                label="等效相位中心（576）")
    ax.axhline(0, color="0.7", lw=0.8, zorder=0)
    ax.set_xlabel("跨航迹位置 $y$ (m)")
    ax.set_ylabel("显示偏移 (m，示意)")
    ax.set_title("图 5-5  两种布阵的收发阵元与等效相位中心（沿跨航迹方向）")
    ax.set_ylim(-0.05, 0.05)
    ax.legend(loc="center left", fontsize=8, ncol=1, framealpha=0.9)
    ax.grid(alpha=0.25)
    fig.tight_layout()
    fig.savefig(os.path.join(FIGDIR, "07_阵列布阵对比.png"), bbox_inches="tight")
    plt.close(fig)


# ---------------------------------------------------------------- 图 5-6 等效阵元间隔
def fig_spacing():
    fig, ax = plt.subplots(1, 2, figsize=(10.6, 3.7))
    for k, (tx, nm, col) in enumerate([(tx1, "方法1（L_v=1.5275 m）", "#2f5597"),
                                       (tx2, "方法2（L_v=1.4975 m）", "#c0504d")]):
        pc = np.sort(pc_of(tx)); pc -= pc.mean()
        d = np.diff(pc) * 1e3
        ax[0].plot(np.arange(1, len(pc)), d, ".", color=col, ms=4, label=nm)
        vals, cnt = np.unique(np.round(d, 2), return_counts=True)
        ax[1].plot(vals, cnt, "o-", color=col, ms=4, lw=1.2, label=nm)
    ax[0].axhline(3.2029 / 2 * 1e3, color="k", ls="--", lw=1.1,
                  label=r"半波长 $\lambda_c/2=1.60$ mm")
    ax[0].set_xlabel("等效阵元序号")
    ax[0].set_ylabel("相邻间隔 (mm)")
    ax[0].set_ylim(0, 11)
    ax[0].legend(fontsize=8)
    ax[0].grid(alpha=0.3)
    ax[0].set_title("(a) 相邻等效阵元间隔")
    ax[1].set_xlabel("间隔取值 (mm)")
    ax[1].set_ylabel("出现次数")
    ax[1].legend(fontsize=8)
    ax[1].grid(alpha=0.3)
    ax[1].set_title("(b) 间隔分布统计")
    fig.suptitle("图 5-6  等效相位中心的阵元间隔（稀疏布阵，间隔 > 半波长）", fontsize=11.5)
    fig.tight_layout(rect=[0, 0, 1, 0.94])
    fig.savefig(os.path.join(FIGDIR, "08_等效阵元间隔.png"), bbox_inches="tight")
    plt.close(fig)


# ---------------------------------------------------------------- 图 5-7 单元方向图
def fig_element():
    fc = 93.6e9
    az = np.arange(-60, 60.0001, 0.01)
    e = elem_pattern(az, fc); edb = 20 * np.log10(e / e.max())
    m = edb >= -3
    w3 = az[m].max() - az[m].min()
    fig, ax = plt.subplots(figsize=(7.2, 3.9))
    ax.plot(az, edb, color="#2f5597", lw=1.3, label="单元一程方向图")
    ax.axhline(-3, color="r", ls="--", lw=1.1, label="$-3$ dB")
    ax.set_ylim(-40, 2)
    ax.set_xlabel("俯仰角 (°)")
    ax.set_ylabel("归一化幅度 (dB)")
    ax.set_title("图 5-7  子阵单元一程方向图（9 mm 孔径，Taylor $\\bar n$=4、SLL $-$30 dB）\n"
                 "$-3$ dB 宽度 %.1f°" % w3, fontsize=11)
    ax.legend(loc="lower center", fontsize=9)
    ax.grid(alpha=0.3)
    fig.tight_layout()
    fig.savefig(os.path.join(FIGDIR, "09_单元方向图.png"), bbox_inches="tight")
    plt.close(fig)


# ---------------------------------------------------------------- 图 5-8 阵因子
def fig_af():
    fc = 93.6e9
    pc = np.sort(pc_of(tx2)); pc -= pc.mean()
    az = np.arange(-60, 60.0001, 0.005)
    fig, ax = plt.subplots(figsize=(9.8, 4.4))
    for az0, col in [(0, "#2f5597"), (11, "#c0504d")]:
        af = af_pattern(pc, az, az0, fc)
        db = 20 * np.log10(af / af.max())
        ax.plot(az, db, color=col, lw=1.0, label="波束指向 %d°" % az0)
        pk, _ = find_peaks(db, height=-3)
        gl = [p for p in pk if abs(az[p] - az0) > 0.5]
        gl = sorted(gl, key=lambda p: -db[p])[:2]
        for p in gl:
            ax.annotate("%.1f°" % az[p], (az[p], db[p]), fontsize=8, color=col,
                        xytext=(0, 8), textcoords="offset points", ha="center")
    ax.set_ylim(-70, 6)
    ax.set_xlim(-60, 60)
    ax.set_xlabel("俯仰角 (°)")
    ax.set_ylabel("归一化幅度 (dB)")
    ax.set_title("图 5-8  两程阵因子（方法2，按位置 sqrt-Hann 加权）\n"
                 "稀疏布阵的栅瓣在阵因子上为满幅（0 dB），角度标注为栅瓣位置", fontsize=11)
    ax.legend(loc="lower center", fontsize=9, ncol=2)
    ax.grid(alpha=0.3)
    fig.tight_layout()
    fig.savefig(os.path.join(FIGDIR, "10_阵因子.png"), bbox_inches="tight")
    plt.close(fig)


# ---------------------------------------------------------------- 图 5-9 两程阵列方向图
def fig_two_way():
    fc = 93.6e9
    pc = np.sort(pc_of(tx2)); pc -= pc.mean()
    az = np.arange(-60, 60.0001, 0.005)
    fig, ax = plt.subplots(1, 2, figsize=(12.6, 4.2),
                           gridspec_kw=dict(width_ratios=[1.15, 1.0]))
    info = []
    for az0, col in [(0, "#2f5597"), (11, "#c0504d")]:
        af = af_pattern(pc, az, az0, fc)
        prod = af * elem_pattern(az, fc) ** 2
        db = 20 * np.log10(prod / prod.max())
        ax[0].plot(az, db, color=col, lw=1.0, label="波束指向 %d°" % az0)
        # 在阵因子上找满幅栅瓣（AF 中为 0 dB），标出两程方向图在该角度的电平
        afdb = 20 * np.log10(af / af.max())
        pk, _ = find_peaks(afdb, height=-3)
        gl = [p for p in pk if abs(az[p] - az0) > 0.5]
        gl = sorted(gl, key=lambda p: -afdb[p])[:1]
        for p in gl:
            ax[0].annotate("%.1f° / %.1f dB" % (az[p], db[p]), (az[p], db[p]),
                           fontsize=8, color=col, xytext=(0, 7),
                           textcoords="offset points", ha="center")
        w3, res = two_way_3db(pc, az0, fc)
        info.append((az0, w3, res))
        # 局部放大
        azz = np.arange(az0 - 0.4, az0 + 0.4 + 1e-9, 0.0002)
        afz = af_pattern(pc, azz, az0, fc)
        prodz = afz * elem_pattern(azz, fc) ** 2
        dbz = 20 * np.log10(prodz / prodz.max())
        ax[1].plot(azz - az0, dbz, color=col, lw=1.2,
                   label="%d°：$-3$ dB 宽 %.4f° → %.2f m" % (az0, w3, res))
    ax[0].set_ylim(-80, 6)
    ax[0].set_xlim(-60, 60)
    ax[0].set_xlabel("俯仰角 (°)")
    ax[0].set_ylabel("归一化幅度 (dB)")
    ax[0].set_title("(a) 全角域：单元方向图把满幅栅瓣压到 $-36$~$-61$ dB")
    ax[0].legend(loc="lower center", fontsize=9, ncol=2)
    ax[0].grid(alpha=0.3)
    ax[1].axhline(-3, color="r", ls="--", lw=1.1, label="$-3$ dB")
    ax[1].set_ylim(-10, 2)
    ax[1].set_xlabel("相对波束指向的偏角 (°)")
    ax[1].set_ylabel("归一化幅度 (dB)")
    ax[1].set_title("(b) 主瓣局部放大：两程 3 dB 波束宽度")
    ax[1].legend(loc="lower center", fontsize=8.5)
    ax[1].grid(alpha=0.3)
    fig.suptitle("图 5-9  两程阵列俯仰方向图（单元方向图 × 阵因子，方法2，$f_c$=93.6 GHz）",
                 fontsize=11.5)
    fig.tight_layout(rect=[0, 0, 1, 0.94])
    fig.savefig(os.path.join(FIGDIR, "11_两程阵列俯仰方向图.png"), bbox_inches="tight")
    plt.close(fig)
    return info


if __name__ == "__main__":
    fig_layout()
    fig_spacing()
    fig_element()
    fig_af()
    info = fig_two_way()

    print("=== 两程阵列方向图（方法2，93.6 GHz，按位置加窗）===")
    for az0, w3, res in info:
        print("  指向 %2d°：3 dB 宽 %.4f° -> 地面分辨率 %.4f m" % (az0, w3, res))
    # sim2 原参数复现（方法1，93 GHz，按序号加窗）
    p1 = np.sort(pc_of(tx1)); p1 -= p1.mean()
    print("=== sim2 原参数复现（方法1，93 GHz，按序号加窗）===")
    for az0 in (0, 11):
        az = np.arange(az0 - 3, az0 + 3 + 1e-9, 0.0002)
        af = af_pattern(p1, az, az0, 93e9, win="idx")
        prod = af * elem_pattern(az, 93e9) ** 2
        db = 20 * np.log10(prod / prod.max())
        m = db >= -3
        w3 = az[m].max() - az[m].min()
        print("  指向 %2d°：3 dB 宽 %.4f° -> %.4f m" % (az0, w3, 2 * H * np.tan(np.radians(w3 / 2))))
    print("图件写入", FIGDIR)
