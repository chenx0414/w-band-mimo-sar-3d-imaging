#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 output/论文/ 的分节稿合并为单篇终稿（#28 通稿）。

单一事实源仍是各分节稿（00–08 + 附录 A + 参考文献）；本脚本只做：
  1) 去掉分节稿的编辑性块（节首口径/护栏、节末溯源表、节末参考文献）；
  2) 统一标题层级与编号（# N -> ## N，## N.x -> ### N.x）；
  3) 把「**图 N** ... 见 `figs/...`」转成可渲染的图片块 + 图题；
  4) 把内部溯源引用（ADR / ticket / 实跑 #）替换为终稿内节号或中性表述；
  5) 只在终稿 §0 保留「单位 / R1-R3 / 三条硬约束」，内部索引移入《通稿核对.md》。

运行：python tools/build_paper_final.py
输出：output/论文/终稿.md
"""
from __future__ import annotations

import io
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PAPER = os.path.join(ROOT, 'output', '论文')

FRONT = r"""# 机载下视稀疏 MIMO-SAR 三维成像中预求和窗口与位姿误差的联合设计

> 作者、单位、基金项目与作者简介：投稿时按《遥测遥控》模板补填。

## 摘要

针对 W 波段机载下视稀疏 MIMO-SAR 三维成像在无挂飞实测条件下的设计问题，提出预求和窗口与位姿误差的联合设计方法。机上对 576 个虚拟相位中心沿航迹加窗滑动求和并按步长抽取，窗长 $W$ 同时是下传压缩旋钮与运动误差相干长度；取 $W=L_e=\sqrt{R\lambda}\approx4.00\ \mathrm{m}$，把**机上那一步**的位姿误差相干长度从整段驻留 $528.97\ \mathrm{m}$（$12.70\ \mathrm{s}$）缩短到 $4.00\ \mathrm{m}$（$96.0\ \mathrm{ms}$、$132\times$），使机上补偿退化为窗口内 3–4 个实系数的低阶校正，主算力（整段驻留全五参数匹配滤波）留在地面。建立刚体五参数误差模型与闭式门限曲线 $A_{q,\max}(f,T)=(\lambda/16)/(S_q^{\mathrm{eff}}\cdot2\pi fT)$，给出 R1 可忽略档（双程相位 $\pi/8$）、R2 粗图不裂档（残余 $2\pi$–$3\pi$）、R3 细图档（双程相位 $\pi/2$）三档互不混用的口径，并据此把慢数据精度与上送率分配为 POS 选型要求。注入式几何域仿真的自对照与逐格复核表明：慢数据链无法单独满足 R1 全档，低频归 POS、高频归自聚焦；机上低阶校正把粗图裂化点由无校正的 $\approx0.5\ ^\circ/\mathrm{s}$ 推至 $\gtrsim12.6\ ^\circ/\mathrm{s}$，覆盖 $6.28\ ^\circ/\mathrm{s}$ 保守包络；机上/地面算力分工比 $G/P=5370$。论文明确无实测、阵元级误差显式排除与 R3 的仿真边界，并给出 21 项挂飞验证清单。

**关键词**：W 波段；机载 MIMO-SAR；三维成像；预求和；位姿误差；指标分配

**中图分类号**：TN957.52　　**文献标志码**：A

## 0 符号、单位与判据口径

> 本节是全篇的口径页：凡出现残差结论，必须写明它引用的是哪一档（R1 / R2 / R3），一条结论只引一档。

### 0.1 单位口径

本项目所有相位 / 路差数字**永远带单位口径**，四类口径不得互相替代：

| 数字 | 口径 | 值 | 用途 |
|---|---|---|---|
| $\pi/8$ | **双程相位** | $0.3927\ \mathrm{rad}$ | 保守档门限（R1） |
| $\pi/4$ | **双程相位** | $0.7854\ \mathrm{rad}$ | 文献「可忽略」档，**只作对照，不作判定** |
| $\pi/2$ | **双程相位** | $1.5708\ \mathrm{rad}$ | 静态孔径门限（菲涅尔）；细图档 R3 |
| $\lambda/16$ | **双程路差** | $0.200\ \mathrm{mm}$ | 破坏判据（R1 的路差形式） |
| $\lambda/8$ | **双程路差** | $0.400\ \mathrm{mm}$ | 文献「可忽略」档（$\pi/4$），**只作对照** |
| $\lambda/8$ | **单程路差** | $0.400\ \mathrm{mm}$ | 菲涅尔单程写法，等价双程相位 $\pi/2$ |

