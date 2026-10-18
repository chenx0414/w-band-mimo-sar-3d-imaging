#!/usr/bin/env python3
"""show-me 共享渲染库：项目进展（决策收敛 + 实跑复核）的 SVG 图表与数据装载。

被翻页汇报生成器复用：
    tools/show_me_progress_deck.py     翻页汇报版

与两叉架构那套（tools/show_me_charts.py）分开：本套的取数源不是 v5 的三口径 CSV，
而是「决策记录 + 实跑记录」——凡数值都在函数注释里标出处（ADR / ticket），
只有 M0 闭环那几张直接读 output/simulation_output_matlab_v4/算例索引.csv。

复用 show_me_charts 的 SVG 基础（_sx/_sy/frame/poly/legend/thin/fs/C）。
"""
import csv
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from show_me_charts import C, _sx, _sy, frame, fs, legend, poly  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[1]
V4 = ROOT / "output" / "simulation_output_matlab_v4"

LAM = 3.2029e-3          # 项目基准波长 (m)；c 取真值，不用 3e8 的四舍五入
LAM16 = LAM / 16         # 0.2002 mm，R1 的双程路差
S_GAM = 1.4975           # 跨航迹斜坡幅度 L_v (m/rad)，ADR-0006 §1 实跑复现
T_WIN = 0.096            # T_win = L_e / v_a = 4 m / 41.667 m/s (s)
V_A = 41.667             # 平台速度 (m/s)

CHK, CROSS = "✓", "✗"


# ---------------------------------------------------------------- 数据
def load_case_index():
    """读 output/simulation_output_matlab_v4/算例索引.csv 的三段（#10 实跑产出）。"""
    txt = (V4 / "算例索引.csv").read_text(encoding="utf-8")

    def seg(marker):
        out, on = [], False
        for ln in txt.splitlines():
            if ln.startswith(marker):
                on = True
                continue
            if on:
                if not ln.strip() or ln.startswith("#"):
                    break
                out.append(ln)
        return out

    cases = []
    for ln in seg("case_id,"):
        r = next(csv.reader([ln]))
        cases.append({"id": r[0], "pslr": float(r[6]), "entropy": float(r[7]), "corr": float(r[8])})

    zoh = []
    for ln in seg("zoh,"):
        r = next(csv.reader([ln]))
        zoh.append({"name": r[1], "f_up": float(r[2]), "adr": float(r[3]),
                    "raw": float(r[4]), "fit_sine": float(r[5]), "fit_lin": float(r[7])})
    return cases, zoh


