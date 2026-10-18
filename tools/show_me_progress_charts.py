#!/usr/bin/env python3
"""show-me 共享渲染库：项目进展汇报的 SVG 图表（学术汇报版）。

设计规范（Gabberflast/academic-pptx-skill 的 communication-first 设计）：
  白色底 · 单一无衬线 · 最多三色（深蓝主色 / 中蓝强调 / 警示红）·
  无装饰图标 · 关键发现**直接标注在图上** · 轴标签 ≥ 16 pt 等效字号。

每张图 = 一页一个 exhibit；图的 viewBox 统一 980×470（≈2.1:1），
在「figure 左 / 解读右」的两栏版式里占左栏。

复用 show_me_charts 的 SVG 基础（_sx/_sy/frame/poly/legend/thin/fs）。
数值来源在函数注释里标出处（ADR / ticket）；M0 闭环一图读 算例索引.csv。
"""
import csv
import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from show_me_charts import _sx, _sy, frame, fs as _fs, legend, poly  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[1]
V4 = ROOT / "output" / "simulation_output_matlab_v4"

# ---------------------------------------------------------------- 学术三色 + 中性
C = {
    "primary": "#1F4E79",   # 深蓝：主色
    "accent":  "#2E75B6",   # 中蓝：强调
    "alert":   "#B3261E",   # 警示红：唯一强调色
    "muted":   "#5A6673",   # 说明文字
    "rule":    "#D6DEE6",   # 分隔线 / 网格
    "grid":    "#EAEFF4",
    "ink":     "#20303C",   # 正文
    "focal":   "#C8791B",   # 聚焦序列（暖色，与三色并置时只用于「焦点」）
}

LAM = 3.2029e-3          # 项目基准波长 (m)，c 取真值
LAM16 = LAM / 16         # 0.2002 mm，R1 的双程路差
S_GAM = 1.4975           # 跨航迹斜坡幅度 (m/rad)，ADR-0006 §1 实跑复现
T_WIN = 0.096            # T_win = L_e / v_a
W_MAIN, H_MAIN = 980, 442
SC = 1.30                # 全图字号放大系数（放映可读）


def fs(v, scale=SC):
    return _fs(v, scale)


# ---------------------------------------------------------------- 数据
def load_case_index():
    """读 output/simulation_output_matlab_v4/算例索引.csv 的三段（ticket #10 实跑产出）。"""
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
    return cases


# ---------------------------------------------------------------- 示意图基础
def defs():
    """箭头 marker 由模板统一定义一次（重复 id 非法），此处留空。"""
    return ""


def box(x, y, w, h, lines, fill="#fff", stroke=None, fs_=13, bold_first=True, radius=7):
    stroke = stroke or C["rule"]
    o = [f'<rect x="{x:.0f}" y="{y:.0f}" width="{w:.0f}" height="{h:.0f}" rx="{radius}" '
         f'fill="{fill}" stroke="{stroke}" stroke-width="1.6"/>']
    n = len(lines)
    step = 26 * SC / 1.6                      # 行距：跟随放大系数，避免两行贴死
    y0 = y + h / 2 - (n - 1) * step / 2 + step / 3
    for i, t in enumerate(lines):
        first = (i == 0 and bold_first)
        wgt = ' font-weight="700"' if first else ""
        col = C["primary"] if first else C["muted"]
        size = fs(fs_) if first else fs(fs_ * 0.86)   # 副行略小，两行不挤
        o.append(f'<text x="{x+w/2:.0f}" y="{y0+i*step:.0f}" font-size="{size}" fill="{col}" '
                 f'text-anchor="middle"{wgt}>{t}</text>')
    return "".join(o)


def arrow(x1, y1, x2, y2, col=None, dash=None, wdt=2.2):
    col = col or C["muted"]
    d = f' stroke-dasharray="{dash}"' if dash else ""
    return (f'<line x1="{x1:.0f}" y1="{y1:.0f}" x2="{x2:.0f}" y2="{y2:.0f}" stroke="{col}" '
            f'stroke-width="{wdt}"{d} marker-end="url(#ar)"/>')


def note(x, y, text, col=None, anchor="start", size=12.5, bold=False):
    col = col or C["muted"]
    w = ' font-weight="700"' if bold else ""
    return (f'<text x="{x:.0f}" y="{y:.0f}" font-size="{fs(size)}" fill="{col}" '
            f'text-anchor="{anchor}"{w}>{text}</text>')


def svg(w, h, label, body):
    return (f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="{label}">'
            + "".join(body) + '</svg>')


