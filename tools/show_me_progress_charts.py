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
    """系统链路示意（无外部数据；参数见 README 关键参数表）

    对齐约定：四个方框的坐标一律由 X0/BW/GAP 算出，红箭头与红标签也用同一个
    盒子中心（原先手写 326，而盒子中心实际随 X0=30 变成 370，箭头因此偏左 44 px）。
    """
    w, h = W_MAIN, 300
    X0, BW, GAP, Y, BH = 30, 200, 40, 52, 112
    stages = [
        ("平台与阵列", ["H = 5000 m · v = 41.7 m/s", "24 发 24 收 → 576 虚拟通道"], C["primary"]),
        ("机上预求和", ["窗长 W 滑动求和 + 抽取", "下传点数降到 1/N"], C["accent"]),
        ("地面细处理", ["全参数匹配滤波", "细图 ρ ≈ 0.36W"], C["primary"]),
        ("三维像", ["跨航迹 / 方位 / 斜距", "三维分维合成"], C["accent"]),
    ]
    o = [defs()]
    for i, (t, sub, col) in enumerate(stages):
        x = X0 + i * (BW + GAP)
        o.append(box(x, Y, BW, BH, [t] + sub, fill="#F7FAFD", stroke=col, fs_=14))
        if i < 3:
            o.append(arrow(x + BW + 5, Y + 56, x + BW + GAP - 6, Y + 56, col))

    # 标题行：左标签贴第一个框左边，右标签贴最后一个框右边
    x_last = X0 + 3 * (BW + GAP)
    o.append(note(X0, 34, "W 波段 · 150 MHz · 下视稀疏 MIMO-SAR", C["primary"], size=14, bold=True))
    o.append(note(x_last + BW, 34, "本报告讨论的环节：第二段", C["muted"], anchor="end", size=13))

    # 红箭头指向第二个框（机上预求和）的中心线，标签同一条中线居中
    cx = X0 + (BW + GAP) + BW / 2
    o.append(arrow(cx, 246, cx, Y + BH + 4, C["alert"], dash="7 5"))
    o.append(note(cx, 274, "窗口长度同时决定压缩比与相干长度", C["alert"],
                  anchor="middle", size=14, bold=True))
    return svg(w, h, "系统总览", o)


# ================================================================ 2 · 问题（等积线）
# ticket17_算力拆分说明.md §4 四档实跑读数：(W m, N_st, ρ 实测 m)
EQ_CASES = [(0.5, 4228, 0.1747), (1.0, 2112, 0.3492), (2.0, 1054, 0.6983), (4.0, 525, 1.4001)]


