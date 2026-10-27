#!/usr/bin/env python3
"""show-me 生成器：阅读地图（产物索引）。

把 output/show-me/、docs/teach/、output/仿真报告/、tools/ 下的 HTML 产物
列成一张可点击的有序地图：三条路径 + 千万别打开 + 按目的速查 + 勘误。

文件大小与时间戳为**生成时实测**（不手写），课程时长从各课的 lesson-meta 里抓取，
链接由 os.path.relpath 现算，因此移动产物后重跑即可自愈。

用法：python tools/show_me_reading_map.py
产物：output/show-me/阅读地图.html
"""
import datetime
import os
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEMPLATE = pathlib.Path(__file__).resolve().parent / "show_me_reading_map.template.html"
HTML = ROOT / "output" / "show-me" / "阅读地图.html"

# ---------------------------------------------------------------- 数据
# status: now=现行 / hist=历史 / ref=参考样本 / tpl=生成器模板
# mins:   None 表示从课程页的 lesson-meta 里抓取
L = "docs/teach/lessons/"
R = "docs/teach/reference/"
# 勘误表里的链接是直接写进 HTML 的，需现算相对 output/show-me/ 的前缀
LR = os.path.relpath(ROOT / "docs/teach/lessons", HTML.parent).replace("\\", "/") + "/"

PATH1 = dict(id="path1", status="now", title="路径一 · 结论线",
             sub="先建立全貌，再看正式版", tint="", items=[
    dict(no="1", path="output/show-me/阶段收口_仿真闭环.html", mins=25,
         title="阶段收口 · 仿真闭环",
         why="翻页版，7 页主汇报。把「不补偿能不能出粗图」这个问题收成一条闭环："
             "惯导精度 → 系数 → 残余 → 散焦，四段都有实跑读数；末两页是待主任定的三件事"
             "与没做的五项。只读标题即可读出结论（不补偿出不了，补到 4–5 块能出，瓶颈不是上送率）。"),
    dict(no="2", path="output/show-me/方法篇_理想模型.html", mins=20,
         title="方法篇 · 理想模型（仿真与验证）",
         why="翻页版，7 页。方法本身不含位姿误差：一个窗长同时定压缩量与相干长度；"
             "为什么不取更严的 W_max；三段验证（成对出图的粗/精图、两种公平对照的三口径、"
             "每个数都能重跑且改错就红）。论文那份的图文版。"),
    dict(no="3", path="output/show-me/项目进展_决策与复核.html", mins=20,
         title="项目进展 · 决策与复核",
         why="翻页版，{deck_pages_progress}，每页一个图表、标题写结论、出处标在页脚："
             "从机上压缩与成像质量的关系讲到论文题目与主张"
             "—— 三档容差口径 R1/R2/R3 与三条写作硬约束。只读标题即可读出完整论证。"),
    dict(no="4", path="output/show-me/两叉架构_阶段汇报.html", mins=15,
         title="两叉架构 · 阶段汇报",
         why="翻页版，{deck_pages} 页主汇报 + 1 页补充。结论最前置，带 ← → 翻页 / 目录 / "
             "连续阅读 / 点图放大。十五分钟拿到全部结论。"),
    dict(no="5", path="output/show-me/两叉架构_三口径对比.html", mins=40,
         title="两叉架构 · 三口径对比（长文）",
         why="同一份实跑的连续长文，按科研叙事走：问题 → 机理 → 首次测量 → 反直觉诊断 → "
             "三口径 → 代价核算 → 综合 → 自检 → 未解决 → 下一步。交给主任的正式版。"),
    dict(no="6", path=R + "metrics-cheatsheet.html", mins=5,
         title="指标口径速查",
         why="全部指标的口径表 + 三条更正记录。以后查任何数字都回这里，"
             "不必回翻长文。"),
])

