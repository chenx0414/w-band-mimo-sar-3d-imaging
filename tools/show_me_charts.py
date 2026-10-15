#!/usr/bin/env python3
"""show-me 共享渲染库：两叉架构的 SVG 图表、数据表与数据装载。

被两个消费方复用，保证「长报告」与「阶段汇报发布会」画的是同一组图：
    tools/show_me_two_branch_report.py   连续阅读版（研究分析报告）
    tools/show_me_two_branch_deck.py     翻页汇报版（发布会）

数据来源（MATLAB 实跑产出，与 src/imaging_simulation_matlab_v5.m 同一次运行）：
    output/show-me/data/v5_psf.csv    y, 两叉 W=0.5/1/2/4 细图, 12 m 基线
    output/show-me/data/v5_scan.csv   W, Δ, N_st, L_A, L_B, 细图, 等孔径A, 等数据B,
                                      粗图, PSLR, 幅宽, 相位残差
    output/show-me/data/v5_meta.json  w_12, N_illum, L_illum, L_e, lambda, R0, rho_spec
"""
import csv
import json
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
SHOW = ROOT / "output" / "show-me"
DATA = SHOW / "data"

C = {"blue": "#1f5fb0", "orange": "#d1662a", "green": "#2f7a3f", "purple": "#6b4bb0",
     "cyan": "#0b6b7d", "red": "#b3261e", "grey": "#8d8779", "dim": "#5b574f"}
SER = [C["blue"], C["orange"], C["green"], C["purple"]]


# ---------------------------------------------------------------- 数据
def load_csv(name):
    with open(DATA / name, encoding="utf-8") as f:
        return [[float(v) for v in row] for row in csv.DictReader(f, fieldnames=None)] \
            if False else [list(map(float, r)) for r in list(csv.reader(f))]


def load():
    psf = load_csv("v5_psf.csv")
    scan = load_csv("v5_scan.csv")
    meta = json.loads((DATA / "v5_meta.json").read_text(encoding="utf-8"))
    return psf, scan, meta


# ---------------------------------------------------------------- SVG 基础
def _sx(x, xlim, box):
    return box[0] + (x - xlim[0]) / (xlim[1] - xlim[0]) * (box[2] - box[0])


def _sy(y, ylim, box):
    return box[3] - (y - ylim[0]) / (ylim[1] - ylim[0]) * (box[3] - box[1])


def _ticks(lo, hi, n=5, log=False):
    if log:
        a, b = math.log10(lo), math.log10(hi)
        return [10 ** (a + (b - a) * i / (n - 1)) for i in range(n)]
    return [lo + (hi - lo) * i / (n - 1) for i in range(n)]


def _fmt(v, log=False):
    if log:
        return f"{v:.6g}"
    if abs(v) >= 100:
        return f"{v:.0f}"
    if abs(v) >= 10:
        return f"{v:.4g}"
    if abs(v) >= 1:
        return f"{v:.4g}"
    return f"{v:.4g}"


def thin(pts, xlim, maxn=1400):
    """只保留可见区间内的点，并按步长抽稀到 maxn 量级。"""
    vis = [(x, y) for x, y in pts if x is not None and xlim[0] <= x <= xlim[1]]
    if len(vis) <= maxn:
        return vis
    step = len(vis) / maxn
    return [vis[int(i * step)] for i in range(maxn)] + [vis[-1]]


def fs(v, scale=1.0):
    """字号缩放：图表在窄栏（并排两列）里使用时放大字号，避免缩小后不可读。"""
    return round(v * scale, 1)


def poly(pts, box, xlim, ylim, xlog=False, ylog=False):
    """折线点串；None 处断开，返回多段。"""
    segs, cur = [], []
    for x, y in pts:
        if x is None or y is None or not (math.isfinite(x) and math.isfinite(y)):
            if len(cur) > 1:
                segs.append(cur)
            cur = []
            continue
        px = _sx(math.log10(x) if xlog else x, (math.log10(xlim[0]), math.log10(xlim[1])) if xlog else xlim, box)
        py = _sy(math.log10(y) if ylog else y, (math.log10(ylim[0]), math.log10(ylim[1])) if ylog else ylim, box)
        cur.append((px, py))
    if len(cur) > 1:
        segs.append(cur)
    return [" ".join(f"{p[0]:.1f},{p[1]:.1f}" for p in s) for s in segs]