def chart_problem():
    """为什么压缩要付代价：四个实测点落在一条斜率 −1 的「等积线」上（ticket #17）

    版式约束（避免出框）：
      · 说明卡的行数 × 行距必须 ≤ 卡高 —— 旧版 11 行 × 22 = 220 从 y=124 起排，
        末行落在 344，超出卡底 336，最后一个词就压在边框上；
        这里改为「标题 + 至多 5 段」并把行距、起始位一起算进卡高。
      · 末点（W = 4 m）标签朝左，与说明卡留 ≥ 80 px 空隙。
    """
    w, h = W_MAIN, 442
    bx = (108, 62, 596, 330)
    card = (612, 62, 956, 284)
    xlim, ylim = (0.12, 2.0), (400, 5600)          # 双对数
    o = [defs()]
    o.append(frame(w, h, bx, xlim, ylim, "细图分辨率 ρ（m）→ 越右越粗",
                   "下传点数 N_st（↓ 越省）",
                   xlog=True, ylog=True,
                   xticks=[0.2, 0.5, 1.0, 2.0], yticks=[400, 1000, 2000, 5000],
                   xlab_y=bx[3] + 48, ylab_x=24, scale=SC))

    def PX(v):
        return _sx(math.log10(v), (math.log10(xlim[0]), math.log10(xlim[1])), bx)

    def PY(v):
        return _sy(math.log10(v), (math.log10(ylim[0]), math.log10(ylim[1])), bx)

    # 等积线 N_st × ρ = 737（双对数下斜率 −1）
    o.append(f'<line x1="{PX(0.12):.0f}" y1="{PY(737/0.12):.0f}" '
             f'x2="{PX(2.0):.0f}" y2="{PY(737/2.0):.0f}" '
             f'stroke="{C["focal"]}" stroke-width="2.6" stroke-dasharray="9 6"/>')

    # 四个实跑点；末点靠右边界，标签统一朝左（anchor=end），避免顶到说明卡
    for W, N, rho in EQ_CASES:
        x_, y_ = PX(rho), PY(N)
        # 末点 (W=4) 右侧 60 px 即绘图区右边界，标签必须朝左；其余朝右
        dx, anc = (-11, "end") if W >= 4 else (11, "start")
        o.append(f'<circle cx="{x_:.0f}" cy="{y_:.0f}" r="6.5" fill="{C["primary"]}"/>')
        o.append(note(x_ + dx, y_ - 10, f"W = {W:g} m", C["primary"], anchor=anc, size=11.5, bold=True))
        o.append(note(x_ + dx, y_ + 8, f"{N} 点 · ρ {rho:.3g} m", C["muted"], anchor=anc, size=10))

    # 斜率标注：左下贴着等积线尾巴的空白
    o.append(note(PX(0.125), PY(700), "N_st × ρ ≈ 737 m·点", C["focal"], size=11.5, bold=True))
    o.append(note(PX(0.125), PY(550), "双对数下斜率 −1", C["focal"], size=10.5))

    # ── 说明卡：卡高收到内容下沿 + 内边距，不留大片空白
    o.append(f'<rect x="{card[0]}" y="{card[1]}" width="{card[2]-card[0]}" '
             f'height="{card[3]-card[1]}" rx="8" fill="#FDF3F2" stroke="{C["alert"]}"/>')
    lx = card[0] + 14
    o.append(note(lx, card[1] + 28, "压缩不是白拿的", C["alert"], size=13.5, bold=True))
    blocks = [
        [("只有一条线", C["primary"], True),
         ("点数与分辨率互为倒数；", C["ink"], False),
         ("省一个数量级，就得接受", C["ink"], False),
         ("粗一个数量级。", C["ink"], False)],
        [("所以本文不主张", C["primary"], True),
         ("「分辨率更高」——", C["primary"], True),
         ("这个卖点不成立，问题", C["muted"], False),
         ("要换到另一条链。", C["muted"], False)],
    ]
    yy = card[1] + 54
    for bi, blk in enumerate(blocks):
        if bi:
            yy += 18                                     # 段间留白
            o.append(f'<line x1="{lx}" y1="{yy-12}" x2="{card[2]-14}" y2="{yy-12}" '
                     f'stroke="{C["rule"]}"/>')
        for ln, col, bd in blk:
            o.append(note(lx, yy, ln, col, size=11.5, bold=bd))
            yy += 19
    return svg(w, h, "问题：压缩与分辨率的等积线", o)


