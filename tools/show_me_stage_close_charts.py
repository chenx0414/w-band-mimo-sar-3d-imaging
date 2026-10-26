#!/usr/bin/env python3
"""show-me 图表库：阶段收口汇报（仿真闭环）的 SVG exhibit。

版式与 `show_me_progress_charts.py` 同一套（学术三色、图左/解读右、viewBox 980×≈430、
关键数字直接标在图上）。数值出处逐条写在函数注释里，页脚再标一次。

本文件只画「已冻结的读数」——不在这里重算，也不插值补点：
两条缠绕线是闭式（∝ 段长），所有交点都是实测值。

刻度一律**显式给**（不交给 `frame()` 的自动 6 等分）：对数轴上自动刻度会打出
`0.00398107` 这种数，放映时没人读得出来。
"""
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from show_me_charts import frame, fs as _fs, poly  # noqa: E402

# ---------------------------------------------------------------- 学术三色 + 中性
C = {
    "primary": "#1F4E79",
    "accent": "#2E75B6",
    "alert": "#B3261E",
    "muted": "#5A6673",
    "rule": "#D6DEE6",
    "grid": "#EAEFF4",
    "ink": "#20303C",
    "focal": "#C8791B",
    "ok": "#1F7A3F",
}

# ---------------------------------------------------------------- 冻结读数
K_LAM = 2 * math.pi / 3.2029e-3     # 2π/λ (rad/m)，λ = 3.2029 mm
S_GAM = 1.4975                      # S_γ^eff = L_v (m/rad)，ADR-0006 §2
S_Z = 2.00                          # S_z 双程 (m/m)，ADR-0006 §1
R1 = math.pi / 8                    # 0.3927 rad
TWO_PI = 2 * math.pi                # 6.283 rad

T_WIN = 0.0960149                   # 96.01 ms，#38 §1
GATE_ATT = 0.0798                   # °/s，π/8 反解（ADR-0003 §3 的 0.080）
GATE_Z = 1.04e-3                    # m/s，同上
ENV_ATT = 6.2832                    # °/s，通用机动包络 1°@1 Hz
ENV_Z = 3.1416                      # m/s，垂直 0.5 m@1 Hz 峰值速度

W_MAIN, H_MAIN = 980, 430
SC = 1.30


def fs(v, scale=SC):
    return _fs(v, scale)


def _px(v, xlim, box, log=False):
    a, b = (math.log10(xlim[0]), math.log10(xlim[1])) if log else xlim
    v = math.log10(v) if log else v
    return box[0] + (v - a) / (b - a) * (box[2] - box[0])


def _py(v, ylim, box, log=False):
    a, b = (math.log10(ylim[0]), math.log10(ylim[1])) if log else ylim
    v = math.log10(v) if log else v
    return box[3] - (v - a) / (b - a) * (box[3] - box[1])


def _axis_x(o, ticks, xlim, box, scale, log=True):
    """显式刻度：ticks = [(值, 标签)]。"""
    for v, lab in ticks:
        px = _px(v, xlim, box, log)
        o.append(f'<line x1="{px:.1f}" y1="{box[1]}" x2="{px:.1f}" y2="{box[3]}" stroke="{C["grid"]}"/>')
        o.append(f'<line x1="{px:.1f}" y1="{box[3]}" x2="{px:.1f}" y2="{box[3] + 5}" '
                 f'stroke="{C["muted"]}" stroke-width="1"/>')
        o.append(f'<text x="{px:.1f}" y="{box[3] + 20}" font-size="{fs(11)}" fill="{C["muted"]}" '
                 f'text-anchor="middle" font-family="ui-monospace,monospace">{lab}</text>')


def _axis_y(o, ticks, ylim, box, scale, log=True):
    for v, lab in ticks:
        py = _py(v, ylim, box, log)
        o.append(f'<line x1="{box[0]}" y1="{py:.1f}" x2="{box[2]}" y2="{py:.1f}" stroke="{C["grid"]}"/>')
        o.append(f'<text x="{box[0] - 8}" y="{py + 4:.1f}" font-size="{fs(11)}" fill="{C["muted"]}" '
                 f'text-anchor="end" font-family="ui-monospace,monospace">{lab}</text>')


