#!/usr/bin/env python3
"""show-me 生成器（学术汇报版）：方法篇 —— 理想模型 · 仿真与验证。

与 `show_me_stage_close_deck.py` 同一套版式与槽位机制。两处不同：
  · `<!--IMG:profile-->` 槽把 t34 的剖面对照 **内嵌成 base64**（deck 单文件可拷走）；
  · 红线自检：正文本篇不得出现 R1/R2/R3、「免补偿」、「分辨率更高」—— 与论文闸门同口径。

用法：python tools/show_me_ideal_model_deck.py
产物：output/show-me/方法篇_理想模型.html
"""
import base64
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
from show_me_ideal_model_charts import chart_branch, chart_calibers, chart_window  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[1]
TEMPLATE = pathlib.Path(__file__).resolve().parent / "show_me_ideal_model_deck.template.html"
HTML = SHOW / "方法篇_理想模型.html"

SLOTS = {
    "<!--C:branch-->": chart_branch,
    "<!--C:window-->": chart_window,
    "<!--C:calibers-->": chart_calibers,
}

# 内嵌图（单文件可拷走；源图在 output/t34_point/）
IMG = ROOT / "output" / "t34_point" / "t34_multi_剖面对照.png"

# 与 tools/paper_a_check.py 的 FORBIDDEN 同口径（只取与本篇相关的三条 + 分层口径）
FORBIDDEN = [
    (r"(?<![0-9A-Za-z_])R[123](?![0-9A-Za-z_])", "R1 / R2 / R3 —— 本篇不按这个分层口径讲"),
    ("免补偿", "「免补偿」"),
    ("分辨率更高", "「分辨率更高」"),
    ("算法更优", "「算法更优」"),
    ("运动误差", "「运动误差」（本篇用「位姿误差 / 时变误差」，且不涉及）"),
]


def img_tag(path: pathlib.Path, alt: str) -> str:
    b64 = base64.b64encode(path.read_bytes()).decode("ascii")
    return (f'<img src="data:image/png;base64,{b64}" alt="{alt}" '
            f'role="img" aria-label="{alt}">')


def build_jump(html):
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
        rows.append(f'<button data-go="{num}"><b>{sec}</b>{suffix}　{title}</button>')
    return "\n    ".join(rows)


def main():
    html = TEMPLATE.read_text(encoding="utf-8")

    missing = [k for k in SLOTS if k not in html]
    if missing:
        sys.exit(f"模板缺少图表槽：{missing}")
    for slot, fn in SLOTS.items():
        html = html.replace(slot, fn())
    html = html.replace("<!--IMG:profile-->", img_tag(IMG, "粗图与精图剖面对照"))

    html = html.replace("{{date}}", datetime.date.today().isoformat())
    html = html.replace("{{jumpButtons}}", build_jump(html))

    left = re.findall(r"\{\{[a-zA-Z]+\}\}|<!--C:[a-zA-Z]+-->|<!--IMG:[a-zA-Z]+-->", html)
    if left:
        sys.exit(f"仍有未替换的占位符：{sorted(set(left))}")

    # 红线：只扫可见文本（去掉 <style>/<script>/<svg>），避免把绘图代码里的标签算进来。
    # 同一行带「不写 / 不主张 / 不许」的句子是**引述规则**，豁免 —— 与 paper_a_check 的补记豁免同形。
    text = re.sub(r"<(style|script|svg)\b.*?</\1>", " ", html, flags=re.S)
    text = re.sub(r"<[^>]+>", " ", text)
    EXEMPT = r"不写|不主张|不许|红线|避免|不出现在"
    bad = []
    for ln in text.splitlines():
        if re.search(EXEMPT, ln):
            continue
        for pat, why in FORBIDDEN:
            if re.search(pat, ln):
                bad.append((why, ln.strip()[:60]))
    if bad:
        sys.exit("本篇红线被踩：" + "；".join(f"{w}（{t}）" for w, t in bad))

    n_main = len(re.findall(r'<section class="slide[^"]*" id="slide-\d+" data-kind="main"', html))
    n_ref = len(re.findall(r'id="slide-\d+" data-kind="ref"', html))
    n_supp = len(re.findall(r'id="slide-\d+" data-kind="supplement"', html))
    n_svg = html.count("<svg viewBox") - 1     # 减去模板头部那个箭头 marker
    n_img = html.count("<img src=\"data:image/png")
    HTML.write_text(html, encoding="utf-8")
    print(f"已生成 {HTML}  ({len(html)/1024:.0f} kB)")
    print(f"  正文 {n_main} 页 · 后置 {n_ref} 页 · 附录 {n_supp} 页 · SVG {n_svg} 张 · 内嵌图 {n_img} 张")
    print("  —— ghost deck（只读标题应能读出整个论证）——")
    for m in re.finditer(r'<h1[^>]*>(.*?)</h1>', html, re.S):
        t = re.sub(r'<[^>]+>', '', m.group(1))
        print("   ·", re.sub(r'\s+', ' ', t).strip())


if __name__ == "__main__":
    main()