# ================================================================ 1 · 系统总览（标题页）
def chart_system():
    """系统链路示意（无外部数据；参数见 README 关键参数表）"""
    w, h = W_MAIN, 348
    o = [defs()]
    stages = [
        ("平台与阵列", ["H = 5000 m · v = 41.7 m/s", "24 发 24 收 → 576 虚拟通道"], C["primary"]),
        ("机上预求和", ["窗长 W 滑动求和 + 抽取", "下传点数降到 1/N"], C["accent"]),
        ("地面细处理", ["全参数匹配滤波", "细图 ρ ≈ 0.36W"], C["primary"]),
        ("三维像", ["跨航迹 / 方位 / 斜距", "三维分维合成"], C["accent"]),
    ]
    bw, gap, y = 208, 46, 58
    for i, (t, sub, col) in enumerate(stages):
        x = 20 + i * (bw + gap)
        o.append(box(x, y, bw, 112, [t] + sub, fill="#F7FAFD", stroke=col, fs_=14))
        if i < 3:
            o.append(arrow(x + bw + 5, y + 56, x + bw + gap - 6, y + 56, col))
    o.append(note(24, 34, "W 波段 · 150 MHz · 下视稀疏 MIMO-SAR", C["primary"], size=14, bold=True))
    o.append(note(956, 34, "本报告的窗口 = 第二段", C["muted"], anchor="end", size=13))
    o.append(arrow(300, 258, 300, 180, C["alert"], dash="7 5"))
    o.append(note(308, 290, "窗口长度同时决定：压缩多少 · 补偿多难", C["alert"], size=14, bold=True))
    return svg(w, h, "系统总览", o)


# ================================================================ 2 · 问题（两难）
def chart_problem():
    """两难示意：压缩率 ↔ 成像质量（示意图，无数值）"""
    w, h = W_MAIN, 442
    bx = (96, 52, 940, 350)
    o = [defs()]
    o.append(f'<rect x="{bx[0]}" y="{bx[1]}" width="{bx[2]-bx[0]}" height="{bx[3]-bx[1]}" '
             f'fill="#FBFCFD" stroke="{C["rule"]}"/>')
    # 横轴：不压缩 → 压缩
    o.append(note(bx[0] + 6, bx[3] + 30, "不做预求和（全量下传）", C["muted"], size=12.5))
    o.append(note(bx[2] - 6, bx[3] + 30, "预求和压缩 128×", C["muted"], anchor="end", size=12.5))
    o.append(arrow(bx[0] + 6, bx[3] + 44, bx[2] - 6, bx[3] + 44, C["muted"], wdt=2))
    o.append(note((bx[0] + bx[2]) / 2, bx[3] + 74, "机上下传数据量 →（越低越好）", C["muted"],
                  anchor="middle", size=13))
    # 一条下降（数据量）与一条问号（质量）
    o.append(f'<polyline points="{bx[0]+70},{bx[1]+70} {bx[0]+330},{bx[1]+150} {bx[0]+620},{bx[1]+215}" '
             f'fill="none" stroke="{C["accent"]}" stroke-width="4"/>')
    o.append(note(bx[0] + 86, bx[1] + 58, "下传数据量", C["accent"], size=14, bold=True))
    o.append(f'<polyline points="{bx[0]+70},{bx[1]+95} {bx[0]+330},{bx[1]+95} {bx[0]+620},{bx[1]+95}" '
             f'fill="none" stroke="{C["alert"]}" stroke-width="4" stroke-dasharray="9 6"/>')
    o.append(note(bx[0] + 86, bx[1] + 132, "成像质量 ?", C["alert"], size=14, bold=True))
    o.append(note(bx[0] + 700, bx[1] + 210, "?", C["alert"], size=64, bold=True))
    o.append(note(bx[0] + 748, bx[1] + 150, "这一步会不会", C["alert"], size=14, bold=True))
    o.append(note(bx[0] + 748, bx[1] + 176, "把质量一起压掉？", C["alert"], size=14, bold=True))
    o.append(note(bx[0] + 748, bx[1] + 250, "· 压缩与分辨率是等积的", C["muted"], size=12.5))
    o.append(note(bx[0] + 748, bx[1] + 274, "· 但运动误差是另一回事", C["muted"], size=12.5))
    return svg(w, h, "问题：压缩会不会压掉质量", o)


