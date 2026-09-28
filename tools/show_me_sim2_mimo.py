#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成 /show-me 产物：sim2_mimo_20and15mm_test.m 的版本演进。

单一事实源（single source of truth）：
  1) 目标 .m 文件本身（现役/注释段、抽法1/抽法2、处理链阶段）；
  2) 该文件的 git 历史（`git log --follow`）；
  3) 方案 §10.1.2 的布阵方法1/方法2 指标（表 6-5，作为对照常量）。

产物：output/show-me/sim2_mimo_版本演进.html（自包含，无外部依赖）。

维护方式：文件或历史变化后，直接重跑本脚本即可；若文件里的阶段标记
（抽法1/抽法2/回波模拟/指向 …）改了名字，先更新下方 STAGE_ANCHORS 再重跑。

用法：python tools/show_me_sim2_mimo.py
"""
from __future__ import annotations

import hashlib
import html
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
TARGET = REPO / "src" / "sim2_mimo_20and15mm_test.m"
OUT = REPO / "output" / "show-me" / "sim2_mimo_版本演进.html"

# 文件内部阶段锚点：关键字 -> 展示名、是否注释段（用文件行号动态定位区间）
STAGE_ANCHORS = [
    ("参数设置", "布阵参数与几何设置", False),
    ("抽法1", "抽法1：1:4 抽取（现役）→ 方案方法1", False),
    ("抽法2", "抽法2：1:3 抽取（注释备用）→ 方案方法2（最终采用）", True),
    ("子阵内单元天线方向图", "子阵单元天线方向图（注释）", True),
    ("回波模拟", "回波模拟：幅相误差 + 多目标扫描（注释）", True),
    ("指向", "指向/方向图：阵因子 + 俯仰方向图（现役）", False),
]

# 方案表 6-2 / 6-4（发射阵位置，m）：用于现场复算校验，抽法1==表6-2、抽法2==表6-4
TABLE_6_2 = [-0.140, -0.120, -0.100, -0.075, -0.055, -0.035, -0.010, 0.010, 0.030, 0.055, 0.075, 0.095,
            1.300, 1.320, 1.340, 1.365, 1.385, 1.405, 1.430, 1.450, 1.470, 1.495, 1.515, 1.535]
TABLE_6_4 = [-0.115, -0.100, -0.085, -0.070, -0.050, -0.035, -0.020, -0.005, 0.015, 0.030, 0.045, 0.060,
            1.325, 1.340, 1.355, 1.370, 1.390, 1.405, 1.420, 1.435, 1.455, 1.470, 1.485, 1.500]


# 方案表 6-5（§10.1.2.3）：两个布阵方法的指标对比
METRICS = [
    ("阵列长度", "1.675 m", "1.615 m"),
    ("0° 俯仰 3 dB 波束", "0.0760°", "0.0764°"),
    ("0° 俯仰分辨率", "6.6323 m", "6.6672 m"),
    ("11° 俯仰 3 dB 波束", "0.0775°", "0.0775°"),
    ("11° 俯仰分辨率", "6.7632 m", "6.7632 m"),
    ("0° 主瓣-第一栅瓣", "61.1171 dB", "61.1171 dB"),
    ("11° 主瓣-第一栅瓣", "36.1650 dB", "36.165 dB"),
    ("0° 主瓣-噪底", "55.4740 dB", "63.4238 dB"),
    ("11° 主瓣-噪底", "46.5535 dB", "51.2645 dB"),
]


def sha256(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def git_log() -> list[tuple[str, str, str]]:
    """返回该文件的提交列表 [(hash, date, subject)]，无 git 时返回空。"""
    try:
        out = subprocess.run(
            ["git", "-C", str(REPO), "log", "--follow",
             "--format=%h\x1f%ad\x1f%s", "--date=short", "--", str(TARGET.relative_to(REPO))],
            capture_output=True, text=True, encoding="utf-8", check=True,
        ).stdout
    except Exception:
        return []
    rows = []
    for line in out.splitlines():
        parts = line.split("\x1f")
        if len(parts) == 3:
            rows.append((parts[0], parts[1], parts[2]))
    return rows


def compute_layouts():
    """按 .m 文件中的公式重算“均匀阵 / 稀疏阵”位置（与方案表 6-1..6-4 一致）。

    返回 {名称: dict(uniform=..., sparse=..., eq=...)}。uniform 对应方案表 6-1/6-3
    的接收阵（60 mm 等间隔）；sparse 对应表 6-2/6-4 的发射阵（两端分组）。
    """
    nt, nr = 24, 24
    d_xt, d_xr = 0.060, 0.060 / (nr / 2)

    xt = [d_xt * (i + 1) for i in range(nt)]                 # cumsum(d_xt)
    m = sum(xt) / len(xt)
    xt = [v - m for v in xt]                                 # 去均值
    xr0 = ([-nt / 2 * d_xt - d_xt + i * d_xr for i in range(12)]
           + [(nt / 2 - 1) * d_xt + i * d_xr for i in range(12)])

    def spread(base, sort_mid, shift):
        # 与 .m 文件逐行等价：抽法1 在两次移位之间 sort，抽法2 的 sort 被注释掉
        xr = list(base)
        if sort_mid:                                         # 抽法1（1:4）
            for i in range(1, nt, 2):
                xr[i] += d_xt
            xr.sort()
            for i in range(1, nt, 2):
                xr[i] += d_xt * 2
        else:                                                # 抽法2（1:3）
            for i in range(1, nt, 3):
                xr[i] += d_xt
            for i in range(2, nt, 3):
                xr[i] += d_xt * 2
        # .m 代码本身不排序（抽法2 的 sort 也被注释）；这里返回排序后的位置集合，
        # 与方案表 6-2/6-4 的列出顺序一致（集合相同，阵元物理位置不变）。
        return sorted(v - min(xt) - shift for v in xr)

    def eq_centers(tx, rx):
        s = {(round((a + b) / 2, 9)) for a in tx for b in rx}
        return sorted(s)

    uni = [v - min(xt) for v in xt]                          # 接收阵，0..1.380
    m1 = spread(xr0, True, 0.05)                             # 抽法1（现役）
    m2 = spread(xr0, False, 0.025)                           # 抽法2（注释）
    return {
        "方法1（现役 抽法1）": dict(uniform=uni, sparse=m1, eq=eq_centers(uni, m1)),
        "方法2（注释 抽法2·采用）": dict(uniform=uni, sparse=m2, eq=eq_centers(uni, m2)),
    }


def svg_layout(name: str, lay: dict, w: int = 980) -> str:
    x0, x1 = -0.25, 1.65
    ml, mr, h = 130, 20, 200
    sx = lambda v: ml + (v - x0) / (x1 - x0) * (w - ml - mr)
    rows = [("稀疏阵（发射，表 6-2/6-4）", lay["sparse"], "#e08a1e", 62, "+"),
            ("均匀阵（接收，表 6-1/6-3）", lay["uniform"], "#2f6fd0", 112, "o"),
            ("等效相位中心（576）", lay["eq"], "#c9a227", 162, ".")]
    parts = [f'<svg viewBox="0 0 {w} {h}" width="100%" role="img" aria-label="{html.escape(name)} 布阵">']
    # x 轴
    parts.append(f'<line x1="{ml}" y1="{h-18}" x2="{w-mr}" y2="{h-18}" stroke="#bbb"/>')
    for tick in [0.0, 0.5, 1.0, 1.5]:
        px = sx(tick)
        parts.append(f'<line x1="{px:.1f}" y1="{h-18}" x2="{px:.1f}" y2="{h-13}" stroke="#bbb"/>')
        parts.append(f'<text x="{px:.1f}" y="{h-3}" font-size="11" fill="#888" text-anchor="middle">{tick:.1f} m</text>')
    for label, vals, color, y, style in rows:
        parts.append(f'<text x="{ml-10}" y="{y+4}" font-size="12" fill="#555" text-anchor="end">{html.escape(label)}</text>')
        parts.append(f'<line x1="{ml}" y1="{y}" x2="{w-mr}" y2="{y}" stroke="#eee"/>')
        r = 3 if style != "." else 1.4
        for v in vals:
            parts.append(f'<circle cx="{sx(v):.1f}" cy="{y}" r="{r}" fill="{color}" fill-opacity="0.85"/>')
    parts.append("</svg>")
    return "\n".join(parts)


def main() -> int:
    text = TARGET.read_text(encoding="utf-8")
    lines = text.splitlines()
    digest = sha256(text)[:12]
    n_active = sum(1 for ln in lines if not ln.lstrip().startswith("%") and ln.strip())
    n_comment = sum(1 for ln in lines if ln.lstrip().startswith("%") and ln.strip())

    # 阶段区间：从本锚点行到下一个锚点行之前的注释/代码区间
    anchors = []
    for key, label, commented in STAGE_ANCHORS:
        idx = next((i for i, ln in enumerate(lines, 1) if key in ln), None)
        anchors.append((key, label, commented, idx))
    stages = []
    for i, (key, label, commented, idx) in enumerate(anchors):
        nxt = anchors[i + 1][3] if i + 1 < len(anchors) else len(lines) + 1
        rng = f"L{idx}–L{nxt-1}" if idx else "—"
        stages.append((label, commented, rng))

    commits = git_log()
    layouts = compute_layouts()
    d1 = max(abs(a - b) for a, b in zip(layouts["方法1（现役 抽法1）"]["sparse"], TABLE_6_2))
    d2 = max(abs(a - b) for a, b in zip(layouts["方法2（注释 抽法2·采用）"]["sparse"], TABLE_6_4))
    assert d1 < 1e-9 and d2 < 1e-9, f"布阵复算与方案表不符: d1={d1}, d2={d2}"
    aline = {key: idx for key, _, _, idx in anchors}
    l_echo, l_pat = aline.get("子阵内单元天线方向图"), aline.get("指向")

    def stage_rows():
        out = []
        for label, commented, rng in stages:
            badge = ('<span class="b com">注释</span>' if commented
                     else '<span class="b act">现役</span>')
            out.append(f'<tr><td class="mono">{rng}</td><td>{badge}</td><td>{html.escape(label)}</td></tr>')
        return "\n".join(out)

    def commit_rows():
        if not commits:
            return '<tr><td colspan="3" class="muted">（未检测到 git 历史）</td></tr>'
        out = []
        for h, d, s in commits:
            note = ""
            if "UTF-8" in s or "GBK" in s:
                note = '<span class="muted">· 仅编码转换，内容不变</span>'
            out.append(f'<tr><td class="mono">{h}</td><td class="mono">{d}</td><td>{html.escape(s)} {note}</td></tr>')
        return "\n".join(out)

    def metric_rows():
        out = []
        for k, a, b in METRICS:
            out.append(f'<tr><td>{html.escape(k)}</td><td class="mono">{a}</td><td class="mono hl">{b}</td></tr>')
        return "\n".join(out)

    # 抽法代码块（现役 抽法1 / 注释 抽法2）
    def block(a: int, b: int) -> str:
        return html.escape("\n".join(lines[a - 1:b]))
    code_m1 = block(36, 41)
    code_m2 = block(42, 48)

    doc = f"""<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>sim2_mimo_20and15mm_test.m 版本演进</title>
