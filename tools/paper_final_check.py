#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""投稿前通稿的机器核对（#28）。

检查项：
  1) 终稿结构：节号 / 图号 / 表号 / 图件存在性；
  2) 图件溯源：终稿图 = 声明源图的逐字节副本（生成图除外）；
  3) 关键数值在终稿中出现；
  4) 三条硬约束 / R1-R3 分层口径仍在；
  5) 终稿不再出现内部 ADR / ticket / 实跑编号；
  6) 字符、图、表计数。

运行：python tools/paper_final_check.py
输出：屏幕报告 + output/论文/通稿核对_机器报告.md
"""
from __future__ import annotations

import hashlib
import io
import os
import sys
import re
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PAPER = os.path.join(ROOT, 'output', '论文')
FINAL = os.path.join(PAPER, '终稿.md')

FIG_SOURCES = {
    1: os.path.join(PAPER, 'figs', 'fig1_三维观测几何.png'),  # AMCS 重绘（#28）
    2: os.path.join(ROOT, 'output', 'simulation_output_matlab_v4', 't15e_信号链.png'),
    3: os.path.join(ROOT, 'output', 'simulation_output_matlab_v4', 't15b_扫W.png'),
    4: os.path.join(ROOT, 'output', 'simulation_output_matlab_v4', 't15b_耦合项.png'),
    5: os.path.join(PAPER, 'figs', 'fig8_门限曲线.png'),  # 由 tools/paper_figs_t26.py 生成
    6: os.path.join(ROOT, 'output', 'simulation_output_matlab_v4', 't18_γdot扫描.png'),
    7: os.path.join(ROOT, 'output', 'simulation_output_matlab_v4', 't22_细图退化.png'),
    8: os.path.join(ROOT, 'output', '指标分配', '指标分配曲线族.png'),
    9: os.path.join(ROOT, 'output', 'simulation_output_matlab_v4', 't17_算力拆分.png'),
}

GENERATED = {
    1: 'tools/paper_fig1_amcs.py',
    5: 'tools/paper_figs_t26.py',
}

KEY_NUMBERS = [
    '93.6', '3.2029', '150', '800', '5\\ \\mathrm{\\mu s}', '200\\ \\mathrm{MS/s}',
    '5000', '41.67', '66\\ \\mathrm{kHz}', '2750', '363.64', '528.97', '12.70',
    '15.625', '15.15', '3.1\\%', '33855', '34913', '4997', '1.4975', '25\\ \\mathrm{mm}',
    '11.5\\ \\mathrm{mm}', '4.001', '4.00', '96.0', '132\\times', '3.709', '1.141',
    '0.57\\pi', '257', '128', '263', '0.3635W', '737', '0.49\\%',
    '-1.9\\%\\sim+2.8\\%', '-3.8\\%\\sim-0.1\\%',
    '1/16', '1.00', '1.414', '1.659', '0.13\\ \\mathrm{dB}', '7.6917', '7.681',
    '0.14\\%', '2.2\\times10^{-5}', '0.3927', '0.200', '0.801', '0.400',
    '+7.9\\%', '-0.82\\ \\mathrm{dB}', '0.927', '+103\\%', '+1.7\\%', '0.544\\pi',
    '0.268\\pi', '1.913\\pi', '16\\!-\\!24\\times', '1.5\\pi', '2.5\\pi',
    '2.578\\times10^{-3}', '1.0004\\times10^{-3}', '7.7\\times10^{-4}',
    '0.080', '1.04', '2.08', '79\\times', '394\\times', '3020\\times', '606\\times',
    '3012\\times', '604\\times', '62\\ \\mathrm{rad}', '309\\ \\mathrm{rad}', '2.996',
    '0.00765', '77.6', '196', '0.100', '0.0025', '0.05', '0.3', '0.03',
    '0.0056', '1.36', '0.737', '2.4', '609', '2051', '315\\times', '316\\times', '0.00275',
    '17\\ \\mathrm{bit}', '1.07\\times10^{-5}', '0.00202', '5.483\\times10^{-5}',
    '1.097\\times10^{-4}', '5.376\\times10^{-4}', '4.9\\times', '0.0393',
    '0.0016', '0.0071', '0.0038', '0.1965', '0.1992', '2\\times10^{-7}', '0.106', '98.6', '1960.6', '4.93',
    '1964.5', '52.6', '149.1', '7.45', '58.5', '0.71', '0.94', '0.99',
    '0.5', '7.5', '12.6', '6.28', '5370', '41.7', '9.36\\times10^8',
    '2.81\\times10^9', '1.51\\times10^{13}', '1.17\\times10^{11}', '1.85\\times10^4',
    '4481', '0.83\\times', '5.2', '28', '21',
]

HARD_CONSTRAINTS = [
    '「机上」不可省',
    '不写「分辨率更高 / 算法更优」',
    '不写「免补偿」',
    '机上那一步',
    '等积线',
    '时变仍须补偿',
]

TIER_TEXT = ['R1', 'R2', 'R3', '表 1', 'π/8', 'π/2', '2π', '3π']


def md5(path: str) -> str:
    h = hashlib.md5()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    text = io.open(FINAL, encoding='utf-8').read()
    main_text = text.split('## 附录 A')[0]
    app_text = text.split('## 附录 A')[1].split('## 参考文献')[0] if '## 附录 A' in text else ''
    report: list[str] = []
    ok = True

    def line(s: str = '') -> None:
        report.append(s)
        print(s)

    line('# 通稿核对 · 机器报告')
    line()
    line('> 由 `tools/paper_final_check.py` 生成；人工判读见 `通稿核对.md`。')
    line()

    # 1. structure
    h2 = re.findall(r'^## (.+)$', text, re.M)
    h3 = re.findall(r'^### ([0-9A-Z]+\.[0-9]+.*)$', text, re.M)
    line('## 1 结构')
    line()
    line('- 二级标题：' + ' / '.join(h2))
    line('- 三级标题数：%d' % len(h3))
    figs = [(int(m.group(1)), m.group(2)) for m in re.finditer(r'^!\[图 (\d+)\]\(([^)]+)\)', text, re.M)]
    fig_nums = [n for n, _ in figs]
    line('- 图：#%s（共 %d 幅）' % (','.join(map(str, fig_nums)), len(fig_nums)))
    tables = re.findall(r'^\*\*表 ([0-9A-Z-]+)', main_text, re.M)
    line('- 正文表：#%s（共 %d 张）' % (','.join(tables), len(tables)))
    if fig_nums != list(range(1, len(fig_nums) + 1)):
        ok = False
        line('- **FAIL** 图号不是从 1 连续递增')
    else:
        line('- PASS 图号从 1 连续递增')
    line()

    # 2. figure provenance
    line('## 2 图件溯源')
    line()
    line('| 终稿图 | 终稿文件 | 源文件 | 结果 |')
    line('|---|---|---|---|')
    for n, path in figs:
        src = FIG_SOURCES.get(n)
        if not src:
            ok = False
            line('| %d | %s | （未登记） | **FAIL** |' % (n, path))
            continue
        fp = os.path.join(PAPER, path)
        if not os.path.exists(fp):
            ok = False
            line('| %d | %s | %s | **FAIL 缺失** |' % (n, path, src))
            continue
        if not os.path.exists(src):
            ok = False
            line('| %d | %s | %s | **FAIL 源缺失** |' % (n, path, src))
            continue
        same = md5(fp) == md5(src)
        if n in GENERATED:
            script = os.path.join(ROOT, GENERATED[n])
            good = os.path.exists(script)
            line('| %d | %s | 生成脚本（%s） | %s |' % (n, path, GENERATED[n], 'PASS' if good else '**FAIL 脚本缺失**'))
            if not good:
                ok = False
        else:
            # 报告是入库文件：路径一律用 `/`，否则 Windows 跑一次、macOS 跑一次就会来回抖
            src_rel = os.path.relpath(src, ROOT).replace("\\", "/")
            line('| %d | %s | %s | %s |' % (n, path, src_rel, 'PASS' if same else '**FAIL 非副本**'))
            if not same:
                ok = False
    line()

    # 3. key numbers
    line('## 3 关键数值')
    line()
    missing = [k for k in KEY_NUMBERS if k not in text]
    if missing:
        ok = False
        line('- **FAIL** 终稿缺以下关键数值：' + '；'.join(missing))
    else:
        line('- PASS 全部 %d 个关键数值均在终稿中出现。' % len(KEY_NUMBERS))
    line()

    # 4. constraints / tiers
    line('## 4 硬约束与分层口径')
    line()
    for s in HARD_CONSTRAINTS:
        hit = s in text
        if not hit:
            ok = False
        line('- %s `%s`' % ('PASS' if hit else '**FAIL**', s))
    for s in TIER_TEXT:
        if s not in text:
            ok = False
            line('- **FAIL** 缺分层口径标记 `%s`' % s)

    def context_ok(needle, allowed, radius=40):
        bad = []
        for m in re.finditer(re.escape(needle), text):
            ctx = text[max(0, m.start() - radius):m.end() + radius]
            if not any(a in ctx for a in allowed):
                bad.append(ctx.replace('\n', ' '))
        return bad

    checks = [
        ('分辨率更高', ['不写', '红线', '全文无', '违例']),
        ('算法更优', ['不写', '全文无']),
        ('可直接求和', ['是否', '不成立', '无「', '假设']),
        ('缩短了全链相干长度', ['违例', '无一写成', '不是']),
        ('免补偿', ['不成立', '门限', '比保守', '不写', '仍须', '真值', '已判', '假设', '所需']),
    ]
    for needle, allowed in checks:
        bad = context_ok(needle, allowed)
        if bad:
            ok = False
            line('- **FAIL** `%s` 有 %d 处语境不在允许范围：%s' % (needle, len(bad), bad[0][:80]))
        else:
            line('- PASS `%s` 的语境均为「禁止 / 已判不成立 / 门限」' % needle)
    line()

    # 5. no internal refs
    line('## 5 内部引用清理')
    line()
    bad = []
    for pat in [r'ADR-00\d\d', r'ticket\s*#\d+', r'实跑\s*#\d+', r'spec\s*#\d+']:
        bad += re.findall(pat, text)
    if bad:
        ok = False
        line('- **FAIL** 终稿仍含内部引用：' + '；'.join(sorted(set(bad))))
    else:
        line('- PASS 终稿无 ADR / ticket / 实跑编号。')
    line()

    # 6. counts
    cjk_main = len(re.findall(r'[\u4e00-\u9fff]', main_text))
    cjk_app = len(re.findall(r'[\u4e00-\u9fff]', app_text))
    line('## 6 计数')
    line()
    line('- 正文汉字 %d，附录 A 汉字 %d' % (cjk_main, cjk_app))
    line('- 正文图 %d 幅，正文表 %d 张' % (len(fig_nums), len(tables)))
    line()

    # 7. cross refs (basic)
    line('## 7 交叉引用')
    line()
    heads = set()
    for m in re.finditer(r'^## ([0-9]+)(?:\s|$)', text, re.M):
        heads.add(m.group(1))
    for m in re.finditer(r'^### ([0-9]+)\.([0-9]+)', text, re.M):
        heads.add(m.group(1) + '.' + m.group(2))
    refs = set(re.findall(r'§\s*([0-9]+(?:\.[0-9]+)?)', text))
    unknown = sorted(r for r in refs if r not in heads and r not in {'0'})
    if unknown:
        line('- 需人工确认的节引用：' + '、'.join(unknown))
    else:
        line('- PASS 全部节引用均能对上三级标题。')
    line()
    line('## 结论')
    line()
    line('**PASS**' if ok else '**FAIL**')
    line()

    io.open(os.path.join(PAPER, '通稿核对_机器报告.md'), 'w', encoding='utf-8').write('\n'.join(report))
    print('written', os.path.join(PAPER, '通稿核对_机器报告.md'))
    verdict = [l for l in report if l.strip().startswith(('**PASS**', '**FAIL**'))]
    print(verdict[-1] if verdict else '')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