def frame(w, h, box, xlim, ylim, xlab, ylab, xlog=False, ylog=False, xticks=None, yticks=None,
          xlab_y=None, ylab_x=14, scale=1.0):
    o = []
    o.append(f'<rect x="{box[0]}" y="{box[1]}" width="{box[2]-box[0]}" height="{box[3]-box[1]}" '
             f'fill="#fff" stroke="#e3ded4"/>')
    # 注意：不能用 `xticks or ...`，空列表是想「不画刻度」而不是回退默认
    xt = _ticks(xlim[0], xlim[1], 6, xlog) if xticks is None else xticks
    yt = _ticks(ylim[0], ylim[1], 5, ylog) if yticks is None else yticks
    for v in xt:
        px = _sx(math.log10(v) if xlog else v, (math.log10(xlim[0]), math.log10(xlim[1])) if xlog else xlim, box)
        o.append(f'<line x1="{px:.1f}" y1="{box[1]}" x2="{px:.1f}" y2="{box[3]}" stroke="#efece5"/>')
        o.append(f'<text x="{px:.1f}" y="{box[3]+17}" font-size="{fs(11.5, scale)}" fill="#8d8779" '
                 f'font-family="ui-monospace,monospace" text-anchor="middle">{_fmt(v, xlog)}</text>')
    for v in yt:
        py = _sy(math.log10(v) if ylog else v, (math.log10(ylim[0]), math.log10(ylim[1])) if ylog else ylim, box)
        o.append(f'<line x1="{box[0]}" y1="{py:.1f}" x2="{box[2]}" y2="{py:.1f}" stroke="#efece5"/>')
        o.append(f'<text x="{box[0]-8}" y="{py+4:.1f}" font-size="{fs(11.5, scale)}" fill="#8d8779" '
                 f'font-family="ui-monospace,monospace" text-anchor="end">{_fmt(v, ylog)}</text>')
    xly = h - 6 if xlab_y is None else xlab_y
    o.append(f'<text x="{(box[0]+box[2])/2:.0f}" y="{xly}" font-size="{fs(12, scale)}" fill="#5b574f" text-anchor="middle">{xlab}</text>')
    o.append(f'<text x="{ylab_x}" y="{(box[1]+box[3])/2:.0f}" font-size="{fs(12, scale)}" fill="#5b574f" text-anchor="middle" '
             f'transform="rotate(-90 {ylab_x} {(box[1]+box[3])/2:.0f})">{ylab}</text>')
    return "".join(o)


def legend(items, x, y, dy=17, scale=1.0):
    """items: [(label, color, dash)]"""
    o = []
    for i, (lab, col, dash) in enumerate(items):
        yy = y + i * dy * scale
        d = f' stroke-dasharray="{dash}"' if dash else ""
        o.append(f'<line x1="{x}" y1="{yy}" x2="{x+22}" y2="{yy}" stroke="{col}" stroke-width="2.4"{d} '
                 f'stroke-linecap="round"/>')
        o.append(f'<text x="{x+29*scale}" y="{yy+4}" font-size="{fs(12, scale)}" fill="#5b574f">{lab}</text>')
    return "".join(o)