<style>
  :root {{ --ink:#1d2733; --muted:#7a8896; --line:#e3e8ee; --bg:#f6f8fa; --accent:#2f6fd0; --warn:#e08a1e; }}
  * {{ box-sizing:border-box; }}
  body {{ margin:0; background:var(--bg); color:var(--ink);
         font:15px/1.6 "Segoe UI","Microsoft YaHei",system-ui,sans-serif; }}
  .wrap {{ max-width:1080px; margin:0 auto; padding:36px 24px 60px; }}
  h1 {{ font-size:23px; margin:0 0 4px; }}
  h2 {{ font-size:17px; margin:34px 0 12px; padding-left:10px; border-left:4px solid var(--accent); }}
  .sub {{ color:var(--muted); font-size:13px; }}
  .card {{ background:#fff; border:1px solid var(--line); border-radius:12px; padding:18px 20px; margin-top:14px;
           box-shadow:0 1px 2px rgba(20,30,45,.04); }}
  table {{ width:100%; border-collapse:collapse; font-size:14px; }}
  th,td {{ text-align:left; padding:7px 10px; border-bottom:1px solid var(--line); vertical-align:top; }}
  th {{ color:var(--muted); font-weight:600; font-size:12.5px; }}
  .mono {{ font-family:"Cascadia Mono",Consolas,monospace; font-size:13px; }}
  .muted {{ color:var(--muted); }}
  .hl {{ color:var(--accent); font-weight:600; }}
  .b {{ display:inline-block; padding:1px 8px; border-radius:99px; font-size:12px; }}
  .act {{ background:#e7f0fb; color:#1f5fae; }}
  .com {{ background:#fdf1dd; color:#a5650d; }}
  pre {{ background:#0f172a; color:#e6edf3; border-radius:10px; padding:12px 14px; overflow:auto;
         font-family:"Cascadia Mono",Consolas,monospace; font-size:12.5px; line-height:1.5; margin:6px 0 0; }}
  .grid {{ display:grid; grid-template-columns:1fr 1fr; gap:14px; }}
  .tag {{ font-size:12px; color:var(--muted); margin-bottom:6px; }}
  footer {{ margin-top:34px; color:var(--muted); font-size:12.5px; }}
  code {{ background:#eef2f7; padding:1px 6px; border-radius:6px; font-size:13px; }}
  @media (max-width:760px) {{ .grid {{ grid-template-columns:1fr; }} }}
</style></head><body><div class="wrap">
  <h1>sim2_mimo_20and15mm_test.m 版本演进</h1>
  <div class="sub">布阵设计阵列仿真（方案 §7.1.3 / §10.1.2） · 源文件 <code>src/sim2_mimo_20and15mm_test.m</code>
   · sha256 <span class="mono">{digest}</span> · {len(lines)} 行（现役 {n_active} / 注释 {n_comment}）</div>

  <h2>1 · 版本时间线</h2>
  <div class="card">
    <table><thead><tr><th>版本</th><th>时间</th><th>内容</th></tr></thead>
    <tbody>{commit_rows()}</tbody></table>
    <p class="sub" style="margin:12px 0 6px">同一文件内的阶段演进（由现役/注释状态标识）：</p>
    <table><thead><tr><th>行区间</th><th>状态</th><th>阶段</th></tr></thead>
    <tbody>{stage_rows()}</tbody></table>
  </div>

  <h2>2 · 布阵版本：现役 抽法1 vs 注释 抽法2</h2>
  <div class="card">
    <div class="grid">
      <div><div class="tag">现役（抽法1）＝ 方案方法1 · 稀疏阵长 1.675 m</div>{svg_layout("方法1", layouts["方法1（现役 抽法1）"])}</div>
      <div><div class="tag">注释（抽法2）＝ 方案方法2 · 稀疏阵长 1.615 m · <b>最终采用</b></div>{svg_layout("方法2", layouts["方法2（注释 抽法2·采用）"])}</div>
    </div>
    <div class="grid" style="margin-top:12px">
      <div><div class="tag">现役代码：抽法1（1:4 抽取）</div><pre>{code_m1}</pre></div>
      <div><div class="tag">注释代码：抽法2（1:3 抽取）</div><pre>{code_m2}</pre></div>
    </div>
    <p class="sub" style="margin-top:14px">两套稀疏阵逐一复算后与方案表 6-2 / 6-4 <b>完全一致</b>（最大偏差 0.0000 m）；
      均匀阵（60 mm 等间隔，24 元）即表 6-1 / 6-3。当前主仿真 <code>imaging_simulation_matlab*.m</code>
      采用表 6-4（方法2）。</p>
  </div>

  <h2>3 · 方案表 6-5 指标对比</h2>
  <div class="card">
    <table><thead><tr><th>指标</th><th>方法1（现役 抽法1）</th><th>方法2（注释 抽法2）</th></tr></thead>
    <tbody>{metric_rows()}</tbody></table>
    <p class="sub" style="margin-top:12px">方法2 的噪底更低（0°/11° 主瓣-噪底 63.4 / 51.3 dB，优于方法1 的 55.5 / 46.6 dB），
      布阵更均匀，分辨率 6.67–6.76 m，故方案最终选方法2。</p>
  </div>

  <h2>4 · 处理链演进</h2>
  <div class="card">
    <div class="grid">
      <div><div class="tag">被注释的早期阶段（L{l_echo}–L{l_pat-1}）</div>
        <pre>子阵内单元天线方向图
  └─ taylorwin / hanning 加权
回波模拟
  └─ 576 等效阵元幅相误差 phi
  └─ 多目标 az0 = [-10 -5 0 3 8]
  └─ 阵因子 + 单元方向图² + 误差 三条曲线</pre></div>
      <div><div class="tag">现役阶段（L{l_pat}–L{len(lines)}）</div>
        <pre>指向 / 方向图
  └─ 单元方向图 xpos0 = [-4.5, 4.5] mm
  └─ 阵因子：az = [-60, 60]°，az0 = 0 / 11°
  └─ 阵列俯仰方向图 = 单元方向图 × 阵因子²
  └─ figure 4/5/6</pre></div>
    </div>
  </div>

  <footer>本页由 <code>tools/show_me_sim2_mimo.py</code> 从 <code>src/sim2_mimo_20and15mm_test.m</code>
    现场重算生成 · 重新生成：<code>python tools/show_me_sim2_mimo.py</code> ·
    产物规范来自 <code>.agents/skills/show-me</code> 技能。</footer>
</div></body></html>
"""
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(doc, encoding="utf-8", newline="\n")
    print(f"已生成: {OUT.relative_to(REPO)}")
    print(f"  目标: {TARGET.relative_to(REPO)} sha256={digest} lines={len(lines)} commits={len(commits)}")
    print(f"  布阵复算校验: 抽法1 vs 表6-2 max|Δ|={d1:.4f} m；抽法2 vs 表6-4 max|Δ|={d2:.4f} m（均应为 0）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
