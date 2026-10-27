#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""篇 A（理想模型篇）简单稿的机器核对（#37）。

与 `tools/paper_final_check.py` 同形，但只认
`output/论文/篇A/02_简单稿_理想模型篇.md`（下面简称 02）。

检查项：
  1) 结构：节号 / 三级节号 / 图号 / 图件存在性 / 附录；
  2) 关键数值：02 的全部关键读数 + 附录 B 的派生算式（断言表 = 期望值，02 漂了就红）；
  3) 表述红线：不得出现的口径词、必须出现的限定词与判据；
     红线判**整组**（`01` §3 自足辩护 + `02` 简单稿），不只判 02 ——
     口径写反会先在笔记里出现（`#31` §4 的 7.3% 事故），那半天它就躺在闸门眼皮外；
  3b) 方向红线：`ρ_细 = 0.3635W` 下 `W` 变窄只会使细图**更细**，同行写「变粗」即红；
      `00_素材对账与骨架.md` 不参与红线（它按设计要引出被禁字面量当规则写）；
  4) 内部编号清理：票号只在文件头元信息、内部工号不进摘要与结论、ADR 编号必须存在；
  5) 节引用与附录 B 索引：§x.y 能对上标题，附录 B 每行给的路径必须存在。

运行：python tools/paper_a_check.py
退出码：0 = 全过；1 = 有 FAIL