# ================================================================ 3 · 耦合假设（W 的双重身份）
def chart_coupling():
    """W 的双重身份（ADR-0004 §1）：132× = T_dwell / T_win = 12.70 s / 96.0 ms"""
    w, h = W_MAIN, 442
    o = [defs()]
    o.append(box(320, 26, 340, 84, ["窗长 W = L_e = √(Rλ) ≈ 4.00 m", "机上预求和的唯一旋钮"],
                 fill="#EAF1F8", stroke=C["primary"], fs_=15))
    o.append(box(30, 176, 400, 124, ["① 频域 · 压缩旋钮", "下传点数 1/N", "细图 ρ ≈ 0.3635 W"],
                 fill="#F7FAFD", stroke=C["accent"], fs_=14))
    o.append(box(550, 176, 400, 124, ["② 时域 · 相干长度", "T_coh = W/v_a = 96.0 ms",
                                      "替 T_dwell = 12.70 s（132×）"],
                 fill="#F7FAFD", stroke=C["accent"], fs_=14))
    o.append(arrow(408, 116, 250, 170, C["accent"]))
    o.append(arrow(572, 116, 730, 170, C["accent"]))
    o.append(f'<line x1="30" y1="330" x2="950" y2="330" stroke="{C["rule"]}"/>')
    o.append(note(490, 362, "两者共享同一个自由度 —— 这就是「耦合」", C["primary"],
                  anchor="middle", size=17, bold=True))
    o.append(note(490, 396, "⚠️「缩短 132×」只限机上那一步；地面细支路的相干长度仍是整段驻留",
                  C["alert"], anchor="middle", size=13))
    return svg(w, h, "窗口 W 的双重身份", o)


# ================================================================ 4 · 误差源三层
def chart_layers():
    """误差源三层边界（ADR-0002）；数值来自 ADR-0002 §3.1"""
    w, h = W_MAIN, 442
    o = [defs()]
    rows = [
        ("刚体层", "阵列中心 5 参数 (x_c, y_c, z_c, α, γ)", "纳入模型", C["primary"], "6 参数 → 指标分配"),
        ("时序层", "24 时隙 TDMA：姿态时变 0.016 mm；位移按槽赋位", "假设段 · 不单列", C["accent"], "≪ λ/16 = 0.200 mm"),
        ("阵元级层", "柔性形变 / 安装与相位中心偏差", "显式排除 + 明写", C["alert"], "引 RS2023 / JMW2023"),
    ]
    for i, (name, desc, verdict, col, quant) in enumerate(rows):
        y = 54 + i * 116
        o.append(f'<rect x="30" y="{y}" width="920" height="96" rx="8" fill="#F7FAFD" '
                 f'stroke="{col}" stroke-width="1.6"/>')
        o.append(note(56, y + 34, name, col, size=16, bold=True))
        o.append(note(56, y + 66, desc, C["ink"], size=13.5))
        o.append(note(926, y + 34, quant, C["muted"], anchor="end", size=13))
        o.append(f'<rect x="{926-len(verdict)*11-24:.0f}" y="{y+50}" width="{len(verdict)*11+24}" '
                 f'height="30" rx="15" fill="{col}" fill-opacity="0.12" stroke="{col}"/>')
        o.append(note(926 - (len(verdict) * 11 + 24) / 2, y + 70, verdict, col, anchor="middle", size=12.5))
    return svg(w, h, "误差源三层边界", o)


# ================================================================ 5 · 门限曲线 vs 保守包络
def chart_threshold():
    """A_q,max(f, T_win) = (λ/16)/(S_γ^eff·2πf·T_win) 与保守包络（ADR-0003 §2/§4）"""
    w, h = W_MAIN, 442
    bx = (104, 44, 660, 344)
    xlim, ylim = (0.05, 200), (1e-3, 10)
    o = [defs()]
    o.append(frame(w, h, bx, xlim, ylim, "运动频率 f (Hz)", "允许的运动幅度 A (°)", xlog=True, ylog=True,
                   xticks=[0.1, 1, 10, 100], yticks=[1e-3, 1e-2, 1e-1, 1, 10], ylab_x=30, scale=SC))
    pts, f = [], xlim[0]
    while f <= xlim[1]:
        a = (LAM16 / S_GAM) / (2 * math.pi * f * T_WIN) * 180 / math.pi
        if a < ylim[0]:          # 出框即停，避免折线画到坐标框外
            break
        pts.append((f, a))
        f *= 1.02
    for seg in poly(pts, bx, xlim, ylim, True, True):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["primary"]}" stroke-width="3.4"/>')
    for x1, x2, a, lab, col in [(0.1, 1, 1.0, "机动档 A = 1°", C["focal"]),
                                (10, 100, 0.05, "振动档 A = 0.05°", C["focal"])]:
        p1 = (_sx(math.log10(x1), (math.log10(xlim[0]), math.log10(xlim[1])), bx),
              _sy(math.log10(a), (math.log10(ylim[0]), math.log10(ylim[1])), bx))
        p2 = (_sx(math.log10(x2), (math.log10(xlim[0]), math.log10(xlim[1])), bx),
              _sy(math.log10(a), (math.log10(ylim[0]), math.log10(ylim[1])), bx))
        o.append(f'<line x1="{p1[0]:.0f}" y1="{p1[1]:.0f}" x2="{p2[0]:.0f}" y2="{p2[1]:.0f}" '
                 f'stroke="{col}" stroke-width="5" stroke-linecap="round"/>')
        o.append(note(p1[0], p1[1] - 12, lab, col, size=13, bold=True))
    o.append(f'<rect x="686" y="60" width="270" height="196" rx="8" fill="#FDF3F2" stroke="{C["alert"]}"/>')
    o.append(note(700, 90, "保守包络整条在门限之上", C["alert"], size=14, bold=True))
    o.append(note(700, 120, "· 超 2–3 个数量级", C["ink"], size=13))
    o.append(note(700, 148, "· γ̇ = 6.3 °/s 时窗内累积", C["ink"], size=13))
    o.append(note(700, 172, "  Δγ = 0.604° → Δφ ≈ 62 rad", C["ink"], size=13))
    o.append(note(700, 196, "  ≈ 10 圈 → 求和自相消", C["ink"], size=13))
    o.append(note(700, 228, "结论：窗内免补偿不成立", C["alert"], size=14, bold=True))
    o.append(legend([("免补偿门限", C["primary"], None), ("保守包络", C["focal"], None)], 700, 284))
    return svg(w, h, "门限曲线与保守包络", o)


