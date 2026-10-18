#!/usr/bin/env python3
"""show-me 生成器（翻页汇报版）：项目进展 —— 决策收敛 + 实跑复核。

每页固定为「kicker 页码/主题 → 科学问题式标题 → .lead 一句话结论 → 图/表 → .takeaway」；
配套目录、连续阅读、打印主汇报、点图放大。图表全部来自 tools/show_me_progress_charts.py。

用法：python tools/show_me_progress_deck.py
产物：output/show-me/项目进展_决策与复核.html
"""
import datetime
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from show_me_charts import SHOW  # noqa: E402
from show_me_progress_charts import (  # noqa: E402
    chart_alloc, chart_chain, chart_coupling, chart_fine, chart_ladder, chart_layers,
    chart_loworder, chart_m0, chart_pitch, chart_plan, chart_threshold, load_case_index,
)

TEMPLATE = pathlib.Path(__file__).resolve().parent / "show_me_progress_deck.template.html"
HTML = SHOW / "项目进展_决策与复核.html"


def build_jump(html):
    """从已替换好的 HTML 中抽出每页标题，生成目录按钮。"""
    secs = re.findall(
        r'<section class="slide" id="slide-(\d+)" data-kind="(\w+)"[^>]*>.*?<h1[^>]*>(.*?)</h1>',
        html, re.S)
    rows, main_i = [], 0
    for num, kind, title in secs:
        title = re.sub(r'\s+', ' ', title).strip()
        if kind == "supplement":
            label = f"补充 · {title}"
        else:
            main_i += 1
            label = f"主汇报 {main_i} · {title}"
        rows.append(f'<button data-go="{num}">{label}</button>')
    return "\n    ".join(rows)


def main():
    cases, _zoh = load_case_index()
    html = TEMPLATE.read_text(encoding="utf-8")

    slots = {
        "<!--C:chain-->": chart_chain(),
        "<!--C:coupling-->": chart_coupling(),
        "<!--C:layers-->": chart_layers(),
        "<!--C:pitch-->": chart_pitch(),
        "<!--C:threshold-->": chart_threshold(),
        "<!--C:alloc-->": chart_alloc(),
        "<!--C:ladder-->": chart_ladder(),
        "<!--C:m0-->": chart_m0(cases),
        "<!--C:loworder-->": chart_loworder(),
        "<!--C:fine-->": chart_fine(),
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

    n_main = html.count('data-kind="main"')
    n_supp = html.count('data-kind="supplement"')
    n_svg = html.count("<svg ")
    HTML.write_text(html, encoding="utf-8")
    print(f"已生成 {HTML}  ({len(html)/1024:.1f} kB, {n_main} 页主汇报 + "
          f"{n_supp} 页补充, {n_svg} 张图)")


if __name__ == "__main__":
    main()