# ---------------------------------------------------------------- 图 1 处理链
def chart_chain(meta, scale=1.0):
    w, h = 980, 186
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="两叉处理链">',
         '<defs><marker id="ah" markerWidth="9" markerHeight="9" refX="7" refY="3" orient="auto">'
         '<path d="M0,0 L7,3 L0,6 z" fill="#8d8779"/></marker></defs>']
    def box(x, y, bw, bh, t1, t2, fill="#f4f2ec", stroke="#e3ded4"):
        o.append(f'<rect x="{x}" y="{y}" width="{bw}" height="{bh}" rx="8" fill="{fill}" stroke="{stroke}"/>')
        o.append(f'<text x="{x+bw/2}" y="{y+bh/2-4}" font-size="{fs(12.5, scale)}" fill="#1b1a17" '
                 f'text-anchor="middle" font-weight="600">{t1}</text>')
        o.append(f'<text x="{x+bw/2}" y="{y+bh/2+14}" font-size="{fs(11, scale)}" fill="#5b574f" '
                 f'text-anchor="middle" font-family="ui-monospace,monospace">{t2}</text>')
    def arrow(x1, x2, y):
        o.append(f'<line x1="{x1}" y1="{y}" x2="{x2-3}" y2="{y}" stroke="#8d8779" stroke-width="1.4" marker-end="url(#ah)"/>')

    y = 58
    box(6, y, 130, 56, "回波 s(y)", f"{meta['N_illum']} 快照")
    arrow(138, 168, y + 28)
    box(170, y, 196, 56, "机上：加窗滑动求和 W", "O(W) / 点，无 FFT", "#fdf3ec", "#d1662a")
    arrow(368, 398, y + 28)
    box(400, y, 176, 56, "按 Δ 抽取", "下传 N_st 点", "#fdf3ec", "#d1662a")
    arrow(578, 608, y + 28)
    box(610, y, 176, 56, "C(yₙ) 铺满整驻留", "间隔 Δ，覆盖全域")
    o.append(f'<line x1="790" y1="{y+28}" x2="826" y2="{y+28}" stroke="#8d8779" stroke-width="1.4"/>')
    o.append(f'<line x1="826" y1="{y+2}" x2="826" y2="{y+92}" stroke="#8d8779" stroke-width="1.4"/>')
    for yy in (y + 20, y + 74):
        o.append(f'<line x1="826" y1="{yy}" x2="858" y2="{yy}" stroke="#8d8779" stroke-width="1.4" marker-end="url(#ah)"/>')
    box(860, y - 8, 114, 52, "支路 A 粗图", "再求和到 L_e", "#eef4fb", "#1f5fb0")
    box(860, y + 52, 114, 52, "支路 B 细图", "地面 ω-k", "#eef4fb", "#1f5fb0")
    o.append(f'<text x="6" y="26" font-size="{fs(11.5, scale)}" fill="#8d8779" font-family="ui-monospace,monospace">'
             f'机上运算 O(W) ／ 下传量 1/N ／ 地面算法与基线完全相同</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 2 PSF
def chart_psf(psf, xlim=(-2, 2), ylim=(-62, 2), scale=1.0):
    w, h = 980, 348
    box = (58, 18, 700, h - 52)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="细图点扩展函数">',
         frame(w, h, box, xlim, ylim, "方位偏移 y (m)", "归一化幅度 (dB)",
               yticks=[-60, -50, -40, -30, -20, -10, 0], scale=scale)]
    Ws = [0.5, 1, 2, 4]
    # 12 m 基线
    for seg in poly(thin([(r[0], r[5]) for r in psf], xlim), box, xlim, ylim):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["grey"]}" stroke-width="1.8" stroke-dasharray="6 4"/>')
    for k in range(4):
        for seg in poly(thin([(r[0], r[k + 1]) for r in psf], xlim), box, xlim, ylim):
            o.append(f'<polyline points="{seg}" fill="none" stroke="{SER[k]}" stroke-width="1.7"/>')
    for yv in (-3,):
        py = _sy(yv, ylim, box)
        o.append(f'<line x1="{box[0]}" y1="{py:.1f}" x2="{box[2]}" y2="{py:.1f}" stroke="#1b1a17" '
                 f'stroke-width="1" stroke-dasharray="3 3"/>')
        o.append(f'<text x="{box[2]-6}" y="{py-5:.1f}" font-size="{fs(11, scale)}" fill="#8d8779" text-anchor="end">−3 dB</text>')
    items = [(f"两叉 W={Ws[k]} m", SER[k], None) for k in range(4)]
    items.append(("12 m 子孔径基线", C["grey"], "6 4"))
    o.append(legend(items, 730, 40, scale=scale))
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 3 等效孔径
def chart_aperture(meta, scale=1.0):
    w, h = 980, 330
    box = (58, 18, 700, h - 52)
    Ws = [0.5, 1, 2, 4]
    Ls = [2 * meta["lambda"] * meta["R0"] / x for x in Ws]
    ylim = (0, 72)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="等效孔径">',
         frame(w, h, box, (0, 5), ylim, "求和窗长 W (m)", "等效合成孔径 (m)", xticks=[0.5, 1, 2, 3, 4, 5], scale=scale)]
    bw = 78
    for i, (x, L) in enumerate(zip(Ws, Ls)):
        px = _sx(x, (0, 5), box)
        py = _sy(L, ylim, box)
        col = SER[i]
        o.append(f'<rect x="{px-bw/2:.1f}" y="{py:.1f}" width="{bw}" height="{box[3]-py:.1f}" rx="4" '
                 f'fill="{col}" opacity="0.18" stroke="{col}"/>')
        ly = py - 7 if L > 14 else py + 19                 # 避免标签被 12 m 参考线遮住
        o.append(f'<text x="{px:.1f}" y="{ly:.1f}" font-size="{fs(12.5, scale)}" fill="{col}" text-anchor="middle" '
                 f'font-weight="650" font-family="ui-monospace,monospace">{L:.0f} m</text>')
        o.append(f'<text x="{px:.1f}" y="{box[3]+17}" font-size="{fs(11.5, scale)}" fill="#8d8779" text-anchor="middle" '
                 f'font-family="ui-monospace,monospace">{x}</text>')
    y12 = _sy(12, ylim, box)
    o.append(f'<line x1="{box[0]}" y1="{y12:.1f}" x2="{box[2]}" y2="{y12:.1f}" stroke="{C["red"]}" '
             f'stroke-width="1.6" stroke-dasharray="6 4"/>')
    o.append(f'<text x="{box[2]-6}" y="{y12-7:.1f}" font-size="{fs(11.5, scale)}" fill="{C["red"]}" text-anchor="end">'
             f'方案口径 12 m 子孔径</text>')
    o.append(f'<text x="730" y="44" font-size="{fs(12, scale)}" fill="#5b574f">等效孔径</text>')
    o.append(f'<text x="730" y="66" font-size="{fs(15, scale)}" fill="{C["blue"]}" font-family="ui-monospace,monospace" '
             f'font-weight="650">2 λ R₀ / W</text>')
    o.append(f'<text x="730" y="104" font-size="{fs(11.5, scale)}" fill="#8d8779">W=0.5 m 时达 64 m，</text>')
    o.append(f'<text x="730" y="122" font-size="{fs(11.5, scale)}" fill="#8d8779">是基线的 5.3 倍；</text>')
    o.append(f'<text x="730" y="140" font-size="{fs(11.5, scale)}" fill="#8d8779">只有 W=4 m 时</text>')
    o.append(f'<text x="730" y="158" font-size="{fs(11.5, scale)}" fill="#8d8779">才退化到 8 m。</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 4 公平对照
def chart_fair(scan, meta, scale=1.0):
    w, h = 980, 340
    box = (58, 18, 690, h - 52)
    Ws = [r[0] for r in scan]
    ylim = (0.1, 3.0)
    xlim = (0.4, 5.0)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="公平对照">',
         frame(w, h, box, xlim, ylim, "求和窗长 W (m)", "方位向 −3 dB 宽度 (m)",
               xlog=True, ylog=True, xticks=[0.5, 1, 2, 4], yticks=[0.1, 0.2, 0.5, 1, 2, 3], scale=scale)]
    ref = [(x, 0.3635 * x) for x in [0.4, 4.5]]
    for seg in poly(ref, box, xlim, ylim, True, True):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["grey"]}" stroke-width="1.3" stroke-dasharray="4 4"/>')
    series = [(5, C["blue"], "两叉细图（ω-k）", None),
              (6, C["orange"], "等孔径 A 基线", "6 4"),
              (7, C["green"], "等数据 B 基线", "2 3")]
    # 三段叠加式绘制：淡色宽带 + 细线。三条曲线重合本身就是结论
    for col, cc, _, _d in series:
        for seg in poly([(r[0], r[col]) for r in scan], box, xlim, ylim, True, True):
            o.append(f'<polyline points="{seg}" fill="none" stroke="{cc}" stroke-width="9" '
                     f'opacity="0.14" stroke-linejoin="round"/>')
    for col, cc, _, dash in series:
        pts = [(r[0], r[col]) for r in scan]
        d = f' stroke-dasharray="{dash}"' if dash else ""
        for seg in poly(pts, box, xlim, ylim, True, True):
            o.append(f'<polyline points="{seg}" fill="none" stroke="{cc}" stroke-width="1.6"{d} '
                     f'stroke-linejoin="round" stroke-linecap="round"/>')
        for x, y in pts:
            o.append(f'<circle cx="{_sx(math.log10(x), (math.log10(xlim[0]), math.log10(xlim[1])), box):.1f}" '
                     f'cy="{_sy(math.log10(y), (math.log10(ylim[0]), math.log10(ylim[1])), box):.1f}" r="3.6" fill="{cc}"/>')
    o.append(f'<text x="{box[0]+14}" y="{box[1]+24}" font-size="{fs(11.5, scale)}" fill="{C["grey"]}">'
             f'灰虚：0.3635·W 解析式</text>')
    o.append(legend([(a, b, c) for _, b, a, c in series], 715, 40, scale=scale))
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 5 驻留覆盖
def chart_dwell(scan, meta, scale=1.0):
    """覆盖与密度：两叉 4 档 + 普通方案 + 12 m 基线。

    12 m 基线（方案口径处理孔径）只有 N_s12 点，但它只覆盖 L_sar 米。
    把三个组的「点数」并排放，会让最短的柱子显得最划算 —— 所以每根柱子都带
    **数据密度（点/m）**：两个基线的密度完全相同，两叉低 16 倍。
    """
    w, h = 980, 344
    box = (88, 28, 560, h - 56)
    lo, hi, ylim = 400, 60000, (0, 6.6)
    N12, L12, dy = meta["N_s12"], meta["L_sar"], meta["dy"]
    L, N = meta["L_illum"], meta["N_illum"]
    rho_base = N / L                                  # 两个基线的密度（= 1/dy）
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="覆盖驻留的下传量与数据密度">',
         frame(w, h, box, (lo, hi), ylim, "下传点数（对数）", "", xlog=True,
               xticks=[500, 1000, 2000, 5000, 10000, 20000, 50000], yticks=[], scale=scale)]

    bars = [dict(y=0.7 + i, lab=f"W={r[0]:g} m", n=r[2], col=SER[i],
                 note=f'{int(r[2])} 点 · {r[2]/L:.1f} 点/m') for i, r in enumerate(scan)]
    bars.append(dict(y=4.95, lab="普通方案", n=N, col=C["red"],
                     note=f'{N} 点 · {rho_base:.0f} 点/m'))
    bars.append(dict(y=6.00, lab="12 m 基线", n=N12, col=C["red"], dash=True,
                     note=f'{N12} 点 · <tspan fill="{C["red"]}" font-weight="700">仅覆盖 12 m</tspan> · {rho_base:.0f} 点/m'))

    for b in bars:
        px = _sx(math.log10(b["n"]), (math.log10(lo), math.log10(hi)), box)
        yc = _sy(b["y"], ylim, box)
        dash = ' fill="#fdf0ef" stroke-dasharray="5 3"' if b.get("dash") else f' fill="{b["col"]}" fill-opacity="0.30"'
        o.append(f'<rect x="{box[0]}" y="{yc-11:.1f}" width="{px-box[0]:.1f}" height="22" rx="4" '
                 f'stroke="{b["col"]}"{dash}/>')
        o.append(f'<text x="{px+8:.1f}" y="{yc+4.5:.1f}" font-size="{fs(12, scale)}" fill="#1b1a17" '
                 f'font-family="ui-monospace,monospace">{b["note"]}</text>')
        o.append(f'<text x="{box[0]-9}" y="{yc+4.5:.1f}" font-size="{fs(12, scale)}" '
                 f'fill="{b["col"] if b.get("dash") else "#5b574f"}" text-anchor="end">{b["lab"]}</text>')

    # 右侧说明（像素定位，行距固定；不与柱内注释重叠：柱内最长注释止于 x≈614）
    right = [
        ("#5b574f", "两叉的每一档都覆盖"),
        ("#5b574f", f'整段 {L:.2f} m 驻留，'),
        ("#5b574f", "密度 1.0 ~ 8.0 点/m"),
        ("#1f5fb0", "（压缩 8.0 ~ 64.5×）。"),
        (None, None),
        ("#b3261e", "两个基线的密度"),
        ("#b3261e", f'完全相同：{rho_base:.0f} 点/m'),
        ("#888", "—— 它们是同一套"),
        ("#888", "慢时间采样，区别"),
        ("#888", "只在覆盖多长。"),
        (None, None),
        ("#8d8779", f'12 m 基线点数最少'),
        ("#8d8779", f'（{N12}），但只覆盖'),
        ("#8d8779", f'{L12:g} m，即驻留的'),
        ("#8d8779", f'{100*L12/L:.1f}%。'),
    ]
    y_px = 46
    for col, txt in right:
        if txt is None:
            y_px += 9
            continue
        o.append(f'<text x="676" y="{y_px}" font-size="{fs(12, scale)}" fill="{col}">{txt}</text>')
        y_px += 21
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 6 数据量 ↔ 分辨率
def chart_dwell_res(scan, meta, scale=1.0):
    """数据量 ↔ 分辨率：把「下传点数」与「方位向 −3 dB 宽度」放进同一个平面。

    与 chart_dwell 是同一组候选构型的两个视图：横轴都是下传点数，区别是这张图把
    **分辨率**（性能）也画成一根轴。两叉四档、12 m 基线、普通方案的分段与整段用法
    全部落在同一条 ρ·N ≈ 常数的等积线上 —— 点数与分辨率互为反比，只能一增一减。
    所以两叉真正改动的不是这条线，而是每个点对应的**覆盖长度**，而覆盖长度画不进
    这两个轴，只能靠点旁标注。
    """
    w, h = 980, 344
    box = (88, 28, 940, h - 56)
    xlim, ylim = (400, 60000), (0.015, 3.0)
    xl = (math.log10(xlim[0]), math.log10(xlim[1]))
    yl = (math.log10(ylim[0]), math.log10(ylim[1]))
    L, N = meta["L_illum"], meta["N_illum"]
    N12, L12 = meta["N_s12"], meta["L_sar"]
    k_iso = sum(r[2] * r[5] for r in scan) / len(scan)      # ρ·N 的平均值（m·点）
    # 普通方案覆盖整段驻留：等效孔径 = 全驻留，点数全下传；ρ 按 ρ ∝ 1/L 由 12 m 基线外推
    N_ord, rho_ord = N, meta["w_12"] * N12 / N
    N_B, rho_B = scan[1][2], scan[1][7]                     # 等数据 B 基线（W=1，实测）

    def px(v):
        return _sx(math.log10(v), xl, box)

    def py(v):
        return _sy(math.log10(v), yl, box)

    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="下传数据量与方位分辨率">',
         frame(w, h, box, xlim, ylim, "下传点数（对数）", "方位向 −3 dB 宽度 (m)",
               xlog=True, ylog=True, xticks=[500, 1000, 2000, 5000, 10000, 20000, 50000],
               yticks=[0.02, 0.05, 0.1, 0.2, 0.5, 1, 2], ylab_x=20, scale=scale)]
    # 等积线：ρ·N = k_iso（对两个轴都取对数，所以是一条直线）
    lo = max(xlim[0], k_iso / ylim[1])
    hi = min(xlim[1], k_iso / ylim[0])
    iso = [(lo * (hi / lo) ** (i / 60), k_iso / (lo * (hi / lo) ** (i / 60))) for i in range(61)]
    for seg in poly(iso, box, xlim, ylim, True, True):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["grey"]}" stroke-width="1.4" '
                 f'stroke-dasharray="6 4"/>')
    o.append(f'<text x="{box[2]-16}" y="{box[1]+20}" font-size="{fs(11.5, scale)}" fill="{C["grey"]}" '
             f'text-anchor="end">灰虚：等积线　点数 × 分辨率 ≈ {k_iso:.0f}（m·点）</text>')
    # 指标线
    py1 = py(1.0)
    o.append(f'<line x1="{box[0]}" y1="{py1:.1f}" x2="{box[2]}" y2="{py1:.1f}" stroke="{C["red"]}" '
             f'stroke-width="1.3" stroke-dasharray="6 4"/>')
    o.append(f'<text x="{box[2]-6}" y="{py1-7:.1f}" font-size="{fs(11.5, scale)}" fill="{C["red"]}" '
             f'text-anchor="end">指标 1.000 m</text>')

    def node(n, rho, col, shape, r=5.5):
        cx, cy = px(n), py(rho)
        if shape == "circle":
            o.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r}" fill="{col}"/>')
        elif shape == "ring":
            o.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r}" fill="none" stroke="{col}" stroke-width="2.2"/>')
        elif shape == "diamond":
            o.append(f'<polygon points="{cx:.1f},{cy-r:.1f} {cx+r:.1f},{cy:.1f} {cx:.1f},{cy+r:.1f} '
                     f'{cx-r:.1f},{cy:.1f}" fill="{col}"/>')
        else:  # square
            o.append(f'<rect x="{cx-r:.1f}" y="{cy-r:.1f}" width="{2*r}" height="{2*r}" rx="1.5" '
                     f'fill="none" stroke="{col}" stroke-width="2.2"/>')
        return cx, cy

    # 12 m 基线（只覆盖 12 m）
    node(N12, meta["w_12"], C["red"], "diamond", r=8)
    o.append(f'<text x="{px(N12)-11:.1f}" y="{py(meta["w_12"])+19:.1f}" font-size="{fs(11.5, scale)}" '
             f'fill="{C["red"]}" text-anchor="end">12 m 基线（仅覆盖 {L12:g} m）</text>')
    # 普通方案覆盖整驻留（外推）与普通子孔径分段（等数据 B 基线，实测）
    node(N_ord, rho_ord, C["orange"], "square", r=6)
    o.append(f'<text x="{px(N_ord)-15:.1f}" y="{py(rho_ord)-38:.1f}" font-size="{fs(11.5, scale)}" '
             f'fill="{C["orange"]}" text-anchor="end">普通方案：{N_ord} 点，不压缩</text>')
    o.append(f'<text x="{px(N_ord):.1f}" y="{py(rho_ord)-16:.1f}" font-size="{fs(11, scale)}" '
             f'fill="{C["orange"]}" text-anchor="middle" font-family="ui-monospace,monospace">{rho_ord:.4f} m</text>')
    node(N_B, rho_B, C["orange"], "ring", r=9.5)
    o.append(f'<text x="{px(N_B)-13:.1f}" y="{py(rho_B)+21:.1f}" font-size="{fs(11.5, scale)}" '
             f'fill="{C["orange"]}" text-anchor="end">等数据基线（仅覆盖 {N_B*meta["dy"]:.0f} m）</text>')
    # 两叉四档（覆盖整段驻留；都在同一条等积线上）
    for i, r in enumerate(scan):
        cx, cy = node(r[2], r[5], C["blue"], "circle")
        lab = f"W={r[0]:g}" + ("（超指标）" if r[5] > meta["rho_spec"] else "")
        dx, dy = (16, -12) if i == 1 else (9, -9)   # W=1 让开等数据基线的圆环
        o.append(f'<text x="{cx+dx:.1f}" y="{cy+dy:.1f}" font-size="{fs(11, scale)}" fill="{C["blue"]}" '
                 f'font-family="ui-monospace,monospace">{lab}</text>')
    o.append(f'<text x="516" y="128" font-size="{fs(11, scale)}" fill="{C["blue"]}">'
             f'蓝点：两叉四档（覆盖整段 {L:.2f} m）</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 7 Pareto
def chart_pareto(scan, meta, scale=1.0):
    w, h = 980, 340
    box = (58, 18, 690, h - 52)
    ylim = (0.8, 130)
    xlim = (0.1, 2.0)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="Pareto">',
         frame(w, h, box, xlim, ylim, "方位向 −3 dB 宽度 (m)", "下传压缩比（倍）",
               xlog=True, ylog=True, xticks=[0.1, 0.2, 0.5, 1, 2], yticks=[1, 2, 5, 10, 20, 50, 100], scale=scale)]
    pts = [(r[5], meta["N_illum"] / r[2]) for r in scan]
    for seg in poly(pts, box, xlim, ylim, True, True):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["blue"]}" stroke-width="2.4" '
                 f'stroke-linejoin="round"/>')
    for i, (x, y) in enumerate(pts):
        o.append(f'<circle cx="{_sx(math.log10(x), (math.log10(xlim[0]), math.log10(xlim[1])), box):.1f}" '
                 f'cy="{_sy(math.log10(y), (math.log10(ylim[0]), math.log10(ylim[1])), box):.1f}" r="5" '
                 f'fill="{C["blue"]}"/>')
        o.append(f'<text x="{_sx(math.log10(x), (math.log10(xlim[0]), math.log10(xlim[1])), box)+9:.1f}" '
                 f'y="{_sy(math.log10(y), (math.log10(ylim[0]), math.log10(ylim[1])), box)-9:.1f}" font-size="{fs(11, scale)}" '
                 f'fill="{C["dim"]}" font-family="ui-monospace,monospace">W={scan[i][0]:g}</text>')
    px = _sx(math.log10(meta["w_12"]), (math.log10(xlim[0]), math.log10(xlim[1])), box)
    py = _sy(math.log10(1.0), (math.log10(ylim[0]), math.log10(ylim[1])), box)
    o.append(f'<polygon points="{px:.1f},{py-9:.1f} {px+9:.1f},{py:.1f} {px:.1f},{py+9:.1f} {px-9:.1f},{py:.1f}" '
             f'fill="{C["red"]}"/>')
    o.append(f'<text x="{px-13:.1f}" y="{py+4:.1f}" font-size="{fs(11.5, scale)}" fill="{C["red"]}" text-anchor="end">'
             f'12 m 基线（1.0×）</text>')
    px1 = _sx(math.log10(1.0), (math.log10(xlim[0]), math.log10(xlim[1])), box)
    o.append(f'<line x1="{px1:.1f}" y1="{box[1]}" x2="{px1:.1f}" y2="{box[3]}" stroke="{C["red"]}" '
             f'stroke-width="1.4" stroke-dasharray="6 4"/>')
    o.append(f'<text x="{px1-6:.1f}" y="{box[1]+16}" font-size="{fs(11.5, scale)}" fill="{C["red"]}" text-anchor="end">指标 1 m</text>')
    o.append(f'<text x="715" y="52" font-size="{fs(12, scale)}" fill="#5b574f">两叉 <tspan font-family="ui-monospace,monospace">'
             f'W=2 m</tspan> 一档</text>')
    o.append(f'<text x="715" y="70" font-size="{fs(12, scale)}" fill="#5b574f">以 32× 压缩拿到</text>')
    o.append(f'<text x="715" y="88" font-size="{fs(12, scale)}" fill="#5b574f">0.70 m，同时满足指标；</text>')
    o.append(f'<text x="715" y="116" font-size="{fs(12, scale)}" fill="#5b574f">12 m 基线省不掉任何</text>')
    o.append(f'<text x="715" y="134" font-size="{fs(12, scale)}" fill="#5b574f">下传量（1.0×）。</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 7 代价
def chart_cost_swath(scan, scale=1.0):
    """代价一：可用幅宽随 Δ 反比收缩（单栏版 —— 原双栏图拆开，两页各用一张）。

    注意两处易碰：柱下方的 Δ 值不要重画（frame 已经把 Δ 画成坐标轴刻度了）；
    工作点 W 的标签要放在数值标签之上，否则会被高柱的数值标签压住。
    """
    w, h = 980, 260
    box = (88, 34, 900, h - 52)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="可用幅宽随抽取步长反比收缩">',
         frame(w, h, box, (0, 1.15), (0, 40), "抽取步长 Δ (m)", "可用幅宽 ±λR/(4Δ) (m)",
               xticks=[0, 0.25, 0.5, 0.75, 1.0], yticks=[0, 10, 20, 30], ylab_x=20, scale=scale)]
    for i, r in enumerate(scan):
        x, sw = r[1], r[10]
        px, py = _sx(x, (0, 1.15), box), _sy(sw, (0, 40), box)
        o.append(f'<rect x="{px-36:.1f}" y="{py:.1f}" width="72" height="{box[3]-py:.1f}" rx="4" '
                 f'fill="{SER[i]}" opacity="0.34" stroke="{SER[i]}"/>')
        o.append(f'<text x="{px:.1f}" y="{py-24:.1f}" font-size="{fs(12, scale)}" fill="{SER[i]}" '
                 f'text-anchor="middle">W = {r[0]:g} m</text>')
        o.append(f'<text x="{px:.1f}" y="{py-9:.1f}" font-size="{fs(14, scale)}" fill="#1b1a17" '
                 f'text-anchor="middle" font-family="ui-monospace,monospace">±{sw:.1f} m</text>')
    o.append('</svg>')
    return "".join(o)