# ================================================================ 6 · 指标分配表
def chart_alloc():
    """指标分配表（ADR-0007 §5/§6；判定列取 R1 = π/8）"""
    w, h = W_MAIN, 512
    o = [defs()]
    x0, cw = 330, 152
    o.append(note(x0 + cw * 2, 40, "慢数据上送率 f_up (Hz)", C["ink"], anchor="middle", size=14, bold=True))
    for j, c in enumerate(["1", "10", "100", "1000"]):
        o.append(note(x0 + j * cw + cw / 2, 70, c, C["muted"], anchor="middle", size=13))
    rows = [
        ("姿态块 · γ 主导（预算 0.00765°）", None),
        ("导航级 0.0025°", [0, 0, 0, 1]),
        ("战术级 0.05°", [0, 0, 0, 0]),
        ("工业级 0.3°", [0, 0, 0, 0]),
        ("位置块 · RTK 0.03 m", None),
        ("x_c（预算 77.6 mm）", [0, 0, 1, 1]),
        ("y_c（预算 196 mm）", [0, 1, 1, 1]),
        ("z_c（预算 0.100 mm）", [0, 0, 0, 0]),
    ]
    y = 86
    for lab, marks in rows:
        if marks is None:
            o.append(note(24, y + 18, lab, C["primary"], size=14, bold=True))
            o.append(f'<line x1="24" y1="{y+28}" x2="950" y2="{y+28}" stroke="{C["rule"]}"/>')
            y += 36
            continue
        o.append(note(24, y + 26, lab, C["ink"], size=13))
        for j, m in enumerate(marks):
            cx = x0 + j * cw + cw / 2
            col = C["primary"] if m else C["alert"]
            o.append(f'<rect x="{cx-40:.0f}" y="{y+4}" width="80" height="32" rx="6" fill="{col}" '
                     f'fill-opacity="0.10" stroke="{col}" stroke-opacity="0.6"/>')
            o.append(note(cx, y + 26, "✓" if m else "×", col, anchor="middle", size=19, bold=True))
        y += 38
    o.append(note(24, y + 34, "z_c 的预算比 RTK 垂直精度严 500× → 单列「须窗口校正」，不参档位判定",
                  C["alert"], size=13))
    o.append(note(24, y + 62, "唯一达标格（导航级 + 1000 Hz）依赖「零阶保持取半间隔」这条口径 —— 已写明",
                  C["muted"], size=12.5))
    return svg(w, h, "往数据精度与上送率指标分配表", o)