PATH2 = dict(id="path2", status="now", title="路径二 · 教学线",
             sub="按编号读，顺序不能跳", tint="p2", items=[
    dict(no="5", path=L + "0001-two-phase-residuals.html", mins=None,
         title="判据 π/2 从哪来",
         why="平面波近似的两个相位残差；为什么 L<sub>e</sub> = √(Rλ) = 4.0006 m。"),
    dict(no="6", path=L + "0002-window-vs-step.html", mins=None,
         title="两根独立的旋钮 W 和 Δ",
         why="求和窗 W 与抽取步长 Δ 各管什么。这是本项目最容易混的一步。"),
    dict(no="7", path=L + "0003-parameter-chain.html", mins=None,
         title="参数链：那些数字从哪来",
         why="六个输入推出八个量。§3 是 d<sub>y</sub> = 15.625 mm 的完整考古（为什么差 3.125%）。"),
    dict(no="8", path=L + "0004-window-width-03635.html", mins=None,
         title="ρ<sub>细</sub> = 0.3635 W",
         why="细图分辨率只看窗宽。含三种「宽度」口径的区分，以及更正：矩形窗是 1.00W 不是 0.89W。"),
    dict(no="9", path=L + "0005-effective-aperture.html", mins=None,
         title="等效孔径 2λR/W",
         why="W 与等效孔径是反比 —— 这一条解释了全部「反直觉」。"
             "从多普勒滤波器组出发的完整推导。"),
    dict(no="10", path=L + "0006-aliasing-swath.html", mins=None,
         title="幅宽硬边界 ±λR/(4Δ)",
         why="推导 λR/(4Δ) 的来源，并分清两种混叠：镜折叠与高频折返。"),
    dict(no="11", path=L + "0007-sidelobe-pslr.html", mins=None,
         title="旁瓣 PSLR",
         why="PSLR/ISLR 的定义与三种主瓣边界口径；更正「两套实现差 25 dB」"
             "→ 同 Δ 下最大 9.3 dB。"),
    dict(no="12", path=L + "0008-three-baselines.html", mins=None,
         title="三口径：为什么「两叉赢基线」是错觉",
         why="全案的落点。两叉是下传压缩器，不是成像算法。"),
    dict(no="13", path=R + "two-branch-cheatsheet.html", mins=8,
         title="两叉架构速查（v3）",
         why="一页看完设计律与两根旋钮，含 d<sub>y</sub> 来历脚注。"),
    dict(no="14", path=R + "residuals-cheatsheet.html", mins=6,
         title="两个相位残差速查",
         why="λ/8 单程 ↔ π/2 双程的换算表，判据门限一页。"),
])

PATH3 = dict(id="path3", status="hist", title="路径三 · 背景线",
             sub="按时间，理解怎么走到今天", tint="p3", items=[
    dict(no="15", path="output/show-me/sim2_mimo_版本演进.html", mins=10,
         title="sim2_mimo 布阵版本演进",
         why="跨航迹向（x）布阵的版本时间线；方案表 6-5 指标对比。"
             "注意它的「20/15 mm」是**跨航迹**间距，与方位向的 15.625 mm 无关。"),
    dict(no="16", path="output/show-me/角度域支路_图解.html", mins=15,
         title="方位角度域支路 vs BP · 图解",
         why="v3 引入的角度域支路（斜视角 RCMC + FFT 匹配滤波）图解；"
             "全长 5.5% 的差值从哪来。"),
    dict(no="17", path="output/show-me/项目现状与后续路线.html", mins=10,
         title="项目现状与后续路线（历史）",
         why="2026-10-09 的战略视图，**已被 2026-10-20 组会后的执行线取代**："
             "当前路线见 GitHub #29 + ADR-0008 / 0009。留作历史对照，不要按它排期。"),
    dict(no="18", path="output/show-me/沿航迹两步_可行性与机理.html", mins=20,
         title="沿航迹两步：可行性与机理",
         why="上一轮的 show-me。L<sub>e</sub> 的实测定界、4 m 是数学最优点、"
             "以及主任「分叉」方案的第一次实测。**本轮两叉的前身。**"),
    dict(no="19", path="output/仿真报告/simulation_report/公式逐行详解.html", mins=60,
         title="分维处理版仿真 · 公式逐行详解（ELI5）",
         why="公式讲解最系统的一份：10 条 MATLAB 先修、576 个等效相位中心怎么来、"
             "回波模型的完整推导、PSF 怎么量。**想把建模彻底搞懂就看这个。**"
             "（对应 v1 的 769 快照口径）"),
    dict(no="20", path="output/仿真报告/simulation_report/仿真报告.html", mins=90,
         title="W 波段三维成像仿真报告（旧版完整报告）",
         why="10 节 1.2 MB。**d<sub>y</sub> = 15.625 mm 的唯一书面出处在 §3.1**；"
             "还有 §6 验证断言、§7 保真度评估。口径已过时（800/160 MHz），"
             "但参数出处与变更记录仍然有效。"),
])

