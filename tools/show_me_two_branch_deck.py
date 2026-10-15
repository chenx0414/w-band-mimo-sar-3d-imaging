#!/usr/bin/env python3
"""show-me 生成器（翻页汇报版）：两叉架构阶段进展汇报。

版式参考 output/show-me/阶段进展汇报_模板.html：幻灯片 + 目录 + 连续阅读 + 打印主汇报，
每页「kicker 页码/主题 → 科学问题式标题 → lead 一句话结论 → 定义框/图表/卡片 → takeaway」。

图表、数据表与数据装载全部复用 tools/show_me_charts.py，与连续阅读版同源同图。

用法：python tools/show_me_two_branch_deck.py
产物：output/show-me/两叉架构_阶段汇报.html
"""
import datetime
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from show_me_charts import (  # noqa: E402
    SHOW, chart_aperture, chart_chain, chart_cost_pslr, chart_cost_swath, chart_dwell,
    chart_dwell_res, chart_fair, chart_pareto, chart_psf, load, rows_all, rows_fair, rows_psf,
    rows_spec, rows_tradeoff,
)

TEMPLATE = pathlib.Path(__file__).resolve().parent / "show_me_two_branch_deck.template.html"
HTML = SHOW / "两叉架构_阶段汇报.html"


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
        rows.append(f'    <button data-go="{num}">{label}</button>')
    return "\n".join(rows), main_i


def main():
    psf, scan, meta = load()
    n2 = meta["N_illum"] / scan[1][2]

    repl = {
        "{{date}}": datetime.date.today().isoformat(),
        "{{lambda}}": f"{meta['lambda']*1e3:.4f}",
        "{{R0}}": f"{meta['R0']:.3f}",
        "{{Le}}": f"{meta['L_e']:.4f}",
        "{{Lillum}}": f"{meta['L_illum']:.2f}",
        "{{Nillum}}": f"{meta['N_illum']}",
        "{{N_s12}}": f"{meta['N_s12']}",
        "{{L_sar}}": f"{meta['L_sar']:g}",
        "{{rhoBase}}": f"{meta['N_illum']/meta['L_illum']:.0f}",
        "{{w12}}": f"{meta['w_12']:.4f}",
        "<!--C:chain-->": chart_chain(meta),
        "<!--C:psf-->": chart_psf(psf),
        "<!--C:aperture-->": chart_aperture(meta),
        "<!--C:fair-->": chart_fair(scan, meta),
        "<!--C:dwell-->": chart_dwell(scan, meta),
        "<!--C:dwellRes-->": chart_dwell_res(scan, meta),
        "{{isoK}}": f"{sum(r[2]*r[5] for r in scan)/len(scan):.0f}",
        "{{rhoOrd}}": f"{meta['w_12']*meta['N_s12']/meta['N_illum']:.4f}",
        "<!--C:pareto-->": chart_pareto(scan, meta),
        "<!--C:costSwath-->": chart_cost_swath(scan),
        "<!--C:costPslr-->": chart_cost_pslr(scan),
        "{{rows_psf}}": rows_psf(scan, meta),
        "{{rows_fair}}": rows_fair(scan, meta),
        "{{rows_tradeoff}}": rows_tradeoff(scan, meta),
        "{{rows_all}}": rows_all(scan, meta),
        "{{rows_spec}}": rows_spec(meta, scan),
    }

    html = TEMPLATE.read_text(encoding="utf-8")
    for k, v in repl.items():
        html = html.replace(k, v)

    # 目录与页数依赖各页标题，必须最后填充
    jump, n_main = build_jump(html)
    # 模板里 "汇报 9 页" 这句在模板头部，需在替换后再落一次
    html = html.replace("汇报 {{nSlides}} 页", f"汇报 {n_main} 页")
    html = html.replace("{{jumpButtons}}", jump)

    left = [x.split("}}")[0] for x in html.split("{{")[1:] if "}}" in x]
    if left or "<!--C:" in html:
        sys.exit(f"模板仍有未替换的占位符：{sorted(set(left))[:8]}")

    HTML.write_text(html, encoding="utf-8")
    n_svg = html.count("<svg")
    print(f"已生成 {HTML}  ({len(html)/1024:.1f} kB, {n_main} 页主汇报 + 1 页补充, {n_svg} 张图)")
    print(f"关键量：N_illum={meta['N_illum']}  12m 基线={meta['w_12']:.4f} m  "
          f"两叉 W=1 m: {scan[1][5]:.4f} m / 压缩 {n2:.1f}×")


if __name__ == "__main__":
    main()