# ---------------------------------------------------------------- 封面：四段闭环
def chart_loop(scale=1.0):
    """惯导精度 → 补偿量 → 残余 → 散焦，四段各自的读数。

    出处：#38 §2（门限档 0.080 °/s / 1.04 mm/s）、#39 §3（δc₃ = 0.197 rad）、
    #39 §4（C1 = 1.00×π/8）、#35 §3（corr：不补偿 0.000 / 补偿后 0.988）、ADR-0011。
    """
    w, h = 980, 258
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="四段闭环">']
    stages = [
        ("① 惯导精度 / 上送率", ["0.080 °/s", "1.04 mm/s"], "能容忍 4.6 °/s · 14.7 mm/s", "门限档"),
        ("② 补偿量", ["δc₃ = 0.197 rad"], "窗内 3–4 个实系数", "系数误差"),
        ("③ 补偿后残余", ["C1 = 0.394 rad"], "= 1.00 × π/8", "相位"),
        ("④ 散焦", ["corr = 0.988"], "不补偿：0.000", "成像级"),
    ]
    bw, bh, y0, gap = 212, 106, 64, 30
    xs = [16 + i * (bw + gap) for i in range(4)]
    for i, (t1, vals, t3, tag) in enumerate(stages):
        x = xs[i]
        o.append(f'<rect x="{x}" y="{y0}" width="{bw}" height="{bh}" rx="7" fill="#F2F7FC" '
                 f'stroke="{C["accent"]}" stroke-width="1.4"/>')
        o.append(f'<text x="{x + bw / 2:.0f}" y="{y0 + 23}" font-size="{fs(11.5)}" fill="{C["muted"]}" '
                 f'text-anchor="middle">{t1}</text>')
        yv = y0 + 50
        for k, v in enumerate(vals):
            o.append(f'<text x="{x + bw / 2:.0f}" y="{yv + k * 21}" font-size="{fs(15)}" font-weight="700" '
                     f'fill="{C["primary"]}" text-anchor="middle" '
                     f'font-family="ui-monospace,monospace">{v}</text>')
        o.append(f'<text x="{x + bw / 2:.0f}" y="{y0 + bh - 12}" font-size="{fs(10.5)}" fill="{C["ink"]}" '
                 f'text-anchor="middle">{t3}</text>')
        o.append(f'<text x="{x + bw / 2:.0f}" y="{y0 + bh + 20}" font-size="{fs(10.5)}" '
                 f'fill="{C["muted"]}" text-anchor="middle">{tag}</text>')
        if i < 3:
            o.append(f'<line x1="{x + bw + 4}" y1="{y0 + bh / 2}" x2="{xs[i + 1] - 4}" '
                     f'y2="{y0 + bh / 2}" stroke="{C["muted"]}" stroke-width="1.6" marker-end="url(#ar)"/>')
    o.append(f'<text x="{w / 2:.0f}" y="{h - 22}" font-size="{fs(12.5)}" font-weight="700" '
             f'fill="{C["alert"]}" text-anchor="middle">'
             f'判据形式不变，对象从「真实运动」搬到「惯导误差」</text>')
    o.append(f'<text x="{w / 2:.0f}" y="{h - 4}" font-size="{fs(10.5)}" fill="{C["muted"]}" '
             f'text-anchor="middle">'
             f'不补偿的可行域由飞机平稳度决定；补偿后的可行域由惯导精度决定</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 缠绕量 vs 段长
def chart_wrap(scale=1.0):
    """两个失相干项随积累段长的相位缠绕（双程、单边口径，闭式线性）。

    姿态项：Δφ = k·(L_v/2)·γ̇·T，γ̇ = 6.283 °/s（#38 §7 的 78.8×R1 @ 96 ms）
    位置项：Δφ = k·S_z·v·T，v = 3.1416 m/s（#38 §7 的 3014×R1 @ 96 ms）
    """
    box = (98, 46, 940, 338)
    xlim, ylim = (1e-4, 1.0), (1e-1, 1e5)
    o = [f'<svg viewBox="0 0 {W_MAIN} {H_MAIN}" width="100%" role="img" aria-label="相位缠绕 vs 段长">']
    o.append(frame(W_MAIN, H_MAIN, box, xlim, ylim, "", "", xlog=True, ylog=True,
                   xticks=[], yticks=[], scale=scale))
    _axis_x(o, [(1e-4, "0.1 ms"), (1e-3, "1 ms"), (1e-2, "10 ms"), (1e-1, "100 ms"), (1.0, "1 s")],
            xlim, box, scale)
    _axis_y(o, [(0.1, "0.1"), (1, "1"), (10, "10"), (100, "100"), (1e3, "1k"), (1e4, "10k"), (1e5, "100k")],
            ylim, box, scale)
    o.append(f'<text x="{(box[0] + box[2]) / 2:.0f}" y="{box[3] + 44}" font-size="{fs(12)}" '
             f'fill="{C["muted"]}" text-anchor="middle">积累段长 T（对数）</text>')
    o.append(f'<text x="24" y="{(box[1] + box[3]) / 2:.0f}" font-size="{fs(12)}" fill="{C["muted"]}" '
             f'text-anchor="middle" transform="rotate(-90 24 {(box[1] + box[3]) / 2:.0f})">'
             f'双程相位缠绕 (rad)</text>')

    # 8–32 脉冲落在一条很窄的带上（121–485 µs），用色带标，不画三根刻度
    bx0, bx1 = _px(121e-6, xlim, box, True), _px(485e-6, xlim, box, True)
    o.append(f'<rect x="{bx0:.1f}" y="{box[1]}" width="{bx1 - bx0:.1f}" height="{box[3] - box[1]}" '
             f'fill="{C["primary"]}" opacity="0.10"/>')
    o.append(f'<text x="{(bx0 + bx1) / 2:.1f}" y="{box[1] + 16}" font-size="{fs(10.5)}" '
             f'fill="{C["primary"]}" text-anchor="middle">8–32 脉冲</text>')

    g_dot = ENV_ATT * math.pi / 180
    T = [10 ** (-4 + 4 * i / 240) for i in range(241)]
    att = [(t, K_LAM * (S_GAM / 2) * g_dot * t) for t in T]
    pos = [(t, K_LAM * S_Z * ENV_Z * t) for t in T]
    for pts, col in ((pos, C["alert"]), (att, C["primary"])):
        for seg in poly(pts, box, xlim, ylim, xlog=True, ylog=True):
            o.append(f'<polyline points="{seg}" fill="none" stroke="{col}" stroke-width="2.6"/>')

    for yv, lab, col, dy in ((R1, "π/8（R1 可忽略档）", C["ok"], -8),
                             (TWO_PI, "2π（相干极限）", C["focal"], -8)):
        py = _py(yv, ylim, box, True)
        o.append(f'<line x1="{box[0]}" y1="{py:.1f}" x2="{box[2]}" y2="{py:.1f}" stroke="{col}" '
                 f'stroke-width="1.3" stroke-dasharray="6 5"/>')
        o.append(f'<text x="{box[2] - 6}" y="{py + dy:.1f}" font-size="{fs(11)}" fill="{col}" '
                 f'text-anchor="end">{lab}</text>')

    pxw = _px(T_WIN, xlim, box, True)
    o.append(f'<line x1="{pxw:.1f}" y1="{box[1]}" x2="{pxw:.1f}" y2="{box[3]}" stroke="{C["ink"]}" '
             f'stroke-width="1.4" stroke-dasharray="3 4"/>')
    # 标签放在两条线之间的空白带（96 ms 处姿态 15 rad、位置 1183 rad，中间是空的）
    tw_y = _py(150, ylim, box, True)
    o.append(f'<rect x="{pxw - 186:.1f}" y="{tw_y - 15:.1f}" width="180" height="21" fill="#fff" opacity="0.92"/>')
    o.append(f'<text x="{pxw - 8:.1f}" y="{tw_y:.1f}" font-size="{fs(11.5)}" font-weight="700" '
             f'fill="{C["ink"]}" text-anchor="end">本机窗 T_win = 96 ms</text>')

    for yv, txt, col in ((K_LAM * S_Z * ENV_Z * T_WIN, f"{K_LAM * S_Z * ENV_Z * T_WIN:.0f} rad = 3014×R1", C["alert"]),
                         (K_LAM * (S_GAM / 2) * g_dot * T_WIN, f"{K_LAM * (S_GAM / 2) * g_dot * T_WIN:.1f} rad = 78.8×R1", C["primary"])):
        py = _py(yv, ylim, box, True)
        o.append(f'<circle cx="{pxw:.1f}" cy="{py:.1f}" r="4.4" fill="{col}"/>')
        o.append(f'<text x="{pxw - 14:.1f}" y="{py - 9:.1f}" font-size="{fs(11.5)}" font-weight="700" '
                 f'fill="{col}" text-anchor="end">{txt}</text>')

    # 两条线各自的名字：放进两条线之间的空白带（不骑在线上，斜率会让标签被穿）
    for x_lab, y_at, col, txt in (
            (1.2e-3, 45.0, C["alert"], "位置项（垂直 0.5 m@1 Hz）"),
            (1.5e-2, 4.6, C["primary"], "姿态项（γ̇ = 6.283 °/s）")):
        lx, ly = _px(x_lab, xlim, box, True), _py(y_at, ylim, box, True)
        o.append(f'<rect x="{lx - 3:.1f}" y="{ly - 15:.1f}" width="{len(txt) * 12.6:.0f}" height="20" '
                 f'fill="#fff" opacity="0.94"/>')
        o.append(f'<text x="{lx:.1f}" y="{ly:.1f}" font-size="{fs(11.5)}" font-weight="700" '
                 f'fill="{col}">{txt}</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 允许倍数阶梯
def chart_ladder(scale=1.0):
    """corr = 0.5 交点换算成「门限档的几倍」——这是「还差多少精度」的直接读法。

    出处：#35 §8 / ADR-0011 §4。
      不补偿：roll γ̇ ≤ 0.50 °/s（6.3×）、垂直 ż ≤ 15.6 mm/s（15×）
      补偿后：ε_γ̇ ≤ 4.6 °/s（58×）、ε_ż ≤ 14.7 mm/s（14×）
      通用包络：6.283 °/s（79×）、3.14 m/s（3021×）
    """
    box = (222, 58, 932, 330)
    xlim = (0.8, 6000)
    o = [f'<svg viewBox="0 0 {W_MAIN} {H_MAIN}" width="100%" role="img" aria-label="允许倍数阶梯">']
    o.append(frame(W_MAIN, H_MAIN, box, xlim, (0, 6), "", "", xlog=True, xticks=[], yticks=[], scale=scale))
    _axis_x(o, [(1, "1×"), (10, "10×"), (100, "100×"), (1000, "1000×")], xlim, box, scale)
    o.append(f'<text x="{(box[0] + box[2]) / 2:.0f}" y="{box[3] + 44}" font-size="{fs(12)}" '
             f'fill="{C["muted"]}" text-anchor="middle">'
             f'corr = 0.5 对应的允许倍数（÷ 门限档 0.080 °/s · 1.04 mm/s，对数）</text>')

    rows = [
        ("不补偿 · roll γ̇", "0.50 °/s", 6.3, C["primary"]),
        ("补偿后 · ε_γ̇", "4.6 °/s", 58.0, C["accent"]),
        ("通用包络 · roll", "6.283 °/s", 78.7, C["alert"]),
        ("不补偿 · 垂直 ż", "15.6 mm/s", 15.0, C["primary"]),
        ("补偿后 · ε_ż", "14.7 mm/s", 14.1, C["accent"]),
        ("通用包络 · 垂直", "3.14 m/s", 3021.0, C["alert"]),
    ]
    bh = 30
    for i, (lab, raw, mult, col) in enumerate(rows):
        y = box[1] + 26 + i * 45
        x0 = _px(1.0, xlim, box, True)
        x1 = _px(mult, xlim, box, True)
        o.append(f'<rect x="{x0:.1f}" y="{y - bh / 2}" width="{max(x1 - x0, 2):.1f}" height="{bh}" '
                 f'rx="3" fill="{col}" opacity="0.88"/>')
        o.append(f'<text x="{box[0] - 12}" y="{y - 2}" font-size="{fs(11.5)}" fill="{C["ink"]}" '
                 f'text-anchor="end">{lab}</text>')
        o.append(f'<text x="{box[0] - 12}" y="{y + 14}" font-size="{fs(10)}" fill="{C["muted"]}" '
                 f'text-anchor="end" font-family="ui-monospace,monospace">{raw}</text>')
        inside = x1 > box[2] - 96
        tx = x1 - 9 if inside else x1 + 9
        anchor = "end" if inside else "start"
        fill = "#fff" if inside else col
        o.append(f'<text x="{tx:.1f}" y="{y + 5}" font-size="{fs(11.5)}" font-weight="700" '
                 f'fill="{fill}" text-anchor="{anchor}" '
                 f'font-family="ui-monospace,monospace">{mult:g}×</text>')
    o.append(f'<text x="{box[2]}" y="{box[1] - 16}" font-size="{fs(11)}" fill="{C["muted"]}" '
             f'text-anchor="end">包络比「不补偿能忍」高 12.5×（roll）/ 202×（垂直）</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 四条通道
def chart_channels(scale=1.0):
    """ε 与 Δt 不是相乘关系：四条互不重叠的通道，量级差 23×。

    出处：#39 §6 / #35 §8.1（Ⅰ 0.394 / Ⅱ 0.221 / Ⅲ 5.127 rad，同口径）
      通道 Ⅳ（零阶保持）本设计取逐脉冲多项式施加，故为 0。
    """
    box = (222, 58, 940, 300)
    xlim = (0.1, 10)
    o = [f'<svg viewBox="0 0 {W_MAIN} {H_MAIN}" width="100%" role="img" aria-label="四条通道">']
    o.append(frame(W_MAIN, H_MAIN, box, xlim, (0, 4), "", "", xlog=True, xticks=[], yticks=[], scale=scale))
    _axis_x(o, [(0.1, "0.1"), (0.3, "0.3"), (1, "1"), (3, "3"), (10, "10")], xlim, box, scale)
    o.append(f'<text x="{(box[0] + box[2]) / 2:.0f}" y="{box[3] + 44}" font-size="{fs(12)}" '
             f'fill="{C["muted"]}" text-anchor="middle">窗内残余双程相位 (rad，对数)</text>')

    rows = [
        ("Ⅰ 惯导带内率误差", "与 Δt 无关", 0.394, C["primary"]),
        ("Ⅱ 带外测量噪声", "被拟合平均", 0.221, C["accent"]),
        ("Ⅲ 带外真振动", "交自聚焦", 5.127, C["alert"]),
        ("Ⅳ 零阶保持", "实施方式消掉", 0.03, C["muted"]),
    ]
    bh = 34
    for i, (lab, note, v, col) in enumerate(rows):
        y = box[1] + 30 + i * 58
        x0, x1 = box[0], _px(v, xlim, box, True)
        o.append(f'<rect x="{x0:.1f}" y="{y - bh / 2}" width="{max(x1 - x0, 2):.1f}" height="{bh}" '
                 f'rx="3" fill="{col}" opacity="0.88"/>')
        o.append(f'<text x="{box[0] - 12}" y="{y - 2}" font-size="{fs(11.5)}" fill="{C["ink"]}" '
                 f'text-anchor="end">{lab}</text>')
        o.append(f'<text x="{box[0] - 12}" y="{y + 14}" font-size="{fs(10)}" fill="{C["muted"]}" '
                 f'text-anchor="end">{note}</text>')
        if v < 0.05:
            # 零阶保持项按设计为 0：画到轴外会跑到左边标签区，就地标在轴起点
            o.append(f'<text x="{box[0] + 8:.1f}" y="{y + 5}" font-size="{fs(11.5)}" font-weight="700" '
                     f'fill="{col}" font-family="ui-monospace,monospace">≈0</text>')
        else:
            o.append(f'<text x="{x1 + 10:.1f}" y="{y + 5}" font-size="{fs(11.5)}" font-weight="700" '
                     f'fill="{col}" font-family="ui-monospace,monospace">{v:.3g} rad</text>')
    px = _px(R1, xlim, box, True)
    o.append(f'<line x1="{px:.1f}" y1="{box[1]}" x2="{px:.1f}" y2="{box[3]}" stroke="{C["ok"]}" '
             f'stroke-width="1.3" stroke-dasharray="6 5"/>')
    o.append(f'<text x="{px + 7:.1f}" y="{box[1] - 16}" font-size="{fs(11)}" fill="{C["ok"]}">'
             f'π/8 = 0.393 rad</text>')
    o.append(f'<text x="{box[2]}" y="{box[1] - 16}" font-size="{fs(11)}" fill="{C["alert"]}" '
             f'text-anchor="end">Ⅱ 与 Ⅲ 是同一抖动的两种算法：同口径差 23×（不是 40×）</text>')
    o.append('</svg>')
    return "".join(o)