AVOID = dict(id="avoid", status="avoid", title="别直接打开",
             sub="两类文件，打开前先知道它是什么", tint="avoid", items=[
    dict(no="A1", path="output/show-me/阶段进展汇报_模板.html", mins=None, status="ref",
         title="阶段进展汇报_模板.html",
         why="**不是本项目的。**标题是「儿童、青年与老年小脑功能连接组织的阶段性探索」，"
             "8 页，884 kB。它是当初选定的**翻页形态参考样本**（别人的组会汇报），"
             "用来定「一页一结论 + 翻页」的样子。"),
    dict(no="A2", path="tools/show_me_two_branch.template.html", mins=None, status="tpl",
         title="show_me_two_branch.template.html",
         why="长文版的**生成器模板**，内含 <code>&#123;&#123;lambda&#125;&#125;</code> 之类占位符，直接打开是未填充状态。"
             "要看内容请打开它的产物（第 2 项）。"),
    dict(no="A5", path="tools/show_me_progress_deck.template.html", mins=None, status="tpl",
         title="show_me_progress_deck.template.html",
         why="项目进展翻页版的**生成器模板**，含 `&#123;&#123;jumpButtons&#125;&#125;` 之类占位符，直接打开是未填充状态。"
             "要看内容请打开它的产物（第 1 项）。"),
    dict(no="A3", path="tools/show_me_two_branch_deck.template.html", mins=None, status="tpl",
         title="show_me_two_branch_deck.template.html",
         why="翻页汇报版的生成器模板，同上。产物是第 1 项。"),
    dict(no="A4", path="tools/show_me_azimuth_two_step.template.html", mins=None, status="tpl",
         title="show_me_azimuth_two_step.template.html",
         why="沿航迹两步 show-me 的生成器模板，同上。产物是第 17 项。"),
])

SECTIONS = [PATH1, PATH2, PATH3]

GOALS = [
    ("只有 15 分钟", "1", "15 min"),
    ("要交给主任", "1 → 2", "55 min"),
    ("要能自己讲清每一个数", "2 → 4…11 → 3", "2.5 h"),
    ("要查某个数或公式", "3（+ 第 2 项的附录）", "5 min"),
    ("要搞懂回波建模与 576 / 769", "18", "1 h"),
    ("要回答「d<sub>y</sub> 为什么是 15.625 mm」", "6 的 §3 + 19 的 §3.1", "10 min"),
    ("要写论文的文献对照", "第 2 项的 §8 自检 + docs/teach/RESOURCES.md", "20 min"),
    ("全量顺序读", "1 → 19", "约 6 h"),
]

ERRATA = [
    ("矩形窗的细图宽度", "0.89 W", "1.00 W",
     "0.89 是 sinc 主瓣系数，属「窗的频谱」口径；矩形窗的 PSF 就是它自己。独立 BP 实测 0.9995 W。"
     "见 <a href=\"{L}0004-window-width-03635.html\">课程 0004</a>。"),
    ("两套实现的旁瓣差", "25 dB", "同 Δ 下最大 9.3 dB",
     "25 dB 是把 Δ = 0.500 m 与 Δ = 0.689 m 两个不同的 Δ 直接相减得来的；"
     "自变量没对齐。该段是陡变段（每米 Δ 变化约 84 dB）。"
     "见 <a href=\"{L}0007-sidelobe-pslr.html\">课程 0007</a>。"),
    ("报告的 −3.9% 系统偏差", "物理效应", "ω-k 输出网格插值伪影",
     "两条独立 BP 与解析式 0.3635W 吻合到 0.6% 以内；偏低的只有 ω-k 那一列（网格 Δ/8 = 31.25 mm）。"
     "它是共模，在做差里自动抵消。"),
    ("d<sub>y</sub> = 15.625 mm 的性质", "一处「不自洽」", "继承来的仿真自定常量",
     "来自旧版「10 m 孔径 / 641 点」设计（10 m ÷ 640）；孔径加长到 12 m 时反过来用它定点数"
     "（12×64+1 = 769）。不影响任何分辨率类结论。"
     "见 <a href=\"{L}0003-parameter-chain.html\">课程 0003</a> §3。"),
    ("方位向分辨率指标", "需 L = 528.97 m 全驻留（0.0151 m）", "L = 8 m（1.000 m）",
     "0.0151 m 是理论天花板参考，不是指标；已从对比表移除。"),
    ("距离向带宽", "800 MHz / 160 MHz（方案原文）", "150 MHz（用户裁定）",
     "ρ<sub>z</sub> = c/(2×150 MHz) = 0.9993 m，恰好等于 1.000 m 上限，无余量。"),
]

