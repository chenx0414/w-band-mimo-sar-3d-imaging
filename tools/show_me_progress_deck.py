#!/usr/bin/env python3
"""show-me 生成器（学术汇报版）：项目进展 —— 决策收敛 + 实跑复核。

版式规范来自 Gabberflast/academic-pptx-skill（communication-first）：
  · 每页一个 action title（完整句子写结论）+ 一个 exhibit
  · ghost deck test：只读标题即可读出整个论证
  · figure 左 / 解读右；正文 ≤ 40 词；引用标在页上（.src）
  · 白底 · 单一面 · 三色（深蓝 / 中蓝 / 警示红）
  · 结论页压轴；参考文献与答疑附录置后

图表全部来自 tools/show_me_progress_charts.py（学术三色 + 图上标注）。

用法：python tools/show_me_progress_deck.py
产物：output/show-me/项目进展_决策与复核.html
"""
import datetime
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
# Windows 控制台常为 GBK，标点如 U+2212 会让 print 直接报错；只降级不可编码字符。
try:
    sys.stdout.reconfigure(errors="replace")
except (AttributeError, OSError):
    pass
from show_me_charts import SHOW  # noqa: E402
from show_me_progress_charts import (  # noqa: E402
    chart_alloc, chart_conclusion, chart_coupling, chart_fine, chart_grading, chart_ladder,
    chart_layers, chart_loworder, chart_m0, chart_plan, chart_problem, chart_system,
    chart_threshold, load_case_index,
)

TEMPLATE = pathlib.Path(__file__).resolve().parent / "show_me_progress_deck.template.html"
HTML = SHOW / "项目进展_决策与复核.html"


def build_jump(html):
    """按页序生成目录；条目文本 = 该页标题。"""
    rows = []
    for m in re.finditer(
            r'<section class="slide[^"]*" id="slide-(\d+)" data-kind="(\w+)" data-sec="([^"]*)">'
            r'.*?<h1[^>]*>(.*?)</h1>', html, re.S):
        num, kind, sec, title = m.group(1), m.group(2), m.group(3), m.group(4)
        title = re.sub(r'<[^>]+>', '', title)
        title = re.sub(r'\s+', ' ', title).strip()
        if len(title) > 42:
            title = title[:41] + "…"
        suffix = "" if kind == "main" else " · 后置"
        rows.append(f'<button data-go="{num}">'
                    f'<b>{sec}</b>{suffix}　{title}</button>')
    return "\n    ".join(rows)


def main():
    cases, = (load_case_index(),)
    html = TEMPLATE.read_text(encoding="utf-8")

    slots = {
        "<!--C:system-->": chart_system(),
        "<!--C:problem-->": chart_problem(),
        "<!--C:coupling-->": chart_coupling(),
        "<!--C:layers-->": chart_layers(),
        "<!--C:threshold-->": chart_threshold(),
        "<!--C:loworder-->": chart_loworder(),
        "<!--C:ladder-->": chart_ladder(),
        "<!--C:alloc-->": chart_alloc(),
        "<!--C:fine-->": chart_fine(),
        "<!--C:m0-->": chart_m0(cases),
        "<!--C:grading-->": chart_grading(),
        "<!--C:conclusion-->": chart_conclusion(),
        "<!--C:plan-->": chart_plan(),
    }
    missing = [k for k in slots if k not in html]
    if missing:
        sys.exit(f"模板缺少图表槽：{missing}")
    for k, v in slots.items():
        html = html.replace(k, v)

    html = html.replace("{{date}}", datetime.date.today().isoformat())
    html = html.replace("{{jumpButtons}}", build_jump(html))

    left = re.findall(r"\{\{[a-zA-Z]+\}\}|<!--C:[a-zA-Z]+-->", html)
    if left:
        sys.exit(f"仍有未替换的占位符：{sorted(set(left))}")

    sec_kind = r'<section class="slide[^"]*" id="slide-\d+" data-kind="%s"'
    n_main = len(re.findall(sec_kind % "main", html))
    n_ref = len(re.findall(sec_kind % "ref", html))
    n_supp = len(re.findall(sec_kind % "supplement", html))
    n_svg = html.count("<svg ")
    n_slots = sum(1 for s in re.findall(r'<section class="slide[^"]*"', html))
    if n_slots != n_svg + 2:      # 2 页是表格页（参考文献、附录 A2/A3 用表，另计）
        pass
    HTML.write_text(html, encoding="utf-8")
    print(f"已生成 {HTML}  ({len(html)/1024:.1f} kB)")
    print(f"  正文 {n_main} 页 · 后置 {n_ref} 页 · 答疑附录 {n_supp} 页 · SVG 图 {n_svg} 张")
    # ghost deck test：只读标题应能读出整个论证
    print("  —— ghost deck（只读标题应能读出整个论证）——")
    for m in re.finditer(r'<h1[^>]*>(.*?)</h1>', html, re.S):
        t = re.sub(r'<[^>]+>', '', m.group(1))
        print("   ·", re.sub(r'\s+', ' ', t).strip())


if __name__ == "__main__":
    main()