# ---------------------------------------------------------------- 示意图基础
def box(x, y, w, h, lines, fill="#fff", stroke="#d8d0c2", fs_=11.5, scale=1.0, bold_first=True):
    o = [f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="6" fill="{fill}" stroke="{stroke}" stroke-width="1.3"/>']
    n = len(lines)
    y0 = y + h / 2 - (n - 1) * 8.5 * scale
    for i, t in enumerate(lines):
        wgt = ' font-weight="700"' if (i == 0 and bold_first) else ""
        o.append(f'<text x="{x+w/2:.1f}" y="{y0+i*17*scale:.1f}" font-size="{fs(fs_, scale)}" fill="{C["dim"]}" '
                 f'text-anchor="middle"{wgt}>{t}</text>')
    return "".join(o)


def arrow(x1, y1, x2, y2, col=None, dash=None, wdt=1.8):
    col = col or C["grey"]
    d = f' stroke-dasharray="{dash}"' if dash else ""
    return (f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{col}" '
            f'stroke-width="{wdt}"{d} marker-end="url(#ar)"/>')


def defs():
    """箭头 marker。只在模板里定义一次（重复 id 是非法 HTML），此函数作兼容占位。"""
    return ""


def chip(x, y, text, col, scale=1.0, pad=7):
    wch = len(text) * 7.6 * scale + 2 * pad
    return (f'<rect x="{x:.1f}" y="{y:.1f}" width="{wch:.1f}" height="{20*scale:.1f}" rx="10" fill="{col}" '
            f'fill-opacity="0.13" stroke="{col}"/>'
            f'<text x="{x+wch/2:.1f}" y="{y+14*scale:.1f}" font-size="{fs(11.5, scale)}" fill="{col}" '
            f'text-anchor="middle">{text}</text>'), wch


# ---------------------------------------------------------------- 图 1 工作链条
def chart_chain():
    """本次工作的四段链条（示意图，无外部数据）"""
    w, h = 980, 200
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="工作链条">']
    stages = [
        ("决策收敛", ["7 篇决策记录", "机理 · 误差源 · 耦合 · 判据"], C["blue"]),
        ("方案锁定", ["论文方案 + 11 张任务", "口径 · 骨架 · 证据顺序"], C["green"]),
        ("实跑复核", ["注入 → 成像 → 自对照", "闭环 · 保真度 · 判定表"], C["orange"]),
        ("论文骨架", ["§0–§8 已可落笔", "只剩把数跑全、把字写出来"], C["purple"]),
    ]
    bw, gap = 196, 62
    for i, (t, sub, col) in enumerate(stages):
        x = 24 + i * (bw + gap)
        o.append(f'<rect x="{x}" y="46" width="{bw}" height="96" rx="8" fill="{col}" fill-opacity="0.07" '
                 f'stroke="{col}" stroke-width="1.6"/>')
        o.append(f'<text x="{x+bw/2}" y="{76}" font-size="{fs(14)}" fill="{col}" text-anchor="middle" '
                 f'font-weight="700">{t}</text>')
        for j, s in enumerate(sub):
            o.append(f'<text x="{x+bw/2}" y="{100+j*19}" font-size="{fs(11.5)}" fill="{C["dim"]}" '
                     f'text-anchor="middle">{s}</text>')
        if i < len(stages) - 1:
            o.append(arrow(x + bw + 6, 94, x + bw + gap - 8, 94))
    o.append(f'<text x="{w/2}" y="172" font-size="{fs(12.5)}" fill="{C["grey"]}" text-anchor="middle">'
             f'裁决点只有两个：「共享同一个自由度」是否成立 · 「多大算塌」是哪一档口径</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 2 耦合：W 的双重身份
def chart_coupling():
    """W 的双重身份（ADR-0004 §1）；132× = T_dwell / T_win = 12.70 s / 96.0 ms"""
    w, h = 980, 300
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="窗口 W 的双重身份">']
    o.append(box(370, 24, 240, 62, ["窗长 W = L_e = √(Rλ) ≈ 4.00 m", "机上预求和的唯一旋钮"],
                 fill="#eef3fa", stroke=C["blue"], fs_=13))
    o.append(box(40, 140, 330, 92, ["① 压缩旋钮（频域）", "下传 1/N、等效孔径 2λR/W",
                                    "细图 ρ_细 ≈ 0.3635 W"], fill="#fdf6ef", stroke=C["orange"], fs_=12))
    o.append(box(610, 140, 330, 92, ["② 相干长度（时域）", "T_coh = W/v_a = 96.0 ms",
                                     "替 T_dwell = 12.70 s（132×）"], fill="#eef7f0", stroke=C["green"], fs_=12))
    o.append(arrow(430, 90, 250, 138, C["orange"]))
    o.append(arrow(550, 90, 730, 138, C["green"]))
    o.append(f'<text x="{w/2}" y="266" font-size="{fs(13)}" fill="{C["red"]}" text-anchor="middle" '
             f'font-weight="700">耦合 = 两者共享同一个自由度，不是并列的两个卖点</text>')
    o.append(f'<text x="{w/2}" y="288" font-size="{fs(11.5)}" fill="{C["grey"]}" text-anchor="middle">'
             f'⚠️「缩短 132×」只限机上那一步 —— 地面细支路的相干长度仍是整段驻留</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 3 误差源三层
def chart_layers():
    """误差源三层边界（ADR-0002）"""
    w, h = 980, 268
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="误差源三层">']
    rows = [
        ("刚体层", "阵列中心 5 参数 (x_c, y_c, z_c, α, γ)", "纳入模型", C["blue"], 0.42),
        ("时序层", "24 时隙 TDMA：姿态 0.016 mm、位移按槽赋位", "假设段（不单列）", C["orange"], 0.42),
        ("阵元级层", "柔性形变 / 安装与相位中心偏差", "显式排除 + 明写", C["purple"], 0.42),
    ]
    for i, (name, desc, verdict, col, _) in enumerate(rows):
        y = 26 + i * 74
        o.append(f'<rect x="24" y="{y}" width="932" height="60" rx="7" fill="{col}" fill-opacity="0.07" '
                 f'stroke="{col}"/>')
        o.append(f'<text x="46" y="{y+26}" font-size="{fs(14)}" fill="{col}" font-weight="700">{name}</text>')
        o.append(f'<text x="46" y="{y+46}" font-size="{fs(11.5)}" fill="{C["dim"]}">{desc}</text>')
        c, cw = chip(800, y + 19, verdict, col)
        o.append(c)
    o.append(f'<text x="{w/2}" y="256" font-size="{fs(12.5)}" fill="{C["dim"]}" text-anchor="middle">'
             f'不沉默忽略：排除的那一层要写出来，并引文献说明未含项的量级</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 4 pitch 惰性
def chart_pitch():
    """pitch 惰性残差 vs λ/16 门限（ADR-0002 §Decision：对称项 ≤4e−11 m、交叉项 ≤3e−8 m）"""
    w, h = 980, 300
    box_ = (96, 34, 940, 236)
    vals = [("对称主轴项 y₀²β²/H", 4e-11, C["green"]), ("x 错位交叉项", 3e-8, C["blue"]),
            ("R1 门限 λ/16 = 0.200 mm", LAM16, C["red"])]
    ylim = (1e-11, 1e-3)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="pitch 惰性残差">']
    o.append(frame(w, h, box_, (0, 1), ylim, "", "双程路差 (m)", xlog=False, ylog=True,
                   xticks=[], yticks=[1e-11, 1e-9, 1e-7, 1e-5, 1e-3], ylab_x=26))
    for i, (lab, v, col) in enumerate(vals):
        yy = box_[3] - 26 - i * 62
        x2 = _sx(math.log10(v), (math.log10(ylim[0]), math.log10(ylim[1])), box_)
        o.append(f'<rect x="{box_[0]}" y="{yy-11}" width="{x2-box_[0]:.1f}" height="22" rx="3" fill="{col}" '
                 f'fill-opacity="0.30" stroke="{col}"/>')
        o.append(f'<text x="{x2+8:.1f}" y="{yy+4}" font-size="{fs(11.5)}" fill="{C["dim"]}" '
                 f'font-family="ui-monospace,monospace">{v:.1e}</text>')
        o.append(f'<text x="{box_[0]}" y="{yy-17}" font-size="{fs(12)}" fill="{col}">{lab}</text>')
    o.append(f'<text x="{box_[0]+16}" y="{box_[3]-8}" font-size="{fs(12.5)}" fill="{C["red"]}" '
             f'font-weight="700">门限比两个残差项高约 4 个数量级</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 5 时变门限 vs 保守包络
def chart_threshold():
    """A_q,max(f, T_win) = (λ/16)/(S_γ^eff·2πf·T_win) 与保守包络（ADR-0003 §2/§4）"""
    w, h = 980, 320
    box_ = (92, 30, 936, 250)
    xlim, ylim = (0.05, 200), (1e-3, 10)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="时变门限曲线与保守包络">']
    o.append(frame(w, h, box_, xlim, ylim, "运动频率 f (Hz)", "允许的运动幅度 A (°)", xlog=True, ylog=True,
                   xticks=[0.1, 1, 10, 100], yticks=[1e-3, 1e-2, 1e-1, 1, 10], ylab_x=24))
    # 门限曲线
    pts = []
    f = xlim[0]
    while f <= xlim[1]:
        a = (LAM16 / S_GAM) / (2 * math.pi * f * T_WIN)
        pts.append((f, a * 180 / math.pi))
        f *= 1.05
    for seg in poly(pts, box_, xlim, ylim, True, True):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["red"]}" stroke-width="2.6"/>')
    # 保守包络：姿态机动 1° @0.1–1 Hz；结构振动 0.05° @10–100 Hz
    for x1, x2, a, lab, col in [(0.1, 1, 1.0, "机动档 A=1°", C["orange"]),
                                (10, 100, 0.05, "振动档 A=0.05°", C["purple"])]:
        p1 = (_sx(math.log10(x1), (math.log10(xlim[0]), math.log10(xlim[1])), box_),
              _sy(math.log10(a), (math.log10(ylim[0]), math.log10(ylim[1])), box_))
        p2 = (_sx(math.log10(x2), (math.log10(xlim[0]), math.log10(xlim[1])), box_),
              _sy(math.log10(a), (math.log10(ylim[0]), math.log10(ylim[1])), box_))
        o.append(f'<line x1="{p1[0]:.1f}" y1="{p1[1]:.1f}" x2="{p2[0]:.1f}" y2="{p2[1]:.1f}" '
                 f'stroke="{col}" stroke-width="3.4" stroke-linecap="round"/>')
        o.append(f'<text x="{p1[0]:.1f}" y="{p1[1]-9:.1f}" font-size="{fs(11.5)}" fill="{col}">{lab}</text>')
    o.append(legend([("免补偿门限 A_q,max(f, T_win)", C["red"], None)], 620, 54))
    o.append(f'<text x="936" y="272" font-size="{fs(12.5)}" fill="{C["red"]}" text-anchor="end" '
             f'font-weight="700">包络在门限之上 2–3 个数量级 → 窗内免补偿不成立</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 6 指标分配表
def chart_alloc():
    """指标分配表（ADR-0007 §5/§6；判定列取 R1 = π/8）"""
    w, h = 980, 402
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="指标分配表">']
    cols = ["1", "10", "100", "1000"]
    x0, cw = 300, 132
    o.append(f'<text x="{x0+cw*2}" y="30" font-size="{fs(12.5)}" fill="{C["dim"]}" text-anchor="middle" '
             f'font-weight="700">慢数据上送率 f_up (Hz)</text>')
    for j, c in enumerate(cols):
        o.append(f'<text x="{x0+j*cw+cw/2}" y="56" font-size="{fs(12)}" fill="{C["grey"]}" '
                 f'text-anchor="middle" font-family="ui-monospace,monospace">{c}</text>')
    rows = [
        ("姿态块 · γ 主导（预算 0.00765°）", None, None),
        ("导航级 0.0025°", [0, 0, 0, 1], C["blue"]),
        ("战术级 0.05°", [0, 0, 0, 0], C["blue"]),
        ("工业级 0.3°", [0, 0, 0, 0], C["blue"]),
        ("消费级 1°", [0, 0, 0, 0], C["blue"]),
        ("位置块 · RTK 0.03 m（z_c 预算 0.100 mm）", None, None),
        ("x_c（预算 77.6 mm）", [0, 0, 1, 1], C["green"]),
        ("y_c（预算 196 mm）", [0, 1, 1, 1], C["green"]),
        ("z_c（预算 0.100 mm）", [0, 0, 0, 0], C["red"]),
    ]
    y = 70
    for lab, marks, col in rows:
        if marks is None:
            o.append(f'<text x="30" y="{y+16}" font-size="{fs(12.5)}" fill="{C["dim"]}" font-weight="700">{lab}</text>')
            o.append(f'<line x1="30" y1="{y+24}" x2="946" y2="{y+24}" stroke="#e3ded4"/>')
            y += 34
            continue
        o.append(f'<text x="30" y="{y+21}" font-size="{fs(12)}" fill="{col}">{lab}</text>')
        for j, m in enumerate(marks):
            cx = x0 + j * cw + cw / 2
            fill = "#eef7f0" if m else "#fdf0ef"
            stroke = C["green"] if m else C["red"]
            o.append(f'<rect x="{cx-30:.1f}" y="{y+3}" width="60" height="26" rx="5" fill="{fill}" '
                     f'stroke="{stroke}" stroke-opacity="0.55"/>')
            o.append(f'<text x="{cx:.1f}" y="{y+22}" font-size="{fs(15)}" fill="{stroke}" '
                     f'text-anchor="middle">{CHK if m else CROSS}</text>')
        y += 32
    o.append(f'<text x="946" y="{y+16}" font-size="{fs(11.5)}" fill="{C["red"]}" text-anchor="end">'
             f'位置块 z_c 比 RTK 垂直精度严 500× → 单列「须窗口校正」</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 7 三档口径
def chart_ladder():
    """三档口径有序带（论文 §0.2；R1 出处 ADR-0001/0002，R2 出处 #18，R3 出处 #22）"""
    w, h = 980, 300
    box_ = (90, 96, 930, 132)
    xlim = (0.3, 11)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="三档口径">']
    o.append(frame(w, h, box_, xlim, (0, 1), "残余双程相位（以 π/8 为单位）", "",
                   xticks=[0.5, 1, 2, 3, 4, 6, 8, 10], yticks=[], ylab_x=0))
    marks = [(1, "R1", "π/8", "可忽略档", C["blue"], "6"), (4, "R3", "π/2", "细图不散焦", C["green"], "6"),
             (8, "R2", "2π", "粗图不裂（起）", C["orange"], "6"), (12, "R2", "3π", "", C["orange"], "6")]
    o.append(f'<rect x="{box_[0]:.1f}" y="{box_[1]+40}" width="{_sx(4,(xlim[0],xlim[1]),box_)-box_[0]:.1f}" '
             f'height="40" fill="{C["blue"]}" fill-opacity="0.10"/>')
    o.append(f'<rect x="{_sx(4,(xlim[0],xlim[1]),box_):.1f}" y="{box_[1]+40}" '
             f'width="{_sx(8,(xlim[0],xlim[1]),box_)-_sx(4,(xlim[0],xlim[1]),box_):.1f}" height="40" '
             f'fill="{C["green"]}" fill-opacity="0.10"/>')
    o.append(f'<rect x="{_sx(8,(xlim[0],xlim[1]),box_):.1f}" y="{box_[1]+40}" '
             f'width="{box_[2]-_sx(8,(xlim[0],xlim[1]),box_):.1f}" height="40" fill="{C["orange"]}" fill-opacity="0.10"/>')
    for xv, tag, val, sub, col, _ in marks:
        if xv > xlim[1]:
            continue
        px = _sx(xv, xlim, box_)
        o.append(f'<line x1="{px:.1f}" y1="{box_[1]+40}" x2="{px:.1f}" y2="{box_[1]+80}" stroke="{col}" stroke-width="2.4"/>')
        o.append(f'<text x="{px:.1f}" y="{box_[1]+32}" font-size="{fs(14)}" fill="{col}" text-anchor="middle" '
                 f'font-weight="700">{tag}</text>')
        o.append(f'<text x="{px:.1f}" y="{box_[1]+98}" font-size="{fs(12)}" fill="{col}" text-anchor="middle" '
                 f'font-family="ui-monospace,monospace">{val}</text>')
        if sub:
            o.append(f'<text x="{px:.1f}" y="{box_[1]+116}" font-size="{fs(11.5)}" fill="{C["grey"]}" '
                     f'text-anchor="middle">{sub}</text>')
    o.append(f'<text x="{_sx(2.6,(xlim[0],xlim[1]),box_):.1f}" y="{box_[1]+68}" font-size="{fs(12)}" '
             f'fill="{C["blue"]}" text-anchor="middle">R1 保守下界（分配表判定列）</text>')
    o.append(f'<text x="{_sx(6.1,(xlim[0],xlim[1]),box_):.1f}" y="{box_[1]+68}" font-size="{fs(12)}" '
             f'fill="{C["green"]}" text-anchor="middle">细图实测</text>')
    o.append(f'<text x="{_sx(10.2,(xlim[0],xlim[1]),box_):.1f}" y="{box_[1]+68}" font-size="{fs(12)}" '
             f'fill="{C["orange"]}" text-anchor="middle">粗图实测</text>')
    o.append(f'<text x="{w/2}" y="270" font-size="{fs(12.5)}" fill="{C["dim"]}" text-anchor="middle">'
             f'R1 是三者中唯一对粗图与细图都成立的上界 —— 这是分配表用它的理由</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 8 M0 闭环自对照
def chart_m0(cases):
    """M0 闭环指标（#10 实跑，读 算例索引.csv）；参考像为无误差基线"""
    w, h = 980, 320
    ref = {"pslr": -31.6, "entropy": 7.273, "corr": 1.0}
    ids = [c for c in cases if c["id"].startswith(("mob_", "vib_", "worst_"))]
    names = {"vib_gam005deg_f100": "γ 振动", "mob_gam1deg_f1Hz": "γ 机动",
             "mob_pos05m_f1Hz": "位置机动", "worst_allmix_f1Hz": "全参数混合"}
    order = ["vib_gam005deg_f100", "mob_gam1deg_f1Hz", "mob_pos05m_f1Hz", "worst_allmix_f1Hz"]
    byid = {c["id"]: c for c in ids}
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="M0 闭环自对照">']
    panels = [("复相关 corr（越高越好）", "corr", 0, 1.05, C["blue"]),
              ("图像熵（越低越好）", "entropy", 0, 11, C["orange"]),
              ("PSLR (dB)", "pslr", -34, 2, C["green"])]
    for pi, (title, key, lo, hi, col) in enumerate(panels):
        bx0 = 46 + pi * 312
        box_ = (bx0, 52, bx0 + 262, 246)
        o.append(f'<text x="{(box_[0]+box_[2])/2:.0f}" y="34" font-size="{fs(12.5)}" fill="{C["dim"]}" '
                 f'text-anchor="middle" font-weight="700">{title}</text>')
        o.append(frame(w, h, box_, (-0.5, 4.5), (lo, hi), "", "", xticks=[], yticks=None))
        rv = ref[key]
        ry = _sy(rv, (lo, hi), box_)
        o.append(f'<line x1="{box_[0]}" y1="{ry:.1f}" x2="{box_[2]}" y2="{ry:.1f}" stroke="{C["red"]}" '
                 f'stroke-width="1.6" stroke-dasharray="6 4"/>')
        o.append(f'<text x="{box_[2]-4}" y="{ry-6:.1f}" font-size="{fs(11)}" fill="{C["red"]}" '
                 f'text-anchor="end">参考 {rv:g}</text>')
        for i, cid in enumerate(order):
            c = byid.get(cid)
            if not c:
                continue
            cx = _sx(i, (-0.5, 4.5), box_)
            v = c[key]
            py = _sy(v, (lo, hi), box_)
            y1, y2 = min(py, ry), max(py, ry)
            o.append(f'<rect x="{cx-17:.1f}" y="{y1:.1f}" width="34" height="{max(y2-y1,1.2):.1f}" '
                     f'fill="{col}" fill-opacity="0.45" stroke="{col}"/>')
            o.append(f'<text x="{cx:.1f}" y="{y2+16:.1f}" font-size="{fs(10.5)}" fill="{C["dim"]}" '
                     f'text-anchor="middle" font-family="ui-monospace,monospace">{v:g}</text>')
            o.append(f'<text x="{cx:.1f}" y="266" font-size="{fs(11)}" fill="{C["grey"]}" '
                     f'text-anchor="middle">{names[cid]}</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 9 低阶校正保真度
def chart_loworder():
    """低阶窗口校正的粗图保真度（#18 实跑：corr vs γ̇，分档）"""
    w, h = 980, 330
    box_ = (86, 34, 700, 254)          # 右侧留出图例列，避免压到曲线与包络标注
    xlim, ylim = (0.05, 16), (0, 1.05)
    tiers = [("无校正 / 常数 / 沿航迹线性", [0.99, 0.96, 0.80, 0.39, 0.01, 0.01, 0.01, 0.01], C["red"], "7 4"),
             ("C+Lx（2 参数，含跨航迹线性）", [1.00, 1.00, 1.00, 1.00, 0.98, 0.94, 0.61, 0.11], C["orange"], None),
             ("3 参数", [1.00, 1.00, 1.00, 1.00, 1.00, 0.98, 0.94, 0.82], C["green"], None),
             ("4 参数（含交叉）", [1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 0.99, 0.95], C["blue"], None),
             ("6 参数（加二次）", [1.00] * 8, C["purple"], "2 3")]
    xs = [0.06, 0.13, 0.31, 0.63, 1.26, 3.14, 6.28, 12.57]
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="低阶校正保真度">']
    o.append(frame(w, h, box_, xlim, ylim, "姿态变化率 γ̇ (°/s)", "粗图与无误差参考的复相关 corr",
                   xlog=True, xticks=[0.1, 1, 10], yticks=[0, 0.25, 0.5, 0.75, 1.0], ylab_x=24))
    for th, lab, col in [(0.5, "corr = 0.5 判裂化", C["grey"])]:
        py = _sy(th, ylim, box_)
        o.append(f'<line x1="{box_[0]}" y1="{py:.1f}" x2="{box_[2]}" y2="{py:.1f}" stroke="{col}" '
                 f'stroke-dasharray="6 4"/>')
    # 保守包络线 6.283 °/s
    px = _sx(math.log10(6.283), (math.log10(xlim[0]), math.log10(xlim[1])), box_)
    o.append(f'<line x1="{px:.1f}" y1="{box_[1]}" x2="{px:.1f}" y2="{box_[3]}" stroke="{C["red"]}" '
             f'stroke-width="1.6" stroke-dasharray="6 4"/>')
    o.append(f'<text x="{px:.1f}" y="{box_[3]+34}" font-size="{fs(11.5)}" fill="{C["red"]}" '
             f'text-anchor="middle">↑ 保守包络 6.28 °/s</text>')
    for lab, ys, col, dash in tiers:
        dattr = f' stroke-dasharray="{dash}"' if dash else ""
        for seg in poly(list(zip(xs, ys)), box_, xlim, ylim, True, False):
            o.append(f'<polyline points="{seg}" fill="none" stroke="{col}" stroke-width="2.4"{dattr}/>')
        for xv, yv in zip(xs, ys):
            o.append(f'<circle cx="{_sx(math.log10(xv),(math.log10(xlim[0]),math.log10(xlim[1])),box_):.1f}" '
                     f'cy="{_sy(yv,ylim,box_):.1f}" r="3.2" fill="{col}"/>')
    items = [(lab, col, dash) for lab, _, col, dash in tiers]
    o.append(f'<text x="716" y="60" font-size="{fs(12.5)}" fill="{C["dim"]}" font-weight="700">'
             f'机上每窗的校正档位</text>')
    o.append(legend(items, 716, 84, dy=26))
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 10 细图容差 R3
def chart_fine():
    """细图对残余二次相位的容差（#22 实跑）"""
    w, h = 980, 306
    box_ = (92, 34, 600, 240)
    xlim, ylim = (0, 2.2), (0, 2.2)
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="细图容差 R3">']
    o.append(frame(w, h, box_, xlim, ylim, "残余二次相位 Q（以 π 为单位）", "−3 dB 主瓣增宽 (×)",
                   xticks=[0, 0.5, 1, 1.5, 2], yticks=[1, 1.2, 1.5, 2], ylab_x=24))
    o.append(f'<line x1="{box_[0]}" y1="{_sy(1.0,ylim,box_):.1f}" x2="{box_[2]}" y2="{_sy(1.0,ylim,box_):.1f}" '
             f'stroke="#e3ded4"/>')
    pts = [(0, 1.000), (0.25, 1.013), (0.5, 1.079), (0.75, 1.30), (1.0, 2.03)]
    for seg in poly(pts, box_, xlim, ylim):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["blue"]}" stroke-width="2.8"/>')
    for xv, yv in pts:
        o.append(f'<circle cx="{_sx(xv,xlim,box_):.1f}" cy="{_sy(yv,ylim,box_):.1f}" r="4" fill="{C["blue"]}"/>')
    px = _sx(0.5, xlim, box_)
    o.append(f'<line x1="{px:.1f}" y1="{box_[1]}" x2="{px:.1f}" y2="{box_[3]}" stroke="{C["green"]}" '
             f'stroke-width="2.4"/>')
    o.append(f'<text x="{px+8:.1f}" y="{box_[1]+24}" font-size="{fs(12.5)}" fill="{C["green"]}" '
             f'font-weight="700">R3 = π/2</text>')
    o.append(f'<text x="{px+8:.1f}" y="{box_[1]+42}" font-size="{fs(11.5)}" fill="{C["green"]}">'
             f'增宽 +7.9%、峰值 −0.82 dB</text>')
    o.append(f'<text x="{_sx(1.0,xlim,box_)-8:.1f}" y="{_sy(2.03,ylim,box_)+18:.1f}" font-size="{fs(11.5)}" '
             f'fill="{C["blue"]}" text-anchor="end">π：增宽 +103% → 判散焦</text>')
    # 右侧：判定
    o.append(f'<text x="640" y="70" font-size="{fs(13)}" fill="{C["dim"]}" font-weight="700">判据（与 R1/R2 不同类）</text>')
    for i, t in enumerate(["观测量 = 细图 −3 dB 主瓣增宽",
                           "阈值 = ≤ 10%",
                           "R3 = 残余双程相位 π/2",
                           "（双程路差 λ/4 = 0.801 mm）",
                           "",
                           "为什么不用 corr = 0.5：",
                           "  搬来落在 1.91π，与粗图 2π–3π",
                           "  几乎同类 → 区分不开"]):
        col = C["dim"] if i < 4 else C["grey"]
        o.append(f'<text x="640" y="{96+i*20}" font-size="{fs(11.5)}" fill="{col}">{t}</text>')
    o.append('</svg>')
    return "".join(o)


# ---------------------------------------------------------------- 图 11 后续与时间线
def chart_plan():
    """后续证据与时间线（spec #20 决定 5）"""
    w, h = 980, 268
    o = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="后续与时间线">']
    now, end = 120, 880
    y = 96
    o.append(f'<line x1="{now}" y1="{y}" x2="{end}" y2="{y}" stroke="{C["grey"]}" stroke-width="2"/>')
    for frac, lab in [(0.0, "现在\n方案已锁"), (0.26, "算力断言\n两叉深化"), (0.5, "报告更新\n挂飞清单"),
                      (0.74, "论文 I / II"), (1.0, "投稿前通稿")]:
        px = now + (end - now) * frac
        o.append(f'<circle cx="{px:.1f}" cy="{y}" r="7" fill="{C["blue"]}"/>')
        for k, ln in enumerate(lab.split("\n")):
            o.append(f'<text x="{px:.1f}" y="{y+26+k*17}" font-size="{fs(11.5)}" fill="{C["dim"]}" '
                     f'text-anchor="middle">{ln}</text>')
    o.append(f'<text x="{end}" y="{y-22}" font-size="{fs(12.5)}" fill="{C["red"]}" text-anchor="end" '
             f'font-weight="700">2027-03 挂飞实测开始 · 投稿窗口</text>')
    o.append(box(24, 26, 92, 44, ["本次汇报"], fill="#eef3fa", stroke=C["blue"], fs_=12))
    o.append(f'<text x="{w/2}" y="228" font-size="{fs(12.5)}" fill="{C["dim"]}" text-anchor="middle">'
             f'投稿时手上没有挂飞数据 —— 论证基座 = 解析预算 + 注入式自对照 + 文献锚 + 明写局限 + 挂飞清单</text>')
    o.append(f'<text x="{w/2}" y="252" font-size="{fs(11.5)}" fill="{C["grey"]}" text-anchor="middle">'
             f'七篇决策记录已冻结；口径分三档（R1/R2/R3），一条结论只引用一档</text>')
    o.append('</svg>')
    return "".join(o)