注意：断言表故意与 02 正文重复 —— 它不是第二真相，是测试夹具。
数值一律取 02 里的 Markdown 原文形式（含 U+2212 负号 `−`、`×`、`~`），不做 LaTeX 转义。
"""
from __future__ import annotations

import io
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)

from check_all import gitignored  # noqa: E402  —— 生成物豁免，复用闸门里现成的那一个

REL = 'output/论文/篇A/02_简单稿_理想模型篇.md'
DOC = os.path.join(ROOT, 'output', '论文', '篇A', '02_简单稿_理想模型篇.md')
DOC_DIR = os.path.dirname(DOC)

# 表述红线判整组：同目录同族的稿与笔记（00 除外，理由见 EXCLUDED）
GROUP_REL = ['output/论文/篇A/01_W等于Le的自足辩护.md',
             'output/论文/篇A/02_简单稿_理想模型篇.md']
EXCLUDED = {'00_素材对账与骨架.md':
            '对账表按设计要引出被禁字面量（它是规则表，不是正文）'}

# 附录 B 里的路径有裸文件名与 `...` 省略写法，按这几个目录解析
SEARCH_DIRS = ['', 'output/论文', 'output/论文/篇A',
               'output/simulation_output_matlab_v4', 'output/simulation_output_matlab_v5',
               'docs', 'docs/adr']

# ---------------------------------------------------------------- 2  关键数值
# (02 里的原文写法, 出处)
KEY_NUMBERS: list[tuple[str, str]] = [
    # 几何 / 系统参数
    ('λ = 3.2029 mm', '§2.1 中心波长'),
    ('R_0 = 4997.003 m', '§2.1 / §6.2 目标斜距'),
    ('528.97 m', '整段驻留（照射区）长度'),
    ('12.70 s', '驻留时长'),
    ('33855', '仿真快照数'),
    ('SNR = 30 dB', '定义域噪底'),
    ('576', 'VPC 个数'),
    ('D_vpc ≈ 1.5 m', '§3.3 收发基线'),
    # 窗长 / 相干长度 / 边界
    ('4.001 m', '§3.2 W = L_e'),
    ('96.0 ms', '§3.2 T_coh'),
    ('132×', '§3.2 驻留 / T_coh'),
    ('4.00 m', '设计点窗长'),
    ('1.00 m', 'Δ 设计律'),
    # t34 点目标 → 多点目标（粗图 / 精图成对，2026-10-22 MATLAB 实跑）
    ('0.00 m', 't34 逐点峰值偏差'),
    ('4.10 m', 't34 粗图跨航迹 −3 dB 宽'),
    ('1.42 m', 't34 三维切片距离向 −3 dB 宽'),
    ('W = 4Δ', '§5.1 设计律'),
    ('Δ = W/4', '抽取步长设计律'),
    ('1.414 m', '§5.2 第二条 Δ 边界'),
    ('1.659 m', '§5.2 第三条 Δ 边界'),
    ('±4.00 m', '可用方位幅宽'),
    ('Φ_ap = π/2', '§3.3 方位窗残差'),
    ('1.141 × (π/2)', '§3.3 Φ_total'),
    ('1.141 × (π/2) − π/2', '§3.3 Φ_vpc 派生'),
    ('0.22 rad', '§3.3 Φ_vpc'),
    ('3.709 m', '§3.3 W_max'),
    ('7.3%', '§3.3 W_max 相对 L_e 的收窄'),
    # 分辨率 / 幅宽
    ('0.3635W', 'ρ_细 系数'),
    ('0.3635 W', '§5.1 公式块的 ρ_细'),
    ('2λR/W', '等效合成孔径（行内）'),
    ('2 λ R / W', '等效合成孔径（公式块）'),
    ('λ R / (4 Δ)', '§5.1 幅宽公式块'),
    ('1.45 m', '设计律 ρ_细 = 0.3635 × 4.001'),
    ('8.0 m', '设计点等效孔径 / v5 表 L_A'),
    # 三口径 / 等积线
    ('−1.9%~+2.8%', '等孔径差'),
    ('−3.8%~−0.1%', '等数据差'),
    ('737 m·点', '等积线'),
    ('0.49%', '等积线散布'),
    ('738.6', 'case 1 等积线乘积'),
    ('737.5', 'case 2 等积线乘积'),
    ('736.0', 'case 3 等积线乘积'),
    ('735.1', 'case 4 等积线乘积'),
    ('1/16', '等驻留下传点数比'),
    ('0.3492 m', 'W = 1 m 两叉细图'),
    ('0.3477 m', 'W = 1 m 等数据基线'),
    ('−0.4%', '等驻留分辨率差'),
    ('0.4%', '等驻留分辨率差（§4.2 写法）'),
    ('0.9599 m', '12 m 子孔径参考基线'),
    ('64×', '设计点下传压缩比'),
    ('16×', 'W = 1 m 下传压缩比'),
    # v5 四算例表
    ('0.50', 'case 1 W'),
    ('2.00', 'case 3 W'),
    ('0.125', 'case 1 Δ'),
    ('0.250', 'case 2 Δ'),
    ('0.500', 'case 3 Δ'),
    ('1.000', 'case 4 Δ'),
    ('4228', 'case 1 下传点数'),
    ('2112', 'case 2 下传点数'),
    ('1054', 'case 3 下传点数'),
    ('525', 'case 4 下传点数'),
    ('64.0', 'case 1 L_A'),
    ('32.0', 'case 2 L_A'),
    ('16.0', 'case 3 L_A'),
    ('66.1', 'case 1 L_B'),
    ('33.0', 'case 2 L_B'),
    ('16.5', 'case 3 L_B'),
    ('8.2', 'case 4 L_B'),
    ('0.1747', 'case 1 两叉细图'),
    ('0.6983', 'case 3 两叉细图'),
    ('1.4001', 'case 4 两叉细图（设计点实测）'),
    ('0.1795', 'case 1 等孔径 A'),
    ('0.3589', 'case 2 等孔径 A'),
    ('0.7142', 'case 3 等孔径 A'),
    ('1.3729', 'case 4 等孔径 A'),
    ('0.1745', 'case 1 等数据 B'),
    ('0.6880', 'case 3 等数据 B'),
    ('1.3473', 'case 4 等数据 B'),
    # 可分离性 / t15b
    ('7.6917 m', '跨航迹 −3 dB 宽度'),
    ('0.13 dB', '可分离性偏差'),
    ('2.2 × 10^{-5} rad', '非可分离交叉相位上界'),
    ('−25 dB', '可分离性偏差的统计门'),
    ('−3 dB', '宽度门限'),
    ('0.02 m', '§6.1 细网格'),
    # 算力拆分
    ('5370', '附录 A G/P'),
    ('G/P = 5370', '附录 A 分工比'),
    # 附录 B 的派生算式（算式本身也是断言：写错方向即红）
    ('0.3635 × 4.001', '1.45 的算式'),
    ('1.45 = 0.3635 × 4.001', '附录 B 派生算式'),
    ('8.0 = 2λR_0/4.00', '附录 B 派生算式'),
    ('4.00 = λR_0/4', '附录 B 派生算式'),
    ('64× = 33855/525', '附录 B 派生算式'),
    ('16× = 33855/2112', '附录 B 派生算式'),
    ('0.4% = (0.3492 − 0.3477)/0.3492', '附录 B 派生算式'),
    ('738.6 = 4228 × 0.1747', '附录 B 派生算式'),
    # 复现参数（不是性能读数，但同样不许漂）
    ('rng(0)', '§6.1 复现种子'),
    ('20261015', '§6.1 t15e 复现种子'),
    ('W_scan = [0.5 1 2 4]', '§6.1 扫窗长向量'),
    ('12 m', '处理孔径'),
]

# ---------------------------------------------------------------- 3  表述红线
# (正则/字面量, 说明)：出现即 FAIL
FORBIDDEN = [
    (r'(?<![0-9A-Za-z_])R[123](?![0-9A-Za-z_])', 'R1 / R2 / R3 —— 篇 A 不按这个分层口径讲'),
    ('免补偿', '「免补偿」—— 硬约束里不许出现的表述'),
    ('分辨率更高', '「分辨率更高」—— 硬约束里不许出现的表述'),
    ('算法更优', '「算法更优」—— 硬约束里不许出现的表述'),
    ('运动误差', '「运动误差」—— 篇 A 用「位姿误差 / 时变误差」'),
]

# (字面量, 说明)：至少出现一次
REQUIRED = [
    ('等积线', '「点数 × 分辨率」不变量必须被点名'),
    ('不移动', '「两叉不移动等积线」必须被写明'),
    ('下传压缩器', '「两叉是下传压缩器」的定性必须被写明'),
]

# ---------------------------------------------------------------- 3b  方向红线
# `ρ_细 = 0.3635W`：W 变窄 ⇒ 细图**更细**。同行出现「变粗」类方向词即红。
# 豁免「不是粗 / 而非粗 / 原写 / 回改 / 写反」—— 补记与纠正语境要能把错句引出来。
DIRECTION = {
    'subject': r'ρ_细|0\.3635\s*W',
    'coarse': r'变粗|更粗|同比例粗|越粗',
    'exempt': r'不是粗|而非粗|原写|回改|写反|改回',
    'why': 'ρ_细 = 0.3635W，W 变窄只会使细图更细 —— 写「变粗」即方向写反',
}

# 「位姿误差」合法，但每一处都必须落在「理想模型定义 / 指向篇 B」的语境里
POSE_MARKERS = ['篇 B', '篇B', '本篇', '全零', '五参数', '理想模型', '定义域', '边界']


def resolve_path(token: str) -> str | None:
    """把附录 B 的路径记号解析成仓库内的真实文件；`...` 当作省略号通配。"""
    tok = token.replace('\\', '/').strip()
    if '...' in tok:
        pre, suf = tok.split('...', 1)
        for d in SEARCH_DIRS:
            full = os.path.join(ROOT, d)
            if not os.path.isdir(full):
                continue
            for name in sorted(os.listdir(full)):
                if name.startswith(pre) and name.endswith(suf) and os.path.isfile(
                        os.path.join(full, name)):
                    return os.path.join(d, name).replace('\\', '/').lstrip('/')
        return None
    for d in SEARCH_DIRS:
        if os.path.isfile(os.path.join(ROOT, d, tok)):
            return os.path.join(d, tok).replace('\\', '/').lstrip('/')
    return None


def section(text: str, head: str, stops: tuple[str, ...] = ('\n## ',)) -> str:
    """取某个 `## <head>` 到下一个 `## ` 之间的正文。"""
    m = re.search(r'^## ' + re.escape(head) + r'(?:\s.*)?$', text, re.M)
    if not m:
        return ''
    rest = text[m.end():]
    cuts = [rest.find(s) for s in stops if rest.find(s) >= 0]
    return rest[:min(cuts)] if cuts else rest


def main() -> int:
    if not os.path.exists(DOC):
        print(f'FAIL 缺文件：{REL}（篇 A 简单稿不在了，断言集无从核对）')
        return 1
    text = io.open(DOC, encoding='utf-8').read()
    group: dict[str, str] = {}
    for rel in GROUP_REL:
        full = os.path.join(ROOT, rel)
        if os.path.exists(full):
            group[os.path.basename(rel)] = io.open(full, encoding='utf-8').read()
        else:
            group[os.path.basename(rel)] = ''
    report: list[str] = []
    fails: list[str] = []
    shorts: list[str] = []

    def line(s: str = '') -> None:
        report.append(s)
        print(s)

    def fail(msg: str, short: str = '') -> None:
        """`short` 进末行摘要（闸门只看得见末行），`msg` 进完整报告。"""
        fails.append(msg)
        one = short or msg.split('**FAIL**', 1)[-1].strip().splitlines()[0]
        shorts.append(' '.join(one.split())[:120])
        line(msg)

    line('# 篇 A（理想模型篇）数值断言 · 机器报告')
    line()
    line(f'> 由 `tools/paper_a_check.py` 生成；被检查对象：`{REL}`。')
    line('> 断言表故意与正文重复：它不是第二真相，是测试夹具 —— 02 漂了它就红。')
    line()

    # ------------------------------------------------------------ 1  结构
    line('## 1 结构')
    line()
    h2 = re.findall(r'^## (.+)$', text, re.M)
    nums = [int(n) for n in re.findall(r'^## (\d+)\s', text, re.M)]
    line('- 二级标题：' + ' / '.join(h2))
    if not nums:
        fail('- **FAIL** 找不到 `## 1`–`## 8` 形式的编号节')
    elif nums != list(range(1, len(nums) + 1)):
        fail(f'- **FAIL** 编号节不连续：{nums}')
    else:
        line(f'- PASS 编号节 `## 1`–`## {len(nums)}` 连续（共 {len(nums)} 节）')

    h3_pairs = [(int(a), int(b)) for a, b in
                re.findall(r'^### (\d+)\.(\d+)\s', text, re.M)]
    line('- 三级标题：' + '、'.join(f'{a}.{b}' for a, b in h3_pairs))
    bad_h3 = [f'{a}.{b}' for a, b in h3_pairs if a not in nums]
    if bad_h3:
        fail(f'- **FAIL** 三级标题的主号没有对应的二级节：{"、".join(bad_h3)}')
    groups: dict[int, list[int]] = {}
    for a, b in h3_pairs:
        groups.setdefault(a, []).append(b)
    gaps = [f'§{a}：{subs}' for a, subs in groups.items() if subs != list(range(1, len(subs) + 1))]
    if gaps:
        fail('- **FAIL** 三级节号不连续：' + '；'.join(gaps))
    elif not bad_h3:
        line(f'- PASS 三级节号按主号连续（共 {len(h3_pairs)} 个）')

    figs = [(int(n), p) for n, p in re.findall(r'^!\[图 (\d+)\]\(([^)]+)\)', text, re.M)]
    caps = [int(n) for n in re.findall(r'^\*\*图 (\d+)\*\*', text, re.M)]
    line(f'- 插图：{[n for n, _ in figs]}；图注：{caps}')
    if [n for n, _ in figs] != list(range(1, len(figs) + 1)):
        fail(f'- **FAIL** 插图编号不是从 1 连续：{[n for n, _ in figs]}')
    if caps != list(range(1, len(caps) + 1)):
        fail(f'- **FAIL** 图注编号不是从 1 连续：{caps}')
    if [n for n, _ in figs] != caps:
        fail(f'- **FAIL** 插图与图注对不上：插图 {[n for n, _ in figs]} / 图注 {caps}')
    missing_fig = []
    for n, path in figs:
        full = os.path.normpath(os.path.join(DOC_DIR, path))
        rel = os.path.relpath(full, ROOT).replace('\\', '/')
        if not os.path.exists(full) and not gitignored(rel):
            missing_fig.append(f'图 {n} → {rel}')
    if missing_fig:
        fail('- **FAIL** 图件不存在：' + '；'.join(missing_fig))
    elif figs:
        line(f'- PASS {len(figs)} 幅插图的文件都在盘上')

    for head in ('附录 A', '附录 B'):
        cnt = len(re.findall(r'^## ' + re.escape(head) + r'(?:\s.*)?$', text, re.M))
        if cnt != 1:
            fail(f'- **FAIL** `## {head}` 出现 {cnt} 次（应为 1 次）')
        else:
            line(f'- PASS `## {head}` 各一份')
    line()

    # ------------------------------------------------------------ 2  关键数值
    line('## 2 关键数值')
    line()
    missing = [(k, w) for k, w in KEY_NUMBERS if k not in text]
    if missing:
        fail(f'- **FAIL** 02 缺 {len(missing)} 项关键数值：',
             f'关键数值缺 {len(missing)} 项：' + '、'.join(k for k, _ in missing))
        for k, w in missing:
            line(f'    - `{k}`（{w}）')
    else:
        line(f'- PASS 全部 {len(KEY_NUMBERS)} 项关键数值均在 02 中出现。')
    line()

    # ------------------------------------------------------------ 3  表述红线
    line('## 3 表述红线（整组：' + '、'.join(os.path.basename(r) for r in GROUP_REL) + '）')
    line()
    for rel in GROUP_REL:
        if not group.get(os.path.basename(rel)):
            fail(f'- **FAIL** 缺文件：`{rel}`（红线判整组，缺一个就判不了）')
    for pat, why in FORBIDDEN:
        hits = [(name, [m.group(0) for m in re.finditer(pat, body)])
                for name, body in group.items()]
        hits = [(n, h) for n, h in hits if h]
        if hits:
            detail = '；'.join(f'{n} {len(h)} 次' for n, h in hits)
            fail(f'- **FAIL** 出现 `{why}`（{detail}）')
        else:
            line(f'- PASS 整组不出现 `{why}`')

    # 3b 方向红线：逐行判，ρ_细 与「变粗」同行即红（豁免补记语境）
    dir_hits = []
    for name, body in group.items():
        for i, ln in enumerate(body.splitlines(), 1):
            if (re.search(DIRECTION['subject'], ln)
                    and re.search(DIRECTION['coarse'], ln)
                    and not re.search(DIRECTION['exempt'], ln)):
                dir_hits.append(f'{name}:{i}  {ln.strip()[:80]}')
    if dir_hits:
        fail('- **FAIL** ' + DIRECTION['why'] + '：\n      ' + '\n      '.join(dir_hits))
    else:
        line(f'- PASS 方向红线：{len(group)} 个文件逐行扫「{DIRECTION["subject"]} × {DIRECTION["coarse"]}」无冲突')
    line(f'  （`00` 不参判：{EXCLUDED["00_素材对账与骨架.md"]}）')

    for needle, why in REQUIRED:
        cnt = text.count(needle)
        if cnt == 0:
            fail(f'- **FAIL** 缺 `{needle}`：{why}')
        else:
            line(f'- PASS `{needle}` 出现 {cnt} 次：{why}')

    abstract = section(text, '摘要')
    concl = section(text, '8 结论')
    for name, body in (('摘要', abstract), ('结论 §8', concl)):
        if '机上' not in body:
            fail(f'- **FAIL** {name} 里没有「机上」—— 限定词在头条结论里不可省')
    line(f'- PASS 「机上」全文出现 {text.count("机上")} 次（摘要 {abstract.count("机上")} 次，'
         f'结论 {concl.count("机上")} 次）')

    bad_pose = []
    for m in re.finditer('位姿误差', text):
        ctx = text[max(0, m.start() - 45):m.end() + 60]
        if not any(k in ctx for k in POSE_MARKERS):
            bad_pose.append(ctx.replace('\n', ' ')[:70])
    if bad_pose:
        fail(f'- **FAIL** {len(bad_pose)} 处「位姿误差」不在「理想模型定义 / 指向篇 B」语境里：'
             + '；'.join(bad_pose))
    else:
        line(f'- PASS {text.count("位姿误差")} 处「位姿误差」全部落在理想模型定义或指向篇 B 的语境里'
             '（允许出现，不进黑名单）')
    line()

    # ------------------------------------------------------------ 4  内部编号
    line('## 4 内部编号清理')
    line()
    head, body = text.split('## 摘要', 1)[0], '## 摘要' + text.split('## 摘要', 1)[1]
    tickets_head = re.findall(r'#(\d+)', head)
    tickets_body = re.findall(r'#(\d+)', body)
    if tickets_body:
        fail('- **FAIL** 正文 / 附录里还有票号：' + '、'.join('#' + t for t in tickets_body))
    else:
        line('- PASS 票号只在文件头元信息里（' + '、'.join('#' + t for t in tickets_head) + '）')
    for pat, why in ((r'spec\s*#\d+', 'spec #N'), (r'实跑\s*#\d+', '实跑 #N'), (r'PR\s*#\d+', 'PR #N')):
        hits = re.findall(pat, text)
        if hits:
            fail(f'- **FAIL** 仍含内部编号 `{why}`：' + '、'.join(hits))
    leak = []
    for name, body_text in (('摘要', abstract), ('结论 §8', concl)):
        leak += [f'{name}：{t}' for t in re.findall(r'ticket\d+\w*|t\d\d[a-z]?', body_text)]
    if leak:
        fail('- **FAIL** 内部工号飘进了摘要 / 结论：' + '、'.join(leak))
    else:
        line('- PASS 内部工号（ticketNN / t15b 之类）不进摘要与结论，只留在附录 B 索引里')

    adr_dir = os.path.join(ROOT, 'docs', 'adr')
    known = {f[:4] for f in os.listdir(adr_dir)} if os.path.isdir(adr_dir) else set()
    adrs = sorted(set(re.findall(r'ADR-(\d{4})', text)))
    dead = [a for a in adrs if a not in known]
    if dead:
        fail('- **FAIL** 引用了不存在的 ADR：' + '、'.join('ADR-' + a for a in dead))
    else:
        line('- PASS 全文引用的 ADR 都能对上 docs/adr：'
             + ('、'.join('ADR-' + a for a in adrs) if adrs else '（无）'))
    line()

    # ------------------------------------------------------------ 5  节引用 + 附录 B
    line('## 5 节引用与附录 B 索引')
    line()
    heads = {str(n) for n in nums} | {f'{a}.{b}' for a, b in h3_pairs}
    internal, external, unknown = 0, 0, []
    for m in re.finditer(r'§\s*([0-9]+(?:\.[0-9]+)?)', text):
        window = text[max(0, m.start() - 40):m.start()]
        if re.search(r'\.md|ADR-\d{4}', window):
            external += 1           # 指向别的文件（附录 B 的出处列、写作备注），不按 02 的标题判
            continue
        internal += 1
        if m.group(1) not in heads:
            unknown.append(m.group(1))
    if unknown:
        fail(f'- **FAIL** {len(set(unknown))} 个 §引用在 02 里对不上标题：'
             + '、'.join(f'§{u}' for u in sorted(set(unknown)))
             + f'（现有节号：{", ".join(sorted(heads))}）')
    else:
        line(f'- PASS {internal} 处本文件 §引用全部对得上标题'
             f'（另有 {external} 处指向其它文件的节，不计）')

    app = section(text, '附录 B')
    rows = [ln for ln in app.splitlines() if ln.startswith('|')]
    body_rows = [r for r in rows if not re.match(r'^\|[\s\-|]+\|$', r)][1:]  # 去掉表头
    tokens: list[str] = []
    for r in app.splitlines():
        for tok in re.findall(r'`([^`]+)`', r):
            if re.search(r'\.(md|m|py|json|mat|pdf)$', tok, re.I):
                tokens.append(tok)
    dead_paths, seen = [], set()
    for tok in tokens:
        if tok in seen:
            continue
        seen.add(tok)
        if resolve_path(tok) is None:
            dead_paths.append(tok)
    if dead_paths:
        fail(f'- **FAIL** 附录 B 有 {len(dead_paths)} 条路径不存在：' + '、'.join(dead_paths))
    else:
        line(f'- PASS 附录 B {len(body_rows)} 行索引给出的 {len(seen)} 条路径全部存在')
    line()

    # ------------------------------------------------------------ 结论
    line('## 结论')
    line()
    if fails:
        line('**FAIL**')
        print('FAIL ' + '；'.join(shorts)[:400])
        return 1
    digest = (f'PASS 结构 / 关键数值 {len(KEY_NUMBERS)} 项 / 红线 {len(FORBIDDEN)} 项（整组 {len(group)} 文件）'
              f' + 方向 1 项 / 内部编号 / 节引用 {internal} 处 / 附录 B {len(body_rows)} 行 {len(seen)} 路径 —— 全部对上')
    line('**PASS**')
    print(digest)
    return 0


if __name__ == '__main__':
    sys.exit(main())