> **同一符号两种口径的陷阱**：$\lambda/8$ 在两个口径下数值都是 $0.400\ \mathrm{mm}$ —— 作**双程**路差时对应双程相位 $\pi/4$，作**单程**路差时对应双程相位 $\pi/2$。引用时「双程/单程」二字不可省。双程相位 $\pi/2$ 的**双程**路差是 $\lambda/4=0.801\ \mathrm{mm}$（不是 $\lambda/8$）。

波长取项目基准 $\lambda=3.2029\ \mathrm{mm}$（**不用** $c=3\times10^8$ 的四舍五入值）。投影链全程闭式：

$$
\Delta q_{\mathrm{res}}\ \xrightarrow{S_q^{\mathrm{eff}}}\ \Delta R_{2\mathrm{way}}\ \xrightarrow{2\pi/\lambda}\ \Delta\varphi\le\pi/8 .
$$

前因子是 $2\pi/\lambda$，不是 $4\pi/\lambda$。

### 0.2 R1 / R2 / R3 三层口径表

**表 0-1 R1 / R2 / R3 三层口径（一条结论只引用一档）**

| 档 | 名称 | 数值 | 适用对象 |
|---|---|---|---|
| **R1** | 可忽略档 | 双程相位 $\pi/8$（$0.3927\ \mathrm{rad}$）/ 双程路差 $\lambda/16=0.200\ \mathrm{mm}$ | 判「**不引入可见退化**」；**进指标分配表的判定列（保守下界）**；时变免补偿 / 残差门限 |
| **R2** | 粗图不裂档 | 残余 $\approx1.5\pi$ 起可见（$-3\ \mathrm{dB}$ 宽 $\pm11\%$）；$\approx2.5\pi$ 判裂化（$corr=0.5$）；容差带 $\approx2\pi$–$3\pi$ | **机上粗图**（非聚焦、跨航迹宽带）的可接受判据 |
| **R3** | 细图档 | 残余**双程相位** $\pi/2$（等价双程路差 $\lambda/4=0.801\ \mathrm{mm}$、单程路差 $\lambda/8=0.400\ \mathrm{mm}$）；细图 $-3\ \mathrm{dB}$ 主瓣增宽 $\le10\%$（$\pi/2$ 处实测 $+7.9\%$） | **地面细支路**（聚焦、整段驻留相干 $528.97\ \mathrm{m}$ / $12.70\ \mathrm{s}$） |

> **硬规则**：一条结论只能引用一档，且必须写出引用的是哪一档；需要并列两档时**分行并列**，不合并、不取平均、不以其中一个代表另一个。反例：用 R1 的 $\pi/8$ 判「粗图能不能用」（跨档），或用 R2 的 $2\pi$–$3\pi$ 判指标分配达标（跨档）。

### 0.3 三条写作硬约束

1. **「机上」不可省。** 地面细支路的相干长度**仍是整段驻留**；正确写法是「**机上那一步**的位姿误差相干长度从整段驻留 $528.97\ \mathrm{m}$ 缩到 $4.00\ \mathrm{m}$（$132\times$）」。违例：「缩短了**全链**相干长度」。
2. **不写「分辨率更高 / 算法更优」。** 数据量与分辨率落在同一条**等积线**「点数 $\times$ 分辨率 $\approx737\ \mathrm{m\cdot}$点」；两叉**不移动**这条线，只移动每个点覆盖的驻留长度。
3. **不写「免补偿」。** 免补偿所需姿态率 $\lesssim0.080\ ^\circ/\mathrm{s}$（R1），比保守包络严 2–3 个数量级；**时变仍须补偿**。