LEDE = ("仓库里现在有 19 份本项目的 HTML 产物、1 份**别人的**汇报（作形态参考）、"
        "3 份生成器模板。这份地图给出观看顺序：先走结论线拿到全貌，"
        "再走教学线把每个数字的来源补上，最后按需回看背景与旧报告。")


# ---------------------------------------------------------------- 工具
def deck_pages(name="两叉架构_阶段汇报.html") -> str:
    """从已生成的翻页汇报里数页数 —— 免得地图里的「N 页主汇报」随时间过期。"""
    f = HTML.parent / name
    if not f.exists():
        sys.exit(f"阅读地图需要 output/show-me/{name} 已生成（先跑 deck 生成器）")
    h = f.read_text(encoding="utf-8")
    def cnt(kind):
        return len(re.findall(rf'<section class="slide[^"]*" id="slide-\d+" data-kind="{kind}"', h))
    main, supp = cnt("main"), cnt("supplement")
    return f"{main} 页主汇报 + {supp} 页补充" if supp != 1 else f"{main}"


def deck_pages_progress() -> str:
    """本次进展汇报的完整页数短语（含答疑附录与后置页）。"""
    f = HTML.parent / "项目进展_决策与复核.html"
    if not f.exists():
        sys.exit("阅读地图需要 output/show-me/项目进展_决策与复核.html 已生成（先跑 deck 生成器）")
    h = f.read_text(encoding="utf-8")

    def cnt(kind):
        return len(re.findall(rf'<section class="slide[^"]*" id="slide-\d+" data-kind="{kind}"', h))

    return f"{cnt('main')} 页主汇报 + {cnt('supplement')} 页答疑附录 + {cnt('ref')} 页后置页"


def fill(t: str) -> str:
    """数据字符串里的 {deck_pages} 等事实占位符，渲染时用实测值替换。"""
    t = t.replace("{deck_pages}", deck_pages())
    return t.replace("{deck_pages_progress}", deck_pages_progress())


def md_bold(t: str) -> str:
    """把数据里写的 **粗体** 转成 <strong>，免得数据字符串被 HTML 标签淹没。"""
    return re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)


def stat_of(rel: str):
    """返回 (相对链接, 大小字符串, 时间戳字符串)。"""
    p = ROOT / rel
    if not p.exists():
        sys.exit(f"阅读地图引用了不存在的文件：{rel}")
    link = os.path.relpath(p, HTML.parent).replace("\\", "/")
    kb = p.stat().st_size / 1024
    size = f"{kb:.0f} kB" if kb < 1000 else f"{kb/1024:.1f} MB"
    when = datetime.date.fromtimestamp(p.stat().st_mtime).strftime("%m-%d")
    return link, size, when


def lesson_mins(rel: str):
    """从课程页的 lesson-meta 里抓「约 N 分钟」。"""
    s = (ROOT / rel).read_text(encoding="utf-8")
    m = re.search(r"约\s*(\d+)\s*分钟", s)
    return int(m.group(1)) if m else 10


def item_html(it, group_status):
    link, size, when = stat_of(it["path"])
    status = it.get("status", group_status)
    label = {"now": "现行", "hist": "历史", "ref": "参考样本", "tpl": "生成器模板"}[status]
    bcls = {"now": "b-now", "hist": "b-hist", "ref": "b-ref", "tpl": "b-tpl"}[status]
    mins = it["mins"] if it["mins"] is not None else lesson_mins(it["path"])
    return f'''      <a class="item" href="{link}" data-id="{it['no']}" data-status="{status}">
        <div class="no">{it['no']}</div>
        <div class="body">
          <p class="title">{md_bold(fill(it['title']))}</p>
          <p class="why">{md_bold(fill(it['why']))}</p>
          <p class="meta">{link} · {size} · {when} 更新 · 约 {mins} min</p>
        </div>
        <div class="right">
          <span class="badge {bcls}">{label}</span>
          <button class="readbox" type="button" title="只做本地标记，不影响文件">标记已读</button>
        </div>
      </a>
'''


def build_section(sec):
    rows = "\n".join(item_html(it, sec["status"]) for it in sec["items"])
    total = sum((it["mins"] if it["mins"] is not None else lesson_mins(it["path"]))
                for it in sec["items"])
    cls = f' class="avoid"' if sec["id"] == "avoid" else ""
    if sec["id"] == "avoid":
        return (f'  <h2>{sec["title"]}<span class="sub">{sec["sub"]}</span></h2>\n'
                f'  <div class="avoid">\n{rows}  </div>\n')
    return (f'  <h2>{sec["title"]}<span class="sub">{sec["sub"]} · '
            f'{len(sec["items"])} 份 · 约 {total // 60} h {total % 60} min</span></h2>\n'
            f'{rows}\n')


