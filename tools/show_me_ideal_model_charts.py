#!/usr/bin/env python3
"""show-me 图表库：方法篇（理想模型 · 仿真 + 验证）的 SVG exhibit。

口径来源：`docs/adr/0008`（拆篇）、篇 A 简单稿 `output/论文/篇A/02_简单稿_理想模型篇.md` §3 / §6。
本文件**只画篇 A 的读数**：不引 R1/R2/R3，不出现「免补偿」，不提位姿误差 —— 那些属篇 B。

两处刻意的写法：
  · `W` 判据是解析式（Φ_ap ∝ W²），画连续线；
  · 下传点数只有四个**实测点**（525 / 1054 / 2112 / 4228），不拟合曲线 —— 画点，不画线。
"""
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from show_me_charts import frame, fs as _fs, poly  # noqa: E402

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

# ---------------------------------------------------------------- 冻结读数（篇 A）
LAM = 3.2029e-3            # λ (m)
R_0 = 4997.003             # 最近斜距 (m)
L_E = math.sqrt(R_0 * LAM)  # 4.001 m
W_MAX = 3.709              # 组合判据给出的窗长 (m)
DWELL = 528.97             # 占驻留长度 (m)
T_DWELL = 12.70            # 驻留时长 (s)
T_WIN = 0.096              # 机上相干长度 (s)

# §6.2 表：四个算例（两叉 / 等孔径 / 等数据，单位 m）
CASES = [
    ("W = 0.50", 0.1747, 0.1795, 0.1745),
    ("W = 1.00", 0.3492, 0.3589, 0.3477),
    ("W = 2.00", 0.6983, 0.7142, 0.6880),
    ("W = 4.00", 1.4001, 1.3729, 1.3473),
]
N_DOWN = [4228, 2112, 1054, 525]          # 同上四个算例的下传点数（实测）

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


def _tick_x(o, ticks, xlim, box, log=False):
    for v, lab in ticks:
        px = _px(v, xlim, box, log)
        o.append(f'<line x1="{px:.1f}" y1="{box[1]}" x2="{px:.1f}" y2="{box[3]}" stroke="{C["grid"]}"/>')
        o.append(f'<line x1="{px:.1f}" y1="{box[3]}" x2="{px:.1f}" y2="{box[3] + 5}" '
                 f'stroke="{C["muted"]}" stroke-width="1"/>')
        o.append(f'<text x="{px:.1f}" y="{box[3] + 20}" font-size="{fs(11)}" fill="{C["muted"]}" '
                 f'text-anchor="middle" font-family="ui-monospace,monospace">{lab}</text>')


def _tick_y(o, ticks, ylim, box, log=False):
    for v, lab in ticks:
        py = _py(v, ylim, box, log)
        o.append(f'<line x1="{box[0]}" y1="{py:.1f}" x2="{box[2]}" y2="{py:.1f}" stroke="{C["grid"]}"/>')
        o.append(f'<text x="{box[0] - 8}" y="{py + 4:.1f}" font-size="{fs(11)}" fill="{C["muted"]}" '
                 f'text-anchor="end" font-family="ui-monospace,monospace">{lab}</text>')