# ================================================================ 3 · 耦合假设（W 的双重身份）
def chart_coupling():
    """W 的双重身份（ADR-0004 §1）：132× = T_dwell / T_win = 12.70 s / 96.0 ms"""
    w, h = W_MAIN, 442
    o = [defs()]
    o.append(box(320, 26, 340, 84, ["窗长 W = L_e = √(Rλ) ≈ 4.00 m", "机上预求和的窗长参数"],
                 fill="#EAF1F8", stroke=C["primary"], fs_=15))
    o.append(box(30, 176, 400, 124, ["① 频域 · 压缩旋钮", "下传点数 1/N", "细图 ρ ≈ 0.3635 W"],
                 fill="#F7FAFD", stroke=C["accent"], fs_=14))
    o.append(box(550, 176, 400, 124, ["② 时域 · 相干长度", "T_coh = W/v_a = 96.0 ms",
                                      "替 T_dwell = 12.70 s（132×）"],
                 fill="#F7FAFD", stroke=C["accent"], fs_=14))
    o.append(arrow(408, 116, 250, 170, C["accent"]))
    o.append(arrow(572, 116, 730, 170, C["accent"]))
    o.append(f'<line x1="30" y1="330" x2="950" y2="330" stroke="{C["rule"]}"/>')
    o.append(note(490, 362, "两者由同一个窗长 W 控制，不能分开设计", C["primary"],
                  anchor="middle", size=17, bold=True))
    o.append(note(490, 396, "132× 的缩短只发生在机上那一步；地面细支路的相干长度仍是整段驻留",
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
    """免补偿门限 vs 保守包络（ADR-0003 §2/§4）

    三处版式修正：
      · 画布 980→780：本页在左栏里按栏宽缩放，980 宽时正文只剩 10 px 量级；
      · 纵轴下界放到 1e-4：原 1e-3 会在 f≈10 Hz 处截断曲线，右半张图没有线；
      · 运动档标签按其带宽决定贴左端还是右端，右档贴右端朝内，不再溢出到说明卡。
    """
    w, h = 780, 392
    bx = (84, 56, 556, 300)
    card = (570, 56, 776, 300)
    xlim, ylim = (0.05, 200), (1e-4, 10)
    A = lambda f: (LAM16 / S_GAM) / (2 * math.pi * f * T_WIN) * 180 / math.pi

    o = [defs()]
    o.append(frame(w, h, bx, xlim, ylim, "运动频率 f (Hz)", "允许的运动幅度 A (°)",
                   xlog=True, ylog=True,
                   xticks=[0.1, 1, 10, 100], yticks=[1e-4, 1e-3, 1e-2, 1e-1, 1, 10],
                   xlab_y=bx[3] + 46, ylab_x=22, scale=SC))

    def PX(v):
        return _sx(math.log10(v), (math.log10(xlim[0]), math.log10(xlim[1])), bx)

    def PY(v):
        return _sy(math.log10(v), (math.log10(ylim[0]), math.log10(ylim[1])), bx)

    pts, f = [], xlim[0]
    while f <= xlim[1]:
        a = A(f)
        if a < ylim[0]:
            break
        pts.append((f, a))
        f *= 1.02
    for seg in poly(pts, bx, xlim, ylim, True, True):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["primary"]}" stroke-width="3.4"/>')

    # 门限曲线标签：右上空白区（曲线斜向右下，右上必空）
    o.append(note(PX(4.2), PY(1.9), "免补偿门限", C["primary"], size=12.5, bold=True))
    o.append(note(PX(4.2), PY(1.05), "A_q,max(f, T_win)", C["primary"], size=11.5, bold=True))
    o.append(note(PX(4.2), PY(0.55), "线上方 = 必须补偿", C["muted"], size=10.5))

    # 两个运动档：频带 × 幅度包络
    # label_side: "left" 贴左端朝右；"right" 贴右端朝左（防溢出画布）
    bands = [(0.1, 1.0, 1.0, "机动档 A = 1° · 0.1–1 Hz", "left", C["focal"]),
             (10.0, 100.0, 0.05, "振动档 A = 0.05° · 10–100 Hz", "right", C["focal"])]
    for f1, f2, amp, lab, side, col in bands:
        x1, x2, yy = PX(f1), PX(f2), PY(amp)
        o.append(f'<line x1="{x1:.0f}" y1="{yy:.0f}" x2="{x2:.0f}" y2="{yy:.0f}" '
                 f'stroke="{col}" stroke-width="5" stroke-linecap="round"/>')
        if side == "left":
            o.append(note(x1, yy - 10, lab, col, size=11, bold=True))
        else:
            o.append(note(x2, yy - 10, lab, col, anchor="end", size=11, bold=True))
        for fxv in (f1, f2):
            xv, thr = PX(fxv), PY(A(fxv))
            r = amp / A(fxv)
            o.append(f'<line x1="{xv:.0f}" y1="{yy:.0f}" x2="{xv:.0f}" y2="{thr:.0f}" '
                     f'stroke="{col}" stroke-width="1.5" stroke-dasharray="4 3"/>')
            o.append(f'<circle cx="{xv:.0f}" cy="{thr:.0f}" r="3.5" fill="{col}"/>')
            # 倍数贴竖线右侧；最右一条（f2=100 Hz）右侧即画布边缘，翻到左侧
            if fxv == f2 and f2 >= 100:
                o.append(note(xv - 6, (yy + thr) / 2 + 4, f"×{r:.0f}", C["alert"],
                              anchor="end", size=11.5, bold=True))
            else:
                o.append(note(xv + 6, (yy + thr) / 2 + 4, f"×{r:.0f}", C["alert"],
                              size=11.5, bold=True))

    # 右侧结论卡
    o.append(f'<rect x="{card[0]}" y="{card[1]}" width="{card[2]-card[0]}" '
             f'height="{card[3]-card[1]}" rx="8" fill="#FDF3F2" stroke="{C["alert"]}"/>')
    lx = card[0] + 14
    o.append(note(lx, card[1] + 28, "整条曲线都在包络下方", C["alert"], size=13.5, bold=True))
    lines = [("免补偿门限", C["primary"], True),
             ("γ̇ ≤ 0.080 °/s · ż_c ≤ 1.04 mm/s", C["ink"], False),
             ("", C["muted"], False),
             ("保守包络", C["primary"], True),
             ("机动 6.3 °/s → ×79", C["ink"], False),
             ("振动 31.4 °/s → ×394", C["ink"], False),
             ("", C["muted"], False),
             ("差的是结构，不是余量", C["alert"], True),
             ("窗内求和失相干 → 粗图不可用", C["ink"], False),
             ("γ̇=6.3 °/s 时窗内 Δφ≈62 rad", C["muted"], False),
             ("（≈10 圈）", C["muted"], False)]
    for k, (ln, col, bd) in enumerate(lines):
        o.append(note(lx, card[1] + 44 + k * 19, ln, col, size=10.5, bold=bd))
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
    o.append(note(24, y + 62, "唯一达标格（导航级 + 1000 Hz）依赖「零阶保持取半间隔」口径，已在表中写明",
                  C["muted"], size=12.5))
    return svg(w, h, "位姿精度与上送率指标分配表", o)


# ================================================================ 7 · 低阶校正保真度
def chart_loworder():
    """低阶窗口校正的粗图保真度（ticket #18 实跑：corr vs γ̇，分档）

    这一页要回答的只有一句：**加几个系数，边界推到哪**。所以不画四条完整曲线互相
    比较（读者得自己找四个交点），而是：
      · 曲线在跌破 corr=0.5 之后转淡色虚线，表示已失效；
      · 在 corr=0.5 线上把三个边界点串成一条阶梯，边界值直接标在点上；
      · 保守包络画成竖带：边界落在带右侧 = 达标，左侧 = 不达标，由几何位置读出。
    """
    w, h = 780, 420
    bx = (96, 66, 548, 318)
    xlim, ylim = (0.05, 20), (0, 1.05)
    xs = [0.06, 0.13, 0.31, 0.63, 1.26, 3.14, 6.28, 12.57]
    tiers = [
        ("无校正 / 常数 / 沿航迹线性", [0.99, 0.96, 0.80, 0.39, 0.01, 0.01, 0.01, 0.01],
         C["alert"], "10 6"),
        ("C+Lx（2 参数）", [1.00, 1.00, 1.00, 1.00, 0.98, 0.94, 0.61, 0.11], C["focal"], None),
        ("3 参数", [1.00, 1.00, 1.00, 1.00, 1.00, 0.98, 0.94, 0.82], C["accent"], None),
        ("4 参数（含交叉）", [1.00, 1.00, 1.00, 1.00, 1.00, 1.00, 0.99, 0.95], C["primary"], None),
    ]
    o = [defs()]
    o.append(frame(w, h, bx, xlim, ylim, "姿态变化率 γ̇ (°/s)", "粗图复相关 corr",
                   xlog=True, xticks=[0.1, 1, 10], yticks=[0, 0.25, 0.5, 0.75, 1.0],
                   xlab_y=bx[3] + 46, ylab_x=26, scale=SC))

    def LX(v):
        return _sx(math.log10(v), (math.log10(xlim[0]), math.log10(xlim[1])), bx)

    def LY(v):
        return _sy(v, ylim, bx)

    # ① 保守包络竖带
    x_env = LX(6.283)
    o.append(f'<rect x="{x_env:.0f}" y="{bx[1]}" width="{bx[2]-x_env:.0f}" '
             f'height="{bx[3]-bx[1]}" fill="{C["focal"]}" fill-opacity="0.10"/>')
    o.append(f'<line x1="{x_env:.0f}" y1="{bx[1]}" x2="{x_env:.0f}" y2="{bx[3]}" '
             f'stroke="{C["focal"]}" stroke-width="2" stroke-dasharray="8 5"/>')
    # 包络说明写在带内顶部（带内只有曲线右段，顶部空白）
    o.append(note(x_env + 7, bx[1] + 15, "保守包络", C["focal"], size=10.5, bold=True))
    o.append(note(x_env + 7, bx[1] + 29, "6.28 °/s", C["focal"], size=10.5, bold=True))

    # ② corr = 0.5 判定线
    y05 = LY(0.5)
    o.append(f'<line x1="{bx[0]}" y1="{y05:.0f}" x2="{bx[2]}" y2="{y05:.0f}" '
             f'stroke="{C["muted"]}" stroke-dasharray="7 5"/>')
    o.append(note(bx[0] + 6, y05 - 8, "corr = 0.5 判失相干", C["muted"], size=10.5))

    # ③ 四条曲线：跌破 0.5 后转淡
    # 关键：穿越 corr=0.5 的那一段必须**在交点处切开并接上**，否则 live / dead 两段
    # 之间会留一个采样间隔的空缺，曲线看起来是断的（旧版就是这样断在中间）。
    for lab, ys, col, dash in tiers:
        live, dead = [], []
        for i in range(len(xs) - 1):
            (x1, y1), (x2, y2) = (xs[i], ys[i]), (xs[i + 1], ys[i + 1])
            if y1 >= 0.5:
                live.append((x1, y1))
            if (y1 - 0.5) * (y2 - 0.5) < 0:          # 本段穿越 0.5：插值出交点
                f = (y1 - 0.5) / (y1 - y2)            # 线性插值（纵轴是线性的）
                xc = x1 * (x2 / x1) ** f              # 横轴是对数：在 log 上插值
                live.append((xc, 0.5))
                dead.append((xc, 0.5))
            if y2 < 0.5:
                dead.append((x2, y2))
        if ys[-1] >= 0.5:
            live.append((xs[-1], ys[-1]))
        dattr = f' stroke-dasharray="{dash}"' if dash else ""
        for seg in poly(live, bx, xlim, ylim, True, False):
            o.append(f'<polyline points="{seg}" fill="none" stroke="{col}" stroke-width="3"{dattr}/>')
        for seg in poly(dead, bx, xlim, ylim, True, False):
            o.append(f'<polyline points="{seg}" fill="none" stroke="{col}" stroke-width="2" '
                     f'stroke-opacity="0.30" stroke-dasharray="4 4"/>')

    # ④ 三个边界点 + 阶梯：本页的结论就是这条阶梯
    # 7.5 与 12.57 在对数轴上只隔 ~40 px，两组标签必须分居线上下，否则互压
    steps = [(0.5, "无校正", "0.5", "below"), (7.5, "2 参数", "7.5", "above"),
             (12.57, "3–4 参数", "≥12.6", "below")]
    lx = [LX(g) for g, _, _, _ in steps]
    o.append(f'<polyline points="{" ".join(f"{x:.0f},{y05:.0f}" for x in lx)}" '
             f'fill="none" stroke="{C["alert"]}" stroke-width="2.4"/>')
    for (g, lab, val, side), x_ in zip(steps, lx):
        o.append(f'<circle cx="{x_:.0f}" cy="{y05:.0f}" r="6" fill="#fff" '
                 f'stroke="{C["alert"]}" stroke-width="2.6"/>')
        # 交替上下放标签：相邻两点 x 距 ~110 px，上下错开即不重叠
        if side == "below":
            o.append(note(x_, y05 + 20, val + " °/s", C["alert"], anchor="middle", size=11, bold=True))
            o.append(note(x_, y05 + 34, lab, C["alert"], anchor="middle", size=10))
        else:
            o.append(note(x_, y05 - 15, val + " °/s", C["alert"], anchor="middle", size=11, bold=True))
            o.append(note(x_, y05 - 29, lab, C["alert"], anchor="middle", size=10))

    # ⑤ 右侧结论卡（高度收到内容，不溢出底边）
    cx = 560
    cbot = bx[3] - 52
    o.append(f'<rect x="{cx}" y="{bx[1]}" width="{776-cx}" height="{cbot-bx[1]}" '
             f'rx="8" fill="#FDF3F2" stroke="{C["alert"]}"/>')
    o.append(note(cx + 12, bx[1] + 24, "边界被推到哪", C["alert"], size=12.5, bold=True))
    rows = [("无校正", "0.5 °/s", C["alert"], "10 6"),
            ("2 参数", "7.5 °/s", C["focal"], None),
            ("3–4 参数", "≥12.6 °/s", C["accent"], None)]
    yy = bx[1] + 50
    for lab, val, col, dash in rows:
        dattr = f' stroke-dasharray="{dash}"' if dash else ""
        o.append(f'<line x1="{cx+12}" y1="{yy-4}" x2="{cx+30}" y2="{yy-4}" stroke="{col}" '
                 f'stroke-width="3"{dattr}/>')
        o.append(note(cx + 36, yy, lab, C["ink"], size=10.5))
        o.append(note(cx + 36, yy + 15, val, col, size=10.5, bold=True))
        yy += 38
    o.append(f'<line x1="{cx+12}" y1="{yy-8}" x2="{776-12}" y2="{yy-8}" stroke="{C["rule"]}"/>')
    o.append(note(cx + 12, yy + 14, "3 参数起已越过包络", C["primary"], size=11, bold=True))

    # ⑥ 底部一句结论，横跨图宽
    o.append(note(16, 400, "边界从 0.5 °/s 推到 ≥12.6 °/s（约 25×）—— 每窗只加 O(1) 校正，主算力仍在地面。",
                  C["primary"], size=11.5, bold=True))
    return svg(w, h, "低阶校正保真度", o)


# ================================================================ 8 · 三档口径
def chart_ladder():
    """三档口径的宽窄对比（论文 §0.2；R1←ADR-0001/0002，R2←#18，R3←#22）

    两处关键改动：
      · 画布收到 780×400（原 980×442）。这一页在「图左 / 解读右」的左栏里，
        按栏宽等比缩放，画布越窄 → 字号相对越大；980 宽时正文只剩 10 px 量级，放映看不清。
      · 阈值文案全部移到左侧标签列，标尺条内只留「×N」；「实测失相干区」画成
        贯穿全高的竖向斜纹列（x = 16–24），与三条标尺互不重叠。
    """
    w, h = 780, 430
    bx = (162, 88, 762, 300)
    xlim = (0.0, 30.0)                 # 单位：π/8
    o = [defs()]
    o.append(frame(w, h, bx, xlim, (0, 1), "残余双程相位（以 π/8 为单位）", "",
                   xticks=[1, 4, 8, 12, 16, 20, 24], yticks=[], ylab_x=0,
                   xlab_y=bx[3] + 28, scale=SC))

    def PX(v):
        return _sx(v, xlim, bx)

    rows = [
        # (y中心, 档, 观测量, 阈值文案, 合格区右端, 倍数, 颜色)
        (136, "R1", "双程相位", "π/8 = 0.393 rad", 1, "×1", C["accent"]),
        (206, "R3", "细图 −3 dB 主瓣增宽", "π/2 = 1.571 rad", 4, "×4", C["primary"]),
        (276, "R2", "粗图复相关 corr", "2π = 6.28 rad", 16, "×16", C["focal"]),
    ]
    hgt = 46
    for y, tag, obs, thr, right, mult, col in rows:
        top = y - hgt // 2
        o.append(f'<rect x="{PX(0):.0f}" y="{top}" width="{PX(right)-PX(0):.0f}" height="{hgt}" '
                 f'fill="{col}" fill-opacity="0.16"/>')
        o.append(f'<line x1="{PX(right):.0f}" y1="{top}" x2="{PX(right):.0f}" y2="{top+hgt}" '
                 f'stroke="{col}" stroke-width="3"/>')
        # 左侧标签列：档号 / 观测量 / 阈值（口径不省略）
        o.append(note(16, y - 9, tag, col, size=18, bold=True))
        o.append(note(16, y + 9, obs, C["muted"], size=10.5))
        o.append(note(16, y + 27, thr, col, size=11, bold=True))
        # 条内只留倍数；R2 的右端正好是斜纹带起点，标签翻到边界左侧
        if right >= 16:
            o.append(note(PX(right) - 8, y + 5, mult, col, anchor="end", size=13, bold=True))
        else:
            o.append(note(PX(right) + 8, y + 5, mult, col, size=13, bold=True))

    # 实测失相干区：贯穿全高的斜纹列（x = 16–24）
    o.append(f'<rect x="{PX(16):.0f}" y="{bx[1]}" width="{PX(24)-PX(16):.0f}" '
             f'height="{bx[3]-bx[1]}" fill="{C["focal"]}" fill-opacity="0.10" '
             f'stroke="{C["focal"]}" stroke-dasharray="5 4"/>')
    o.append(note((PX(16) + PX(24)) / 2, bx[1] + 20, "实测失相干区", C["focal"],
                  anchor="middle", size=11, bold=True))
    o.append(note((PX(16) + PX(24)) / 2, bx[1] + 36, "2π–3π", C["focal"],
                  anchor="middle", size=10.5))

    o.append(note(w / 2, 54, "同一残余相位，三个判据的合格区宽窄差 4–24 倍",
                  C["primary"], anchor="middle", size=15, bold=True))
    o.append(note(16, 386, "引用规则：一条结论只引一档，并写明档位与观测量；",
                  C["alert"], size=11.5, bold=True))
    o.append(note(16, 408, "用粗图的 corr 判据去判细图，会得出与实测相反的结论。",
                  C["alert"], size=11.5, bold=True))
    return svg(w, h, "三档容差口径", o)


# ================================================================ 9 · 细图容差
def chart_fine():
    """细图对残余二次相位的容差（ticket #22 实跑）

    版式要点（修掉的三处问题）：
      · 合格带必须在 frame() 之后画 —— frame 先铺一层白底，画在前面会被盖掉；
      · 横向只走满一个「π」区间（Q ∈ [0, 1.1]），不留半幅空白；
      · 右侧说明卡与纵轴各自留足宽度，长串（λ/4 = 0.801 mm）不再溢出卡片。
    """
    w, h = W_MAIN, 442
    bx = (100, 56, 620, 352)          # 绘图区：宽 520，纵轴标签不挤
    card = (654, 56, 956, 330)        # 说明卡：宽 302，高度收到内容下沿
    xlim, ylim = (0, 1.1), (1.0, 2.2)
    pts = [(0, 1.000), (0.25, 1.013), (0.5, 1.079), (0.75, 1.30), (1.0, 2.03)]

    def px_(q):
        return _sx(q, xlim, bx)

    def py_(g):
        return _sy(g, ylim, bx)

    o = [defs()]
    o.append(frame(w, h, bx, xlim, ylim, "残余二次相位 Q（以 π 为单位）", "−3 dB 主瓣增宽 (×)",
                   xticks=[0, 0.25, 0.5, 0.75, 1.0], yticks=[1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2],
                   xlab_y=bx[3] + 54, ylab_x=28, scale=SC))

    # ① 合格带（判据的「合格」一侧）—— 必须画在 frame 之后
    y_ok = py_(1.10)
    o.append(f'<rect x="{bx[0]}" y="{y_ok:.0f}" width="{bx[2]-bx[0]}" '
             f'height="{bx[3]-y_ok:.0f}" fill="{C["accent"]}" fill-opacity="0.16"/>')
    o.append(f'<line x1="{bx[0]}" y1="{y_ok:.0f}" x2="{bx[2]}" y2="{y_ok:.0f}" '
             f'stroke="{C["accent"]}" stroke-width="1.6" stroke-dasharray="6 4"/>')

    # ② 散焦区：增宽 ×2（+100%）以上整片标红 —— 与「判散焦」的说法同一把尺
    y_d = py_(2.0)
    o.append(f'<rect x="{bx[0]}" y="{bx[1]}" width="{bx[2]-bx[0]}" height="{y_d-bx[1]:.0f}" '
             f'fill="{C["alert"]}" fill-opacity="0.07"/>')
    o.append(f'<line x1="{bx[0]}" y1="{y_d:.0f}" x2="{bx[2]}" y2="{y_d:.0f}" '
             f'stroke="{C["alert"]}" stroke-width="1.4" stroke-dasharray="4 4"/>')

    # ③ 曲线 + 采样点：数值直接标在点上
    for seg in poly(pts, bx, xlim, ylim):
        o.append(f'<polyline points="{seg}" fill="none" stroke="{C["primary"]}" stroke-width="3.6"/>')
    # 标签一律放在点的「空侧」：低段贴下方，末点收到左侧，避开顶部两条参考线
    labs = [(0.00, 1.000, "+0%", 10, 20, "start"),
            (0.25, 1.013, "+1.3%", 0, 20, "middle"),
            (0.50, 1.079, "+7.9%", -8, -14, "end"),
            (0.75, 1.30, "+30%", 4, -14, "middle"),
            (1.00, 2.03, "+103%", -14, 26, "end")]
    for q, g, txt, dx, dy, anc in labs:
        o.append(f'<circle cx="{px_(q):.0f}" cy="{py_(g):.0f}" r="5.5" fill="{C["primary"]}"/>')
        o.append(note(px_(q) + dx, py_(g) + dy, txt, C["primary"], anchor=anc, size=12.5, bold=True))

    # ④ R3 竖线（画到合格带上沿）+ 顶部胶囊标签
    xr3 = px_(0.5)
    o.append(f'<line x1="{xr3:.0f}" y1="{bx[1]}" x2="{xr3:.0f}" y2="{bx[3]}" '
             f'stroke="{C["alert"]}" stroke-width="3"/>')
    o.append(f'<rect x="{xr3-32:.0f}" y="{bx[1]-28}" width="64" height="22" rx="11" '
             f'fill="#FDF3F2" stroke="{C["alert"]}"/>')
    o.append(note(xr3, bx[1] - 12, "R3 = π/2", C["alert"], anchor="middle", size=12.5, bold=True))

    # ⑤ 两个区的注记：散焦区标在红带内左上，合格带标在右下空白处（曲线在 x>0.5 已穿出带）
    o.append(note(bx[0] + 10, y_d - 10, "散焦区：增宽 > 2×（+100%）", C["alert"],
                  anchor="start", size=12, bold=True))
    # 合格带只有 ~25 px 高：标签压到带内下沿、放在曲线早已离开的右侧空区
    o.append(note(px_(0.86), bx[3] - 7, "合格带 ≤ 10%", C["accent"],
                  anchor="middle", size=11, bold=True))

    # ⑥ 右侧说明卡：判据口径 + 与 R1 / R2 的区别
    o.append(f'<rect x="{card[0]}" y="{card[1]}" width="{card[2]-card[0]}" '
             f'height="{card[3]-card[1]}" rx="8" fill="#F7FAFD" stroke="{C["accent"]}"/>')
    lx, vx = card[0] + 16, card[0] + 96
    rows = [("观测量", "细图 −3 dB 主瓣增宽"),
            ("阈值", "≤ 10%（增宽 ×1.10）"),
            ("R3", "残余双程相位 π/2"),
            ("", "双程路差 λ/4 = 0.801 mm")]
    yy = 88
    for k, v in rows:
        if k:
            o.append(note(lx, yy, k, C["primary"], size=12.5, bold=True))
            o.append(note(vx, yy, v, C["ink"], size=12.5))
        else:
            o.append(note(vx, yy, v, C["muted"], size=11.5))
        yy += 27
    o.append(f'<line x1="{lx}" y1="{yy-10}" x2="{card[2]-16}" y2="{yy-10}" stroke="{C["rule"]}"/>')
    o.append(note(lx, yy + 22, "与 R1 / R2 不同类", C["alert"], size=13, bold=True))
    for k, ln in enumerate(["粗图判据：复相关 corr = 0.5",
                            "照搬到细图档 → 临界 1.91π",
                            "与粗图档重合，无法区分"]):
        o.append(note(lx, yy + 50 + k * 24, ln, C["muted"], size=12))
    return svg(w, h, "细图容差 R3", o)


# ================================================================ 10 · 闭环自对照
def chart_m0(cases):
    """M0 闭环指标（ticket #10 实跑，读 算例索引.csv）；参考像为无误差基线。"""
    w, h = W_MAIN, 442
    ref = {"corr": 1.0, "entropy": 7.273, "pslr": -31.6}
    # 分类名拆两行（上行=分量 / 下行=类型）：53 px 列距下单行放不下「全参数混合」
    names = {"vib_gam005deg_f100": ("γ", "振动"), "mob_gam1deg_f1Hz": ("γ", "机动"),
             "mob_pos05m_f1Hz": ("位置", "机动"), "worst_allmix_f1Hz": ("全参数", "混合")}
    order = ["vib_gam005deg_f100", "mob_gam1deg_f1Hz", "mob_pos05m_f1Hz", "worst_allmix_f1Hz"]
    byid = {c["id"]: c for c in cases}

    def fmt(v, key):
        """值标签收到 3–4 位有效数字：列距 53 px 下不互相压字。"""
        if key == "corr":
            return f"{v:.2g}" if abs(v) < 0.01 else f"{v:.3g}"
        return f"{v:.4g}" if key == "entropy" else f"{v:.3g}"

    o = [defs()]
    # corr 轴下留 -0.12 的空隙：柱子从参考线往下长，值标签要贴在柱尖外侧才不与坐标轴/分类名挤
    panels = [("复相关 corr", "corr", -0.12, 1.10, C["primary"], [0, 0.25, 0.5, 0.75, 1.0], "越低越差"),
              ("图像熵", "entropy", 0, 11.5, C["accent"], [0, 2.5, 5, 7.5, 10], "越高越差"),
              ("PSLR (dB)", "pslr", -34, 3, C["focal"], [-30, -20, -10, 0], "越高越差")]
    for pi, (title, key, lo, hi, col, yt, hint) in enumerate(panels):
        bx0 = 40 + pi * 308
        bx = (bx0, 78, bx0 + 268, 330)
        o.append(note((bx[0] + bx[2]) / 2, 52, title, C["primary"], anchor="middle", size=14, bold=True))
        # 参考值上移到标题行：原来贴在虚线右端会压住柱子（图像熵那格最明显）
        o.append(note(bx[2], 68, f"虚线 = 参考 {ref[key]:g} · {hint}", C["muted"], anchor="end", size=10.5))
        o.append(frame(w, h, bx, (-0.5, 4.5), (lo, hi), "", "", xticks=[], yticks=yt, scale=SC))
        rv = ref[key]
        ry = _sy(rv, (lo, hi), bx)
        o.append(f'<line x1="{bx[0]}" y1="{ry:.0f}" x2="{bx[2]}" y2="{ry:.0f}" stroke="{C["muted"]}" '
                 f'stroke-width="2" stroke-dasharray="7 5"/>')
        for i, cid in enumerate(order):
            c = byid.get(cid)
            if not c:
                continue
            cx = _sx(i, (-0.5, 4.5), bx)
            v = c[key]
            py = _sy(v, (lo, hi), bx)
            y1, y2 = min(py, ry), max(py, ry)
            o.append(f'<rect x="{cx-16:.0f}" y="{y1:.0f}" width="32" height="{max(y2-y1,1.5):.0f}" '
                     f'fill="{col}" fill-opacity="0.55" stroke="{col}"/>')
            # 值标签一律贴在「远离参考线的那一端」外侧：向上长的贴柱顶上方，
            # 向下长的（corr）贴柱尖下方，否则会压到坐标轴或分类名
            o.append(note(cx, py - 10 if py <= ry else py + 17, fmt(v, key),
                          C["ink"], anchor="middle", size=11.5))
            n1, n2 = names[cid]
            o.append(note(cx, 350, n1, C["muted"], anchor="middle", size=11))
            o.append(note(cx, 366, n2, C["muted"], anchor="middle", size=11))
    o.append(note(30, 400, "未补偿时保守包络算例的像被打散，跨航迹波束被姿态误差移出数十个波束宽",
                  C["alert"], size=14, bold=True))
    o.append(note(30, 428, "闭环自对照：注入关闭时逐位复现基线；同一套算例供后续三张验证票共用",
                  C["ink"], size=13))
    return svg(w, h, "M0 闭环自对照", o)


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
    o.append(note(490, 366, "论文题目：机上预求和窗口与位姿误差的联合设计",
                  C["primary"], anchor="middle", size=16, bold=True))
    o.append(note(490, 396, "章节目录与证据清单已锁定；剩余工作均为执行项",
                  C["ink"], anchor="middle", size=13.5))
    return svg(w, h, "结论结构", o)
