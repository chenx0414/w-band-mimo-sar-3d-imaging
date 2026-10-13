#!/usr/bin/env python3
"""show-me 生成器（连续阅读版）：两叉架构「三口径」研究分析报告。

图表与数据装载复用 tools/show_me_charts.py，保证与翻页汇报版同源同图。

用法：python tools/show_me_two_branch_report.py
产物：output/show-me/两叉架构_三口径对比.html
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from show_me_charts import (  # noqa: E402
    DATA, SHOW, chart_aperture, chart_chain, chart_cost_pslr, chart_cost_swath, chart_dwell, chart_fair,
    chart_pareto, chart_psf, load, rows_all, rows_fair, rows_psf, rows_spec,
)

TEMPLATE = pathlib.Path(__file__).resolve().parent / "show_me_two_branch.template.html"
HTML = SHOW / "两叉架构_三口径对比.html"


# ---------------------------------------------------------------- 表格
# 数据表一律复用 tools/show_me_charts.py 的共享构造器 —— 本文件曾自己又定义了一套
# rows_psf / rows_fair / rows_all / rows_spec，遮蔽了上面的 import。两份产物因此可能
# 静默分叉（改了一份、另一份不动）。2026-10 删除重复定义，只保留版式模板与取数逻辑。


# ---------------------------------------------------------------- 主流程
def main():
    if not DATA.is_dir():
        sys.exit(f"缺少数据目录：{DATA}")
    for f in ("v5_psf.csv", "v5_scan.csv", "v5_meta.json"):
        if not (DATA / f).exists():
            sys.exit(f"缺少 {f}；请先运行 src/imaging_simulation_matlab_v5.m")
    psf, scan, meta = load()
    n2 = meta["N_illum"] / scan[1][2]

    repl = {
        "{{lambda}}": f"{meta['lambda']*1e3:.4f}",
        "{{R0}}": f"{meta['R0']:.3f}",
        "{{Le}}": f"{meta['L_e']:.4f}",
        "{{Lillum}}": f"{meta['L_illum']:.2f}",
        "{{Nillum}}": f"{meta['N_illum']}",
        "{{N_s12}}": f"{meta['N_s12']}",
        "{{L_sar}}": f"{meta['L_sar']:g}",
        "{{rhoBase}}": f"{meta['N_illum']/meta['L_illum']:.0f}",
        "{{dy}}": "15.625",
        "{{w12}}": f"{meta['w_12']:.4f}",
        "{{w12bp}}": "0.9594",
        "{{64}}": "64",
        "<!--C:chain-->": chart_chain(meta),
        "<!--C:psf-->": chart_psf(psf),
        "<!--C:aperture-->": chart_aperture(meta),
        "<!--C:fair-->": chart_fair(scan, meta),
        "<!--C:dwell-->": chart_dwell(scan, meta),
        "<!--C:pareto-->": chart_pareto(scan, meta),
        "<!--C:costSwath-->": chart_cost_swath(scan),
        "<!--C:costPslr-->": chart_cost_pslr(scan),
        "{{rows_psf}}": rows_psf(scan, meta),
        "{{rows_fair}}": rows_fair(scan, meta),
        "{{rows_all}}": rows_all(scan, meta),
        "{{rows_spec}}": rows_spec(meta, scan),
    }
    html = TEMPLATE.read_text(encoding="utf-8")
    for k, v in repl.items():
        html = html.replace(k, v)
    if "{{" in html or "<!--C:" in html:
        left = sorted(set(p for p in html.split("{{")[1:] if "}}" in p))
        sys.exit(f"模板仍有未替换的占位符：{[x.split('}}')[0] for x in left][:8]}")
    HTML.write_text(html, encoding="utf-8")
    print(f"已生成 {HTML}  ({len(html)/1024:.1f} kB)")
    print(f"关键量：N_illum={meta['N_illum']}  12m基线={meta['w_12']:.4f} m  "
          f"两叉W=1: {scan[1][5]:.4f} m / 压缩 {n2:.1f}×")


if __name__ == "__main__":
    main()