def main():
    # 统计条
    n_now = sum(len(s["items"]) for s in SECTIONS)
    n_all = n_now + len(AVOID["items"])
    mins = sum((it["mins"] if it["mins"] is not None else lesson_mins(it["path"]))
               for s in SECTIONS for it in s["items"])
    stats = "".join(
        f'<div class="stat"><b>{v}</b><span>{k}</span></div>'
        for v, k in [(n_now, "本项目产物"), (len(AVOID["items"]), "别直接打开"),
                     (f"{mins // 60} h {mins % 60} m", "全量阅读"), (n_all, "HTML 总数")])

    # 过滤 chip
    counts = {}
    for s in SECTIONS:
        for it in s["items"]:
            counts[it.get("status", s["status"])] = counts.get(it.get("status", s["status"]), 0) + 1
    for it in AVOID["items"]:
        counts[it["status"]] = counts.get(it["status"], 0) + 1
    chips = '<button class="chip" data-filter="all" aria-pressed="true">全部<span class="n">%d</span></button>' % n_all
    for key, name in [("now", "现行"), ("hist", "历史"), ("ref", "参考样本"), ("tpl", "生成器模板")]:
        chips += (f'<button class="chip" data-filter="{key}" aria-pressed="false">'
                  f'{name}<span class="n">{counts.get(key, 0)}</span></button>')

    routes = "".join(
        f'''    <div class="route {s['tint']}">
      <div class="rk">{s['id'].replace('path', '路径')}</div>
      <div class="rt">{s['title'].split('· ')[-1]}</div>
      <p class="rd">{md_bold(s['sub'])}</p>
      <div class="chain">{' → '.join('<b>' + it['no'] + '</b>' for it in s['items'])}</div>
      <div class="dur">{len(s['items'])} 份 · 约 {sum((it['mins'] if it['mins'] is not None else lesson_mins(it['path'])) for it in s['items'])} 分钟</div>
    </div>''' for s in SECTIONS)

    goals = "".join(
        f'<tr><td class="goal">{md_bold(g)}</td><td class="chain">{c}</td><td class="t">{t}</td></tr>'
        for g, c, t in GOALS)
    errata = "".join(
        f'<tr><td>{n}</td><td class="was">{w}</td><td class="now">{c}</td>'
        f'<td class="where">{d.format(L=LR)}</td></tr>' for n, w, c, d in ERRATA)

    sections = "\n".join(build_section(s) for s in SECTIONS) + "\n" + build_section(AVOID)

    # 工作区反向链接：同样现算相对路径，不手写
    ws = [(ROOT / "docs" / "teach" / f, name) for f, name in
          [("MISSION.md", "MISSION"), ("NOTES.md", "NOTES"), ("RESOURCES.md", "RESOURCES")]]
    ws += [(ROOT / "docs" / "teach" / "lessons", "课程 0001–0008"),
           (ROOT / "docs" / "teach" / "reference", "速查表")]
    workspace = " · ".join(
        f'<a href="{os.path.relpath(w, HTML.parent).replace(chr(92), "/")}">{n}</a>' for w, n in ws)

    repl = {
        "{{lede}}": md_bold(LEDE),
        "{{workspace}}": workspace,
        "{{stats}}": stats,
        "{{chips}}": chips,
        "{{hint}}": "正在初始化…",
        "{{routes}}": routes,
        "{{sections}}": sections,
        "{{goals}}": goals,
        "{{errata}}": errata,
        "{{date}}": datetime.date.today().isoformat(),
    }
    html = TEMPLATE.read_text(encoding="utf-8")
    for k, v in repl.items():
        html = html.replace(k, v)

    left = [x.split("}}")[0] for x in html.split("{{")[1:] if "}}" in x]
    if left:
        sys.exit(f"模板仍有未替换的占位符：{sorted(set(left))[:8]}")

    HTML.write_text(html, encoding="utf-8")
    print(f"已生成 {HTML}  ({len(html)/1024:.1f} kB)")
    print(f"{n_now} 份本项目产物 + {len(AVOID['items'])} 份别直接打开 = {n_all} 个 HTML，"
          f"全量阅读约 {mins // 60} h {mins % 60} min")


if __name__ == "__main__":
    main()