def chart_cost_pslr(scan, scale=1.0):
    """代价二：可用幅宽内的最高旁瓣随 Δ 变化（单栏版）。"""
    w, h = 980, 260
    box = (88, 34, 900, h - 52)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="幅宽内最高旁瓣随抽取步长变化">',
         frame(w, h, box, (0, 1.15), (-50, 0), "抽取步长 Δ (m)", "可用幅宽内最高旁瓣 (dB)",
               xticks=[0, 0.25, 0.5, 0.75, 1.0], yticks=[-50, -40, -30, -20, -10, 0], ylab_x=20, scale=scale)]
    pts = [(r[1], r[9]) for r in scan]
    for seg in poly(pts, box, (0, 1.15), (-50, 0)):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["orange"]}" stroke-width="2.4"/>')
    for x, y in pts:
        cx, cy = _sx(x, (0, 1.15), box), _sy(y, (-50, 0), box)
        o.append(f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="5.5" fill="{C["orange"]}"/>')
        o.append(f'<text x="{cx:.1f}" y="{cy-13:.1f}" font-size="{fs(13, scale)}" fill="{C["dim"]}" '
                 f'text-anchor="middle" font-family="ui-monospace,monospace">{y:.1f} dB</text>')
    y40 = _sy(-40, (-50, 0), box)
    o.append(f'<line x1="{box[0]}" y1="{y40:.1f}" x2="{box[2]}" y2="{y40:.1f}" stroke="{C["grey"]}" '
             f'stroke-width="1.2" stroke-dasharray="4 4"/>')
    o.append(f'<text x="{box[2]-8}" y="{y40-9:.1f}" font-size="{fs(12, scale)}" fill="{C["grey"]}" '
             f'text-anchor="end">−40 dB 经验线</text>')
    o.append('</svg>')
    return "".join(o)



def rows_psf(scan, meta):
    out = []
    for i, r in enumerate(scan):
        W, D, n = r[0], r[1], int(r[2])
        meas, refv = r[5], 0.3635 * W
        cls = ' class="hi"' if i == 1 else ""
        out.append(
            f'<tr{cls}><td>{W:g} m</td><td class="num">{D:g}</td><td class="num">{n}</td>'
            f'<td class="num">{meta["N_illum"]/n:.1f}×</td><td class="num">{meas:.4f}</td>'
            f'<td class="num">{refv:.4f}</td><td class="num">{(meas-refv)/refv*100:+.1f}%</td>'
            f'<td class="num">π/{round(math.pi/r[11]):g}</td></tr>')
    return "\n".join(out)


def rows_fair(scan, meta):
    """四工作点的口径 A / B 公平对照，末尾附一行方案基线作参考锚。"""
    out = []
    for i, r in enumerate(scan):
        W, D, n, LA, LB, fi, A, B = r[0], r[1], int(r[2]), r[3], r[4], r[5], r[6], r[7]
        cls = ' class="hi"' if i == 1 else ""
        out.append(
            f'<tr{cls}><td>{W:g} m</td><td class="num">{D:g}</td><td class="num">{n}</td>'
            f'<td class="num">{meta["N_illum"]/n:.1f}×</td><td class="num">{LA:.1f} m</td><td class="num">{LB:.1f} m</td>'
            f'<td class="num">{fi:.4f}</td><td class="num">{A:.4f}</td><td class="num">{B:.4f}</td>'
            f'<td class="num">{(A-fi)/fi*100:+.1f}%</td><td class="num">{(B-fi)/fi*100:+.1f}%</td></tr>')
    # 参考行：方案口径的 12 m 基线。不是第五个工作点，也不参与口径 A / B 的比较；
    # 列出来只是给「两叉细图比基线好」这句话一个可直接对照的锚。
    out.append(
        f'<tr class="ref"><td>12 m 基线</td><td class="num">&mdash;</td>'
        f'<td class="num">{meta["N_s12"]}</td><td class="num">&mdash;</td>'
        f'<td class="num">{meta["L_sar"]:g} m</td>'
        f'<td class="num">{meta["N_s12"]*meta["dy"]:.1f} m</td>'
        f'<td class="num">{meta["w_12"]:.4f}</td>'
        f'<td class="num">&mdash;</td><td class="num">&mdash;</td>'
        f'<td class="num">&mdash;</td><td class="num">&mdash;</td></tr>')
    return chr(10).join(out)


def rows_all(scan, meta):
    out = []
    for i, r in enumerate(scan):
        W, D, n = r[0], r[1], int(r[2])
        cls = ' class="hi"' if i == 1 else ""
        out.append(
            f'<tr{cls}><td>{W:g} m</td><td class="num">{D:g}</td><td class="num">{n}</td>'
            f'<td class="num">{meta["N_illum"]/n:.1f}×</td><td class="num">π/{round(math.pi/r[11]):g}</td>'
            f'<td class="num">{r[5]:.4f}</td><td class="num">{r[8]:.3f}</td>'
            f'<td class="num">{r[6]:.4f}</td><td class="num">{r[7]:.4f}</td>'
            f'<td class="num">{r[9]:.1f}</td><td class="num">±{r[10]:.1f}</td>'
            f'<td class="num">{2*meta["lambda"]*meta["R0"]/W:.1f}</td></tr>')
    return "\n".join(out)


def rows_spec(meta, scan):
    w_x = 7.6834
    got = [(scan[0][5], meta["rho_spec"], "方位向 y", "两叉 W=0.5 m 工作点"),
           (w_x, 6.6672, "跨航迹向 x", "576 个 MIMO 虚拟相位中心"),
           (meta["rho_spec"], meta["rho_spec"], "距离向 z", "150 MHz 带宽")]
    out = []
    for g, spec, name, note in got:
        ok = g <= spec
        tag = '<span class="tag ok">满足</span>' if ok else '<span class="tag bad">不满足</span>'
        out.append(f'<tr><td>{name}</td><td class="num">{spec:.4f} m</td><td class="num">{g:.4f} m</td>'
                   f'<td class="num">{spec/g:.2f}×</td><td>{tag} <span class="sub">{note}</span></td></tr>')
    return "\n".join(out)




def rows_tradeoff(scan, meta):
    """四工作点的取舍表（分辨率 / 数据量 / 旁瓣 / 幅宽同步变化）。"""
    rows = []
    for i, r in enumerate(scan):
        W, D, n = r[0], r[1], int(r[2])
        res, psl, sw = r[5], r[9], r[10]
        margin = meta["rho_spec"] / res
        ok = res <= meta["rho_spec"]
        tag = '<span class="tag ok">可用</span>' if ok else '<span class="tag bad">不满足</span>'
        if i == 1:
            tag = '<span class="tag ok">推荐</span>'
        cls = ' class="hi"' if i == 1 else ""
        rows.append(
            f'<tr{cls}><td>{W:g} m / {D:g} m</td><td class="num">{n}</td>'
            f'<td class="num">{meta["N_illum"]/n:.1f}×</td><td class="num">{res:.4f} m</td>'
            f'<td class="num">{margin:.2f}×</td><td class="num">{psl:.1f} dB</td>'
            f'<td class="num">±{sw:.1f} m</td><td>{tag}</td></tr>')
    return chr(10).join(rows)