# ================================================================ 7 · 低阶校正保真度
def chart_loworder():
    """低阶窗口校正的粗图保真度（ticket #18 实跑：corr vs γ̇，分档）"""
    w, h = W_MAIN, 442
    bx = (104, 44, 660, 340)
    xlim, ylim = (0.05, 16), (0, 1.05)
    tiers = [("无校正 / 常数 / 沿航迹线性", [0.99, 0.96, 0.80, 0.39, 0.01, 0.01, 0.01, 0.01], C["alert"], "10 6"),
             ("C+Lx（2 参数，含跨航迹线性）", [1.00, 1.00, 1.00, 1.00, 0.98, 0.94, 0.61, 0.11], C["focal"], None),
             ("3 参数", [1.00, 1.00, 1.00, 1.00, 1.00, 0.98, 0.94, 0.82], C["accent"], None),
             ("4 参数（含交叉）", [1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 0.99, 0.95], C["primary"], None)]
    xs = [0.06, 0.13, 0.31, 0.63, 1.26, 3.14, 6.28, 12.57]
    o = [defs()]
    o.append(frame(w, h, bx, xlim, ylim, "姿态变化率 γ̇ (°/s)", "粗图与无误差参考的复相关 corr",
                   xlog=True, xticks=[0.1, 1, 10], yticks=[0, 0.25, 0.5, 0.75, 1.0], ylab_x=30, scale=SC))
    py = _sy(0.5, ylim, bx)
    o.append(f'<line x1="{bx[0]}" y1="{py:.0f}" x2="{bx[2]}" y2="{py:.0f}" stroke="{C["muted"]}" '
             f'stroke-dasharray="7 5"/>')
    o.append(note(bx[0] + 8, py - 10, "corr = 0.5 判裂化", C["muted"], size=12.5))
    px = _sx(math.log10(6.283), (math.log10(xlim[0]), math.log10(xlim[1])), bx)
    o.append(f'<line x1="{px:.0f}" y1="{bx[1]}" x2="{px:.0f}" y2="{bx[3]}" stroke="{C["focal"]}" '
             f'stroke-width="3" stroke-dasharray="8 5"/>')
    o.append(note(px, bx[3] + 32, "保守包络 6.28 °/s", C["focal"], anchor="middle", size=12.5, bold=True))
    for lab, ys, col, dash in tiers:
        dattr = f' stroke-dasharray="{dash}"' if dash else ""
        for seg in poly(list(zip(xs, ys)), bx, xlim, ylim, True, False):
            o.append(f'<polyline points="{seg}" fill="none" stroke="{col}" stroke-width="3.2"{dattr}/>')
    # 标注：2 参数把裂化点推过包络
    o.append(f'<circle cx="{_sx(math.log10(6.283),(math.log10(xlim[0]),math.log10(xlim[1])),bx):.0f}" '
             f'cy="{_sy(0.61,ylim,bx):.0f}" r="8" fill="none" stroke="{C["alert"]}" stroke-width="3"/>')
    o.append(f'<rect x="686" y="74" width="270" height="212" rx="8" fill="#FDF3F2" stroke="{C["alert"]}"/>')
    o.append(note(700, 104, "机上只需 3–4 个实系数", C["alert"], size=14, bold=True))
    o.append(note(700, 134, "· 无校正裂化点 ≈ 0.5 °/s", C["ink"], size=13))
    o.append(note(700, 160, "· 2 参数（含跨航迹）≈ 7.5 °/s", C["ink"], size=13))
    o.append(note(700, 186, "· 4 参数 ≳ 12.6 °/s", C["ink"], size=13))
    o.append(note(700, 212, "· 均覆盖保守包络 6.28 °/s", C["ink"], size=13))
    o.append(note(700, 248, "→ 机上每窗只加 O(1) 校正", C["alert"], size=13, bold=True))
    o.append(note(700, 272, "  主算力仍在地面", C["alert"], size=13))
    o.append(legend([(lab if len(lab) < 22 else lab[:20] + "…", col, d) for lab, _, col, d in tiers],
                    694, 320, dy=24))
    return svg(w, h, "低阶校正保真度", o)