# ---------------------------------------------------------------- 两叉链路
def chart_branch(scale=1.0):
    """机上一次窗和 + 一次抽取，地面做整段驻留的聚焦。

    出处：篇 A §2（两叉信号链）、§3.2（W = L_e = 4.001 m、96.0 ms、132×）。
    """
    w, h = 980, 214
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="两叉信号链">']
    y0, bh = 34, 84
    boxes = [
        (16, "机上", "4 m 窗和", "W = L_e = 4.001 m"),
        (206, "机上", "抽取", "Δ = 1.000 m"),
        (396, "下传", "525 点", "压缩 64.5×"),
        (586, "地面", "576 VPC 导向", "跨航迹相干"),
        (776, "地面", "ω-k 聚焦", "细图"),
    ]
    bw = 180
    for i, (x, tag, t1, t2) in enumerate(boxes):
        fill = "#F2F7FC" if tag != "下传" else "#FDF3F2"
        stroke = C["alert"] if tag == "下传" else C["accent"]
        o.append(f'<rect x="{x}" y="{y0}" width="{bw - 20}" height="{bh}" rx="7" fill="{fill}" '
                 f'stroke="{stroke}" stroke-width="1.4"/>')
        o.append(f'<text x="{x + (bw - 20) / 2:.0f}" y="{y0 + 26}" font-size="{fs(10.5)}" '
                 f'fill="{C["muted"]}" text-anchor="middle">{tag}</text>')
        o.append(f'<text x="{x + (bw - 20) / 2:.0f}" y="{y0 + 52}" font-size="{fs(14)}" '
                 f'font-weight="700" fill="{C["primary"]}" text-anchor="middle">{t1}</text>')
        o.append(f'<text x="{x + (bw - 20) / 2:.0f}" y="{y0 + 74}" font-size="{fs(10.5)}" '
                 f'fill="{C["ink"]}" text-anchor="middle" font-family="ui-monospace,monospace">{t2}</text>')
        if i < len(boxes) - 1:
            o.append(f'<line x1="{x + bw - 18}" y1="{y0 + bh / 2}" x2="{x + bw + 2}" y2="{y0 + bh / 2}" '
                     f'stroke="{C["muted"]}" stroke-width="1.6" marker-end="url(#ar)"/>')
    o.append(f'<text x="{w / 2:.0f}" y="{h - 34}" font-size="{fs(12.5)}" font-weight="700" '
             f'fill="{C["primary"]}" text-anchor="middle">'
             f'机上只做低阶（窗和 + 抽取），主算力留地面</text>')
    o.append(f'<text x="{w / 2:.0f}" y="{h - 14}" font-size="{fs(11)}" fill="{C["muted"]}" '
             f'text-anchor="middle">'
             f'驻留 528.97 m / 12.70 s 压成 96.0 ms 的机上相干段 —— 132×</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- W 的双重身份
def chart_window(scale=1.0):
    """左：判据随 W 的抛物线（解析）；右：四个算例的下传点数（实测点）。

    左：`Φ_ap = πW²/(2Rλ)`，归一到 `π/2`；`W = L_e` 时正好 1.0。
    右：`W = 0.5 / 1 / 2 / 4 m` → `4228 / 2112 / 1054 / 525` 点（篇 A §6.2 表）。
    """
    box_l = (78, 56, 486, 320)
    box_r = (596, 56, 940, 320)
    o = [f'<svg viewBox="0 0 {W_MAIN} {H_MAIN}" width="100%" role="img" aria-label="W 的双重身份">']
    o.append(frame(W_MAIN, H_MAIN, box_l, (0, 6), (0, 2.4), "", "", xticks=[], yticks=[], scale=scale))
    o.append(frame(W_MAIN, H_MAIN, box_r, (0, 6), (300, 6000), "", "", xticks=[], yticks=[],
                   ylog=True, scale=scale))
    _tick_x(o, [(0, "0"), (1, "1"), (2, "2"), (3, "3"), (4, "4"), (5, "5"), (6, "6")], (0, 6), box_l)
    _tick_y(o, [(0, "0"), (0.5, "0.5"), (1.0, "1.0"), (1.5, "1.5"), (2.0, "2.0")], (0, 2.4), box_l)
    _tick_x(o, [(0, "0"), (1, "1"), (2, "2"), (3, "3"), (4, "4"), (5, "5"), (6, "6")], (0, 6), box_r)
    _tick_y(o, [(500, "500"), (1000, "1k"), (2000, "2k"), (4000, "4k")], (300, 6000), box_r, log=True)

    o.append(f'<text x="{(box_l[0] + box_l[2]) / 2:.0f}" y="{box_l[3] + 44}" font-size="{fs(12)}" '
             f'fill="{C["muted"]}" text-anchor="middle">窗长 W (m)</text>')
    o.append(f'<text x="{(box_r[0] + box_r[2]) / 2:.0f}" y="{box_r[3] + 44}" font-size="{fs(12)}" '
             f'fill="{C["muted"]}" text-anchor="middle">窗长 W (m)</text>')
    o.append(f'<text x="20" y="{(box_l[1] + box_l[3]) / 2:.0f}" font-size="{fs(11.5)}" fill="{C["muted"]}" '
             f'text-anchor="middle" transform="rotate(-90 20 {(box_l[1] + box_l[3]) / 2:.0f})">'
             f'Φ_ap ÷ (π/2)（非聚焦判据）</text>')
    o.append(f'<text x="552" y="{(box_r[1] + box_r[3]) / 2:.0f}" font-size="{fs(11.5)}" fill="{C["muted"]}" '
             f'text-anchor="middle" transform="rotate(-90 552 {(box_r[1] + box_r[3]) / 2:.0f})">'
             f'下传点数（实测）</text>')

    # 左：抛物线 + 1.0 判据线
    pts = [(wv / 100, (wv / 100) ** 2 / L_E ** 2) for wv in range(0, 601)]
    for seg in poly(pts, box_l, (0, 6), (0, 2.4)):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["primary"]}" stroke-width="2.6"/>')
    py1 = _py(1.0, (0, 2.4), box_l)
    o.append(f'<line x1="{box_l[0]}" y1="{py1:.1f}" x2="{box_l[2]}" y2="{py1:.1f}" stroke="{C["ok"]}" '
             f'stroke-width="1.3" stroke-dasharray="6 5"/>')
    o.append(f'<text x="{box_l[0] + 8}" y="{py1 - 8:.1f}" font-size="{fs(11)}" fill="{C["ok"]}">'
             f'判据上限 = 1.0（Φ_ap = π/2）</text>')
    for wv, lab, col in ((L_E, "L_e = √(Rλ) = 4.001", C["ok"]), (W_MAX, "W_max = 3.709", C["alert"])):
        px = _px(wv, (0, 6), box_l)
        o.append(f'<line x1="{px:.1f}" y1="{box_l[1]}" x2="{px:.1f}" y2="{box_l[3]}" '
                 f'stroke="{col}" stroke-width="1.2" stroke-dasharray="3 4"/>')
        o.append(f'<circle cx="{px:.1f}" cy="{py1:.1f}" r="4" fill="{col}"/>')
    o.append(f'<text x="{_px(L_E, (0, 6), box_l) + 6:.1f}" y="{box_l[1] + 16}" font-size="{fs(10.5)}" '
             f'font-weight="700" fill="{C["ok"]}">L_e 4.001</text>')
    o.append(f'<text x="{_px(W_MAX, (0, 6), box_l) + 6:.1f}" y="{box_l[1] + 32}" font-size="{fs(10.5)}" '
             f'fill="{C["alert"]}">W_max 3.709</text>')

    # 右：四个实测点
    for (name, *_), n in zip(CASES, N_DOWN):
        wv = float(name.split("=")[1])
        px, py = _px(wv, (0, 6), box_r), _py(n, (300, 6000), box_r, True)
        o.append(f'<circle cx="{px:.1f}" cy="{py:.1f}" r="5" fill="{C["accent"]}"/>')
        o.append(f'<text x="{px + 9:.1f}" y="{py + 4:.1f}" font-size="{fs(10.5)}" fill="{C["ink"]}" '
                 f'font-family="ui-monospace,monospace">{n}</text>')
    o.append(f'<text x="{box_r[0] + 10}" y="{box_r[3] - 12}" font-size="{fs(10.5)}" fill="{C["muted"]}">'
             f'W 越大，下传越少</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 三口径
def chart_calibers(scale=1.0):
    """四个算例的细图宽度相对两种「公平对照」的差。

    差 = (对照 − 两叉) ÷ 两叉：负值 = 两叉更宽（更差），正值 = 两叉更细。
    出处：篇 A §6.2 表（两叉 / 等孔径 L_A / 等数据 L_B 三列）。
    """
    box = (86, 56, 940, 330)
    o = [f'<svg viewBox="0 0 {W_MAIN} {H_MAIN}" width="100%" role="img" aria-label="三口径">']
    o.append(frame(W_MAIN, H_MAIN, box, (0, 4), (-4.5, 3.5), "", "", xticks=[], yticks=[], scale=scale))
    _tick_y(o, [(-4, "−4%"), (-3, "−3%"), (-2, "−2%"), (-1, "−1%"), (0, "0"), (1, "+1%"),
                (2, "+2%"), (3, "+3%")], (-4.5, 3.5), box)

    p0 = _py(0, (-4.5, 3.5), box)
    o.append(f'<line x1="{box[0]}" y1="{p0:.1f}" x2="{box[2]}" y2="{p0:.1f}" stroke="{C["ink"]}" '
             f'stroke-width="1.2"/>')
    bw = 62
    for i, (name, two, eq_ap, eq_data) in enumerate(CASES):
        d_ap = (eq_ap - two) / two * 100
        d_dt = (eq_data - two) / two * 100
        cx = box[0] + 78 + i * 208
        for k, (dv, col, lab) in enumerate(((d_ap, C["primary"], "等孔径"), (d_dt, C["accent"], "等数据量"))):
            x = cx + k * (bw + 14)
            y = _py(dv, (-4.5, 3.5), box)
            top = min(y, p0)
            o.append(f'<rect x="{x}" y="{top:.1f}" width="{bw}" height="{abs(p0 - y):.1f}" rx="3" '
                     f'fill="{col}" opacity="0.88"/>')
            o.append(f'<text x="{x + bw / 2:.0f}" y="{(y + (-9 if dv >= 0 else 14)):.1f}" '
                     f'font-size="{fs(10.5)}" font-weight="700" fill="{col}" text-anchor="middle" '
                     f'font-family="ui-monospace,monospace">{dv:+.1f}%</text>')
        o.append(f'<text x="{cx + (2 * bw + 14) / 2:.0f}" y="{box[3] + 20}" font-size="{fs(11.5)}" '
                 f'fill="{C["ink"]}" text-anchor="middle" font-family="ui-monospace,monospace">{name} m</text>')
    o.append(f'<text x="{(box[0] + box[2]) / 2:.0f}" y="{box[3] + 44}" font-size="{fs(12)}" '
             f'fill="{C["muted"]}" text-anchor="middle">细图 −3 dB 宽相对两种公平对照的差（窗长算例）</text>')
    # 两条注释都放框外（放框内会压住 +2.8% 那些柱顶标签）
    o.append(f'<text x="{box[2]}" y="{box[1] - 16}" font-size="{fs(11)}" fill="{C["muted"]}" '
             f'text-anchor="end">差 =（对照 − 两叉）÷ 两叉；负 = 两叉更宽</text>')
    o.append(f'<text x="{box[0]}" y="{box[1] - 16}" font-size="{fs(11)}" fill="{C["primary"]}">'
             f'全部落在 ±3.8% 以内：两叉不移动「点数 × 分辨率」这条等积线</text>')
    o.append('</svg>')
    return "".join(o)