---
"""


def strip_section(text: str) -> str:
    text = text.replace('\r\n', '\n')
    lines = text.split('\n')
    while lines and not lines[0].startswith('# '):
        lines.pop(0)
    while len(lines) > 1 and (lines[1].startswith('>') or not lines[1].strip()):
        lines.pop(1)
    text = '\n'.join(lines)
    text = re.split(r'\n##[^\n]*本节结论溯源', text)[0]
    text = re.split(r'\n##[^\n]*本节参考文献', text)[0]
    text = text.rstrip()
    text = re.sub(r'\n---\s*$', '', text)
    return text.strip() + '\n'


def shift_headings(text: str) -> str:
    def repl(m):
        return '#' * (len(m.group(1)) + 1) + ' ' + m.group(2)
    return re.sub(r'(?m)^(#{1,3})\s+(.*)$', repl, text)


def strip_links(text: str) -> str:
    return re.sub(r'\[([^\]]+)\]\((?:https?://|mailto:)[^)]*\)', r'\1', text)


FIG_FALLBACK = {
    1: 'figs/fig1_三维观测几何.png',
    2: 'figs/fig2_两叉信号链.png',
    3: 'figs/fig3_扫窗长W.png',
    4: 'figs/fig4_静态组合判据.png',
    5: 'figs/fig5_误差源三层与斜坡.png',
    6: 'figs/fig6_粗图保真度边界.png',
    7: 'figs/fig7_细图退化.png',
    8: 'figs/fig8_门限曲线.png',
    9: 'figs/fig9_指标分配曲线族.png',
    10: 'figs/fig10_慢数据残差预算链.png',
    11: 'figs/fig11_机上地面算力拆分.png',
    12: 'figs/fig12_分配判定逐格复核.png',
}


def insert_figures(text: str) -> str:
    lines = text.split('\n')
    result: list[str] = []
    for line in lines:
        m = re.match(r'^\*\*图\s*(\d+)\*\*', line.strip())
        path = None
        if m:
            pm = re.search(r'`(figs/[^`]+?\.png)`', line)
            if pm:
                path = pm.group(1)
        if path and not (result and result[-1].startswith('![')):
            result.append('![图 %s](%s)' % (m.group(1), path))
            result.append('')
        result.append(line)
    text = '\n'.join(result)
    text = re.sub(r'。?见\s*`figs/[^`]+?\.png`', '', text)
    text = re.sub(r'（该图另含[^）]*）。', '。', text)
    return text


REPLACEMENTS = [
    ('来自 ADR-0001 的**静态菲涅尔判据**', '来自**静态菲涅尔判据**'),
    ('ADR-0001 的**静态组合判据**', '**静态组合判据**'),
    ('机制上由 ADR-0006 §1 的**跨航迹线性斜坡**决定', '机制上由 §3.3 的**跨航迹线性斜坡**决定'),
    ('ADR-0004 的算力拆分', '§6.6 的算力拆分'),
    ('沿 ADR-0002「单点超限即判破坏」口径', '沿「单点超限即判破坏」口径'),
    ('与 ADR-0002「单点超限即判破坏」同形', '与「单点超限即判破坏」的判定同形'),
    (r'表中 $S_q$ 取 ADR-0003 §3 的落地读数；§3 表 3-2 对 $\alpha$、$x_c$ 给出的是 ADR-0006 的偏离峰值 / 最大投影口径',
     r'表中 $S_q$ 取 §4.3 的落地读数；§3 表 3-2 对 $\alpha$、$x_c$ 给出的是 §3.3 的偏离峰值 / 最大投影口径'),
    ('（ADR-0007 #23 护栏 #2）', '（§5.3 的评估点护栏）'),
    ('（ADR-0007 §7 #25 复核补记）', '（§5.3 的量化护栏）'),
    ('（ADR-0007 §8）', '（§5.4）'),
    ('由表 5-1 / 5-2 收成一行选型要求（ADR-0007）', '由表 5-1 / 5-2 收成一行选型要求'),
    ('（spec #20 Out of Scope）', '（不在本文范围）'),
    ('ADR-0007 表 1 / 表 2 的判定列', '表 5-1 / 5-2 的判定列'),
    ('（spec #20 Testing Decisions）', '（本文的验证约定）'),
    (r'按 ADR-0007 §3 的 $\Delta q_{\rm res}$ 重算', r'按 §5.1 的 $\Delta q_{\rm res}$ 重算'),
    ('按 ADR-0002 破坏判据', '按 §3.2 的破坏判据'),
    ('（spec #20 决定 4）', '（本文的复用边界）'),
    ('在 ADR-0004 Context', '在 §2.5'),
    ('ADR-0003 Consequences 与 ADR-0004 Considered Options（选项 A 已否决）', '§4.5 与 §2.2（「免补偿」已判不成立）'),
    ('（spec #20「换刊后备」）', '（见换刊改写表）'),
    (r'（按 §4.1 圆整门限 $1.04\ \mathrm{mm/s}$；精确门限 $1.0425\ \mathrm{mm/s}$ 时为 $3012\times$ / $604\times$，见 §0.5.1）',
     r'（按 §4.1 圆整门限 $1.04\ \mathrm{mm/s}$；精确门限 $1.0425\ \mathrm{mm/s}$ 时为 $3012\times$ / $604\times$）'),
    ('在 §0.6 黑名单', '在 §0.3 的写作清单'),
    ('实跑 #15b', '§2.6 的仿真'),
    ('实跑 #15e', '§2.5 的仿真'),
    ('实跑 #18', '§6.4 的仿真'),
    ('实跑 #22', '§6.5 的仿真'),
    ('实跑 #23', '§6.7 的逐格复核'),
    ('实跑 #17', '§6.6 的算力实测'),
    ('实跑 #10', '§6.2 的自对照'),
    ('ticket #22', '§6.5'),
    ('ticket #25', '附录 A'),
    ('ticket #4', '机载 POS 档位调研'),
    ('spec #20', '本文方案'),
    ('#18', '§6.4'), ('#22', '§6.5'), ('#23', '§6.7'),
    ('#17', '§6.6'), ('#10', '§6.2'), ('#15b', '§2.6'), ('#15e', '§2.5'),
    ('ADR-0001', '§0.2'), ('ADR-0002', '§3.1'), ('ADR-0003', '§4'),
    ('ADR-0004', '§2'), ('ADR-0005', '§6.1'), ('ADR-0006', '§3.3'),
    ('ADR-0007', '§5'),
]


def neutralize(text: str) -> str:
    for a, b in REPLACEMENTS:
        text = text.replace(a, b)
    text = re.sub(r'（\s*）', '', text)
    text = re.sub(r'，\s*，', '，', text)
    text = re.sub(r'。\s*。', '。', text)
    text = re.sub(r'[ \t]{2,}', ' ', text)
    # ADR mapping may leave a stale sub-section suffix ('§3.3 §2'); collapse it.
    text = re.sub(r'§(0\.2|3\.1|4|2|6\.1|3\.3|5)\s*§\d+(?:[–-]§?\d+)?', r'§\1', text)
    text = re.sub(r'§(6\.4|6\.5|6\.7|6\.6|6\.2|2\.6|2\.5)\s*§\d+', r'§\1', text)
    return text


def main() -> None:
    parts = [FRONT]
    for name in ['01_引言.md', '02_两叉架构与压缩-相干长度耦合.md',
                 '03_位姿误差源边界与刚体五参数.md', '04_时变误差模型与门限曲线.md',
                 '05_指标分配.md', '06_注入式验证.md',
                 '07_局限与挂飞验证清单.md', '08_结论.md']:
        raw = io.open(os.path.join(PAPER, name), encoding='utf-8').read()
        body = strip_section(raw)
        body = shift_headings(body)
        body = strip_links(body)
        body = insert_figures(body)
        body = neutralize(body)
        parts.append(body)
        parts.append('\n---\n')

    app = io.open(os.path.join(PAPER, '附录A_挂飞验证清单.md'), encoding='utf-8').read()
    app = app.replace('\r\n', '\n')
    app = re.sub(r'^# .*?$', '## 附录 A 挂飞验证清单', app, count=1, flags=re.M)
    app = re.sub(r'(?m)^##\s+(A\.)', lambda m: '### ' + m.group(1), app)
    # drop the internal editorial blockquote under the appendix title
    alines = app.split('\n')
    ti = next((i for i, l in enumerate(alines) if l.startswith('## 附录')), 0)
    j = ti + 1
    while j < len(alines) and (alines[j].startswith('>') or not alines[j].strip()):
        j += 1
    alines = alines[:ti + 1] + alines[j:]
    app = '\n'.join(alines)
    app = strip_links(app)
    app = neutralize(app)
    parts.append(app.strip() + '\n\n---\n')

    refs = io.open(os.path.join(PAPER, '参考文献.md'), encoding='utf-8').read()
    refs = refs.replace('\r\n', '\n')
    refs = re.sub(r'^# .*?$', '## 参考文献', refs, count=1, flags=re.M)
    refs = re.sub(r'(?ms)^##\s*获取状态.*$', '', refs)
    refs = strip_links(refs)
    parts.append(refs.strip() + '\n')

    out = '\n'.join(parts)
    out = re.sub(r'\n{3,}', '\n\n', out)
    out = re.sub(r'的仿真 (定界|实测|在|给出)', lambda m: '的仿真' + m.group(1), out)
    out = re.sub(r'(?m)^(## [^\n]+)\n(### )', lambda m: m.group(1) + '\n\n' + m.group(2), out)
    out = re.sub(r'(?m)^(## [^\n]+)\n([^#\n])', lambda m: m.group(1) + '\n\n' + m.group(2), out)
    out = re.sub(r'([取即由])§', lambda m: m.group(1) + ' §', out)
    out = out.replace('§4/0006', '§4.3')
    out = out.replace('ticket §6.4 / §6.5', '§6.4 / §6.5')
    out = out.replace('tickets §6.4 / §6.5 / §6.7', '§6.4 / §6.5 / §6.7')
    out = out.replace('§6.7 的逐格复核 §5', '§6.7')
    out = out.replace('§6.4 的仿真 的 6 参数', '§6.4 的仿真中的 6 参数')
    out = out.replace('§6.4 的仿真 改用', '§6.4 的仿真改用')
    out = out.replace('§6.4 的仿真 的', '§6.4 的仿真中的')
    out = out.replace('§6.2 的自对照 显示', '§6.2 的自对照显示')
    out = out.replace('§6.7 的逐格复核 逐位', '§6.7 的逐格复核逐位')
    out = out.replace('§6.4 的仿真 实测', '§6.4 的仿真实测')
    out = out.replace('§6.4 的仿真 定界', '§6.4 的仿真定界')
    out = out.replace('§2.5 的仿真 给出', '§2.5 的仿真给出')
    out = out.replace('§2.6 的仿真 在', '§2.6 的仿真在')
    out = out.replace('§5 表 2', '§5 表 5-2').replace('§5 表 1', '§5 表 5-1')
    out = re.sub(r'的仿真\s+的', '的仿真中的', out)
    out = out.replace('ticket §', '§')
    out = out.replace('§0.2 / 0002 / 0003', '§0.2')
    out = out.replace('§6.5 / §5.5 复核补记', '§6.5')
    out = out.replace('§6.4 / §2 末复核注 / §5.4 复核补记', '§6.4')
    out = out.replace('对应论文 §5 / §5 表 5-1 / 表 2', '对应论文 §5（表 5-1 / 5-2）')
    out = out.replace('本文方案 Testing decisions', '本文的验证约定')
    out = out.replace('与 ADR 冲突时以 ADR 为准', '与前文 §0 冲突时以 §0 为准')
    out = out.replace('§6.7 的逐格复核 记', '§6.7 的逐格复核记')
    out = out.replace('按 §5 进残差、不可省', '按 §5.3 进残差、不可省')
    out = re.sub(r'的仿真\s+', '的仿真', out)
    out = re.sub(r' +', ' ', out)
    io.open(os.path.join(PAPER, '终稿.md'), 'w', encoding='utf-8').write(out)
    print('written', os.path.join(PAPER, '终稿.md'))


if __name__ == '__main__':
    main()