# ================================================================ 8 · 三档口径
def chart_ladder():
    """三档口径有序带（论文 §0.2；R1 出处 ADR-0001/0002，R2 出处 #18，R3 出处 #22）"""
    w, h = W_MAIN, 442
    bx = (92, 132, 950, 262)
    xlim = (0.3, 12.4)
    o = [defs()]
    o.append(frame(w, h, bx, xlim, (0, 1), "残余双程相位（以 π/8 为单位）", "",
                   xticks=[1, 2, 4, 6, 8, 10, 12], yticks=[], ylab_x=0, scale=SC))
    o.append(f'<rect x="{_sx(1,(xlim[0],xlim[1]),bx):.0f}" y="{bx[1]+46}" '
             f'width="{_sx(4,(xlim[0],xlim[1]),bx)-_sx(1,(xlim[0],xlim[1]),bx):.0f}" height="48" '
             f'fill="{C["accent"]}" fill-opacity="0.13"/>')
    o.append(f'<rect x="{_sx(4,(xlim[0],xlim[1]),bx):.0f}" y="{bx[1]+46}" '
             f'width="{_sx(8,(xlim[0],xlim[1]),bx)-_sx(4,(xlim[0],xlim[1]),bx):.0f}" height="48" '
             f'fill="{C["primary"]}" fill-opacity="0.13"/>')
    o.append(f'<rect x="{_sx(8,(xlim[0],xlim[1]),bx):.0f}" y="{bx[1]+46}" '
             f'width="{bx[2]-_sx(8,(xlim[0],xlim[1]),bx):.0f}" height="48" fill="{C["focal"]}" fill-opacity="0.13"/>')
    for xv, tag, val, sub, col in [(1, "R1", "π/8", "可忽略档", C["accent"]),
                                   (4, "R3", "π/2", "细图不散焦", C["primary"]),
                                   (8, "R2", "2π", "粗图不裂 · 起", C["focal"])]:
        px_ = _sx(xv, xlim, bx)
        o.append(f'<line x1="{px_:.0f}" y1="{bx[1]+46}" x2="{px_:.0f}" y2="{bx[1]+94}" stroke="{col}" stroke-width="3"/>')
        o.append(note(px_, bx[1] + 34, tag, col, anchor="middle", size=17, bold=True))
        o.append(note(px_, bx[1] + 116, val, col, anchor="middle", size=14))
        o.append(note(px_, bx[1] + 138, sub, C["muted"], anchor="middle", size=12.5))
    o.append(note(_sx(2.4, xlim, bx), bx[1] + 74, "R1 保守下界（分配表判定列）", C["accent"],
                  anchor="middle", size=12.5))
    o.append(note(_sx(6.1, xlim, bx), bx[1] + 74, "细图实测", C["primary"], anchor="middle", size=12.5))
    o.append(note(_sx(10.6, xlim, bx), bx[1] + 74, "粗图实测 2π–3π", C["focal"], anchor="middle", size=12.5))
    o.append(note(490, 60, "同一个残差，对三个问题有三个门槛 —— 混用会得出相反结论",
                  C["primary"], anchor="middle", size=16, bold=True))
    return svg(w, h, "三档容差口径", o)


# ================================================================ 9 · 细图容差
def chart_fine():
    """细图对残余二次相位的容差（ticket #22 实跑）"""
    w, h = W_MAIN, 442
    bx = (104, 44, 620, 340)
    xlim, ylim = (0, 2.2), (0, 2.2)
    o = [defs()]
    o.append(frame(w, h, bx, xlim, ylim, "残余二次相位 Q（以 π 为单位）", "−3 dB 主瓣增宽 (×)",
                   xticks=[0, 0.5, 1, 1.5, 2], yticks=[1, 1.2, 1.5, 2], ylab_x=30, scale=SC))
    pts = [(0, 1.000), (0.25, 1.013), (0.5, 1.079), (0.75, 1.30), (1.0, 2.03)]
    for seg in poly(pts, bx, xlim, ylim):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["primary"]}" stroke-width="3.6"/>')
    for xv, yv in pts:
        o.append(f'<circle cx="{_sx(xv,xlim,bx):.0f}" cy="{_sy(yv,ylim,bx):.0f}" r="5" fill="{C["primary"]}"/>')
    px_ = _sx(0.5, xlim, bx)
    o.append(f'<line x1="{px_:.0f}" y1="{bx[1]}" x2="{px_:.0f}" y2="{bx[3]}" stroke="{C["alert"]}" stroke-width="3"/>')
    o.append(note(px_ + 12, bx[1] + 30, "R3 = π/2", C["alert"], size=16, bold=True))
    o.append(note(px_ + 12, bx[1] + 54, "增宽 +7.9%", C["alert"], size=13))
    o.append(note(px_ + 12, bx[1] + 76, "峰值 −0.82 dB", C["alert"], size=13))
    o.append(note(_sx(1.0, xlim, bx) - 10, _sy(2.03, ylim, bx) + 26, "π：增宽 +103% → 判散焦",
                  C["muted"], anchor="end", size=12.5))
    o.append(f'<rect x="646" y="74" width="310" height="196" rx="8" fill="#F7FAFD" stroke="{C["accent"]}"/>')
    o.append(note(660, 104, "判据与 R1 / R2 都不同类", C["primary"], size=14, bold=True))
    o.append(note(660, 134, "观测量 = 细图 −3 dB 主瓣增宽", C["ink"], size=13))
    o.append(note(660, 158, "阈值 = ≤ 10%", C["ink"], size=13))
    o.append(note(660, 182, "R3 = 残余双程相位 π/2", C["ink"], size=13))
    o.append(note(660, 206, "   （双程路差 λ/4 = 0.801 mm）", C["muted"], size=12.5))
    o.append(note(660, 240, "粗图 corr=0.5 判据搬来会落在", C["muted"], size=12.5))
    o.append(note(660, 262, "1.91π，与粗图几乎同类 → 区分不开", C["muted"], size=12.5))
    return svg(w, h, "细图容差 R3", o)


