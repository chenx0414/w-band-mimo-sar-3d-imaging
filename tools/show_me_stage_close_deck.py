#!/usr/bin/env python3
"""show-me 生成器（学术汇报版）：仿真阶段收口 —— 不补偿可行性闭环。

版式沿用 `show_me_progress_deck.py`（Gabberflast/academic-pptx-skill 的 communication-first）：
  · 每页一个 action title（完整句子写结论）+ 一个 exhibit
  · ghost deck test：只读标题即可读出整个论证
  · figure 左 / 解读右；正文 ≤ 40 词；引用标在页上（.src）
  · 白底 · 单一面 · 三色（深蓝 / 中蓝 / 警示红）

图表全部来自 tools/show_me_stage_close_charts.py。

用法：python tools/show_me_stage_close_deck.py
产物：output/show-me/阶段收口_仿真闭环.html
"""
import datetime
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
try:
    sys.stdout.reconfigure(errors="replace")
except (AttributeError, OSError):
    pass

from show_me_charts import SHOW  # noqa: E402
from show_me_stage_close_charts import (  # noqa: E402
    chart_channels, chart_ladder, chart_loop, chart_wrap,
)

TEMPLATE = pathlib.Path(__file__).resolve().parent / "show_me_stage_close_deck.template.html"
HTML = SHOW / "阶段收口_仿真闭环.html"

SLOTS = {
    "<!--C:loop-->": chart_loop,
    "<!--C:ladder-->": chart_ladder,
    "<!--C:wrap-->": chart_wrap,
    "<!--C:channels-->": chart_channels,
}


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
    html = TEMPLATE.read_text(encoding="utf-8")

    missing = [k for k in SLOTS if k not in html]
    if missing:
        sys.exit(f"模板缺少图表槽：{missing}")
    for slot, fn in SLOTS.items():
        html = html.replace(slot, fn())

    html = html.replace("{{date}}", datetime.date.today().isoformat())
    html = html.replace("{{jumpButtons}}", build_jump(html))

    left = re.findall(r"\{\{[a-zA-Z]+\}\}|<!--C:[a-zA-Z]+-->", html)
    if left:
        sys.exit(f"仍有未替换的占位符：{sorted(set(left))}")

    n_main = len(re.findall(r'<section class="slide[^"]*" id="slide-\d+" data-kind="main"', html))
    n_ref = len(re.findall(r'data-kind="ref"', html))
    n_supp = len(re.findall(r'data-kind="supplement"', html))
    n_svg = html.count("<svg viewBox")
    HTML.write_text(html, encoding="utf-8")
    print(f"已生成 {HTML}  ({len(html)/1024:.1f} kB)")
    print(f"  正文 {n_main} 页 · 后置 {n_ref} 页 · 答疑附录 {n_supp} 页 · SVG 图 {n_svg} 张")
    print("  —— ghost deck（只读标题应能读出整个论证）——")
    for m in re.finditer(r'<h1[^>]*>(.*?)</h1>', html, re.S):
        t = re.sub(r'<[^>]+>', '', m.group(1))
        print("   ·", re.sub(r'\s+', ' ', t).strip())


if __name__ == "__main__":
    main()