# ================================================================ 10 · 闭环自对照
def chart_m0(cases):
    """M0 闭环指标（ticket #10 实跑，读 算例索引.csv）；参考像为无误差基线"""
    w, h = W_MAIN, 442
    ref = {"corr": 1.0, "entropy": 7.273, "pslr": -31.6}
    names = {"vib_gam005deg_f100": "γ 振动", "mob_gam1deg_f1Hz": "γ 机动",
             "mob_pos05m_f1Hz": "位置机动", "worst_allmix_f1Hz": "全参数混合"}
    order = ["vib_gam005deg_f100", "mob_gam1deg_f1Hz", "mob_pos05m_f1Hz", "worst_allmix_f1Hz"]
    byid = {c["id"]: c for c in cases}
    o = [defs()]
    panels = [("复相关 corr", "corr", 0, 1.10, C["primary"]),
              ("图像熵", "entropy", 0, 11.5, C["accent"]),
              ("PSLR (dB)", "pslr", -34, 3, C["focal"])]
    for pi, (title, key, lo, hi, col) in enumerate(panels):
        bx0 = 40 + pi * 308
        bx = (bx0, 74, bx0 + 268, 330)
        o.append(note((bx[0] + bx[2]) / 2, 56, title, C["primary"], anchor="middle", size=14, bold=True))
        o.append(frame(w, h, bx, (-0.5, 4.5), (lo, hi), "", "", xticks=[], scale=SC))
        rv = ref[key]
        ry = _sy(rv, (lo, hi), bx)
        o.append(f'<line x1="{bx[0]}" y1="{ry:.0f}" x2="{bx[2]}" y2="{ry:.0f}" stroke="{C["muted"]}" '
                 f'stroke-width="2" stroke-dasharray="7 5"/>')
        o.append(note(bx[2] - 4, ry - 9, f"参考 {rv:g}", C["muted"], anchor="end", size=12))
        for i, cid in enumerate(order):
            c = byid.get(cid)
            if not c:
                continue
            cx = _sx(i, (-0.5, 4.5), bx)
            v = c[key]
            py = _sy(v, (lo, hi), bx)
            y1, y2 = min(py, ry), max(py, ry)
            o.append(f'<rect x="{cx-20:.0f}" y="{y1:.0f}" width="40" height="{max(y2-y1,1.5):.0f}" '
                     f'fill="{col}" fill-opacity="0.55" stroke="{col}"/>')
            o.append(note(cx, y2 + 20, f"{v:g}", C["ink"], anchor="middle", size=12))
            o.append(note(cx, 352, names[cid], C["muted"], anchor="middle", size=12))
    o.append(f'<rect x="946" y="74" width="0" height="0"/>')
    o.append(note(30, 400, "未补偿时保守包络算例把像打散：跨航迹波束被姿态误差移出数十个波束宽",
                  C["alert"], size=14, bold=True))
    o.append(note(30, 428, "闭环的价值 = 注入关闭时逐位复现基线，且同一套算例可被后续三张验证票共用",
                  C["ink"], size=13))
    return svg(w, h, "M0 闭环自对照", o)


# ================================================================ 11 · 证据分级
def chart_grading():
    """证据分级：哪些是实测、哪些是解析、哪些未实证（本报告自评）"""
    w, h = W_MAIN, 442
    o = [defs()]
    cols = [
        ("已实测", C["primary"], ["门限超限：免补偿不成立", "低阶校正 3–4 参数够用",
                                "粗图容差 R2 = 2π–3π", "细图容差 R3 = π/2", "判定表 28 格对齐"]),
        ("解析 / 内部自洽", C["accent"], ["门限曲线 A_q,max(f,T)", "指标分配表全部数字",
                                        "S_q^eff = L_v 的闭式", "pitch 惰性残差界"]),
        ("未实证（明写）", C["alert"], ["细图容差依赖整段相干口径", "慢数据链上送率 ≳600 Hz 是链路指标",
                                    "阵元级误差显式排除未建模", "投稿时无挂飞实测"]),
    ]
    cw = 306
    for i, (title, col, items) in enumerate(cols):
        x = 24 + i * (cw + 14)
        o.append(f'<rect x="{x}" y="54" width="{cw}" height="330" rx="9" fill="#FBFCFD" stroke="{col}" stroke-width="1.8"/>')
        o.append(f'<rect x="{x}" y="54" width="{cw}" height="46" rx="9" fill="{col}" fill-opacity="0.12"/>')
        o.append(note(x + cw / 2, 84, title, col, anchor="middle", size=15, bold=True))
        for k, it in enumerate(items):
            yy = 128 + k * 54
            o.append(f'<line x1="{x+22}" y1="{yy-8}" x2="{x+22}" y2="{yy+10}" stroke="{col}" stroke-width="3"/>')
            # 逐词折行（每行 ~16 字）
            words, line, lines = it, "", []
            for ch in words:
                if len(line) >= 16:
                    lines.append(line); line = ""
                line += ch
            lines.append(line)
            for m, ln in enumerate(lines):
                o.append(note(x + 36, yy + m * 22, ln, C["ink"], size=13))
    o.append(note(490, 420, "报告的自评：三条「未实证」写在明处，不当作结论使用", C["primary"],
                  anchor="middle", size=15, bold=True))
    return svg(w, h, "证据分级", o)


# ================================================================ 12 · 结论结构
def chart_conclusion():
    """结论结构：一句话主张 + 三个支撑（无外部数据）"""
    w, h = W_MAIN, 442
    o = [defs()]
    o.append(box(60, 40, 860, 96, ["机上预求和窗口 W 同时是压缩旋钮与运动相干长度",
                                   "取 W = L_e ≈ 4 m → 机上补偿退化为窗口内低阶校正"],
                 fill="#EAF1F8", stroke=C["primary"], fs_=16))
    sup = [("压缩 · 频域", ["下传 1/N，等积线不移动", "细图 ρ ≈ 0.3635 W"], C["accent"]),
           ("校正 · 时域", ["相干长度 529 m → 4 m（132×）", "机上 3–4 个实系数"], C["accent"]),
           ("判据 · 口径", ["R1 π/8 < R3 π/2 < R2 2π–3π", "一条结论只引一档"], C["accent"])]
    for i, (t, sub, col) in enumerate(sup):
        x = 60 + i * 296
        o.append(arrow(490, 138, x + 138, 186, C["muted"], wdt=2))
        o.append(box(x, 186, 276, 116, [t] + sub, fill="#F7FAFD", stroke=col, fs_=14))
    o.append(f'<line x1="60" y1="330" x2="920" y2="330" stroke="{C["rule"]}"/>')
    o.append(note(490, 366, "论文题目已定：机上预求和窗口与位姿误差的联合设计",
                  C["primary"], anchor="middle", size=16, bold=True))
    o.append(note(490, 396, "章节目录与证据清单已锁定；剩余四项为执行项，无待决问题",
                  C["ink"], anchor="middle", size=13.5))
    return svg(w, h, "结论结构", o)


# ================================================================ 13 · 时间线
def chart_plan():
    """后续证据与时间线（spec #20 决定 5）"""
    w, h = W_MAIN, 442
    o = [defs()]
    now, end, y = 110, 900, 210
    o.append(f'<line x1="{now}" y1="{y}" x2="{end}" y2="{y}" stroke="{C["rule"]}" stroke-width="4"/>')
    for frac, lab, col in [(0.0, "现在\n方案已锁定", C["primary"]),
                           (0.28, "算力断言\n两叉稳健性", C["accent"]),
                           (0.55, "报告更新\n挂飞清单", C["accent"]),
                           (0.8, "论文 I / II", C["accent"]),
                           (1.0, "投稿前通稿", C["primary"])]:
        px_ = now + (end - now) * frac
        o.append(f'<circle cx="{px_:.0f}" cy="{y}" r="10" fill="{col}"/>')
        for k, ln in enumerate(lab.split("\n")):
            o.append(note(px_, y + 34 + k * 24, ln, C["ink"], anchor="middle", size=13,
                          bold=(k == 0)))
    o.append(note(end, y - 40, "2027-03 · 挂飞实测开始 · 投稿窗口", C["alert"], anchor="end",
                  size=14, bold=True))
    o.append(box(24, 44, 300, 92, ["本次汇报：成果与边界", "剩余四项均为执行，不再有决策"],
                 fill="#EAF1F8", stroke=C["primary"], fs_=14))
    o.append(note(30, 330, "投稿时手上没有挂飞数据 —— 论证基座 = 解析预算 + 注入式自对照 + 文献锚 + 明写局限 + 挂飞清单",
                  C["primary"], size=14, bold=True))
    o.append(note(30, 362, "七篇决策记录已冻结；实跑只补数、不改决定（这是保证内部一致性的纪律）",
                  C["ink"], size=13))
    return svg(w, h, "后续与时间线", o)
