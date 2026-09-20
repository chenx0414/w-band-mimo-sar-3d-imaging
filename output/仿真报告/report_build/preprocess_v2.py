# -*- coding: utf-8 -*-
"""预处理《W 波段机载稀疏 MIMO-SAR 三维成像仿真报告》markdown，
   使其符合《北航毕业设计（论文）格式规定》后再交给 pandoc。

   1) 编号统一：图 X-Y -> 图X.Y，表 X-Y -> 表X.Y，公式 (X-Y) -> （X.Y）（模板用点）
   2) 标题层级上移一级（章 = H1，节 = H2），并写入 YAML title
   3) 移除独立分隔线 ---
   4) 抽取 \\tag{...} 公式编号并删除标记
   5) \\rm xxx -> \\mathrm{xxx}（pandoc 3.9 的 texmath 不再接受 \\rm）
   6) 图片清空 alt、固定宽度 14cm（版心宽 16cm）
   7) 给表题/图题加哨兵前缀，便于后处理精确定位
"""
import re
import io
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = os.path.join(ROOT, 'W 波段机载稀疏 MIMO-SAR 三维成像仿真报告.md')
OUT = os.path.join(HERE, 'report_v2.md')
TAGS_OUT = os.path.join(HERE, 'tags_v2.json')
TITLE = 'W 波段机载稀疏 MIMO-SAR 三维成像仿真报告'

text = io.open(SRC, encoding='utf-8').read().replace('\r\n', '\n')


# ---------------------------------------------------------------- 0) 摘要移入前置部分，正文章号 2..8 -> 1..7
def _renumber(text):
    text = re.sub(r'(?m)^(#{2,4}\s+)([2-8])(?=[\s.])',
                  lambda m: m.group(1) + str(int(m.group(2)) - 1), text)
    text = re.sub(r'第\s*([2-8])\s*章',
                  lambda m: '第 %d 章' % (int(m.group(1)) - 1), text)
    text = re.sub(r'图\s*([2-8])-([0-9]+)',
                  lambda m: '图%d-%s' % (int(m.group(1)) - 1, m.group(2)), text)
    text = re.sub(r'(?<!方案)(?<!方案 )表\s*([2-8])-([0-9]+)',
                  lambda m: '表%d-%s' % (int(m.group(1)) - 1, m.group(2)), text)
    text = re.sub(r'\(([2-8])-([0-9]+)\)',
                  lambda m: '(%d-%s)' % (int(m.group(1)) - 1, m.group(2)), text)
    text = re.sub(r'\\tag\{([2-8])-([0-9]+)\}',
                  lambda m: r'\tag{%d-%s}' % (int(m.group(1)) - 1, m.group(2)), text)

    def _sect(m):
        pre = text[max(0, m.start() - 3):m.start()]
        if pre.endswith('方案') or pre.endswith('方案 '):
            return m.group(0)
        return '§%d.%s' % (int(m.group(1)) - 1, m.group(2))

    text = re.sub(r'§\s*([2-8])\.([0-9]+)', _sect, text)
    return text


# 删除正文第 1 章“摘要”（内容已作为前置部分）
text = re.sub(r'(?ms)^##\s*1\s*摘要\b.*?(?=^##\s*2\s*引言)', '', text)
text = _renumber(text)

# ---------------------------------------------------------------- 0b) 仿真流程图：把 ASCII 代码块换成真正的流程图
try:
    import subprocess as _sp
    _sp.run([__import__('sys').executable, os.path.join(HERE, 'make_flowchart.py')], check=True)
except Exception as _e:
    print('flowchart gen skipped:', _e)
text = text.replace('图3-2', '图3-3').replace('图3-1', '图3-2')
_flow = ('![三维分维处理仿真流程](simulation_report/figs/00_仿真流程图.png)\n\n'
         '*图3.1  三维分维处理仿真流程*')
text = re.sub(r'(?ms)^```text\n.*?\n```[ \t]*\n', _flow + '\n', text, count=1)

# ---------------------------------------------------------------- 0) 直引号 -> 中文弯引号
# 每行内的成对 " " 转为 “ ”，避免 pandoc smart 把中文引号错误地都判成右引号
def _cn_quotes(line):
    return re.sub(r'"([^"]*)"', r'“\1”', line)

# ---------------------------------------------------------------- 1) 编号统一
# 公式 \tag{3-1} -> \tag{3.1}
text = re.sub(r'\\tag\{([0-9]+)-([0-9]+)\}', r'\\tag{\1.\2}', text)
# 图 4-1 / 图4-1 -> 图4.1
text = re.sub(r'图\s*([0-9]+)-([0-9]+)', r'图\1.\2', text)
# 表 2-1 / 表2-1 -> 表2.1
text = re.sub(r'表\s*([0-9]+)-([0-9]+)', r'表\1.\2', text)
# 复合表号 表6.4/6-3 -> 表6.4/6.3
text = re.sub(r'([0-9]+)\.([0-9]+)/([0-9]+)-([0-9]+)', r'\1.\2/\3.\4', text)
# 式 (3-1) -> 式（3.1）；其余 (X-Y) 亦为公式引用
text = re.sub(r'\(([0-9]+)-([0-9]+)\)', r'（\1.\2）', text)
text = re.sub(r'式\s+（', '式（', text)
text = re.sub(r'（([0-9]+\.[0-9]+)）\s+', r'（\1）', text)

text = '\n'.join(_cn_quotes(ln) for ln in text.split('\n'))

lines = text.split('\n')

# ---------------------------------------------------------------- 2) 标题层级 + 哨兵
out = []
for ln in lines:
    if ln.strip() == '---':
        continue
    # 表题：整行以 **表 X.Y ...** 开头（可能带尾注）
    m = re.match(r'^\*\*(表[0-9A-Z]+\.[0-9]+.*?)\*\*(.*)$', ln)
    if m:
        out.append('@@TABCAP@@' + m.group(1) + m.group(2))
        continue
    # 图题：整行斜体 *图 X.Y ...*（可能内含 **加粗** 片段）
    m = re.match(r'^\*(图.*)\*\s*$', ln)
    if m:
        cap = re.sub(r'^(图[0-9A-Z]+\.[0-9]+)\s+', r'\1  ', m.group(1))
        out.append('@@FIGCAP@@' + cap)
        continue
    # 标题：层级上移一级，编号与文字间空 2 个半角空格（模板规定）
    m = re.match(r'^(#{1,4})\s+(.*)$', ln)
    if m:
        lvl = max(1, len(m.group(1)) - 1)
        body = re.sub(r'^([0-9]+(?:\.[0-9]+)?)\s+', r'\1  ', m.group(2))
        out.append('#' * lvl + ' ' + body)
        continue
    else:
        out.append(ln)
text = '\n'.join(out)

# ---------------------------------------------------------------- 3) 公式编号抽取
TAG = re.compile(r'\\tag\{([^}]*)\}')
tags = TAG.findall(text)
text = TAG.sub('', text)

# ---------------------------------------------------------------- 4) \rm -> \mathrm
text = re.sub(r'\\rm\s+([A-Za-z]+)', r'\\mathrm{\1}', text)
assert '\\rm' not in text, 'still \\rm left'

# ---------------------------------------------------------------- 4b) LaTeX 规范化（提高 Word/WPS 兼容性）
# 负向细空白会让算子与括号重叠、错位
text = text.replace('\\!', '')
# 小型分数在部分渲染器里会过小/错位
text = text.replace('\\tfrac', '\\frac')
# \Big( \big[ 等固定尺寸定界符 -> \left...\right 自动伸缩

def _big(m):
    d = m.group(2)
    return ('\\left' if d in '([' else '\\right') + d


text = re.sub(r'\\(Big|big)([\(\)\[\]])', _big, text)
# 虚数单位 j 用正体（下标/自变量仍保持斜体：仅当 j 后紧跟 2 / \pi / \, 时改写）
text = re.sub(r'(?<![A-Za-z\\])j(?=2|\\pi|\\,)', r'\\mathrm{j}', text)
# 缩窄公式中过大的间距，避免长公式换行
text = text.replace('\\qquad', '\\quad')

# ---------------------------------------------------------------- 5) 图片
IMG = re.compile(r'!\[([^\]]*)\]\(([^)]+)\)(\{[^}]*\})?')
text = IMG.sub(lambda m: '![](%s){width=14cm}' % m.group(2), text)
assert '](' not in text or text.count('![](') == text.count('{width=14cm}')

header = '---\ntitle: "%s"\n---\n\n' % TITLE
io.open(OUT, 'w', encoding='utf-8', newline='\n').write(header + text)
json.dump(tags, io.open(TAGS_OUT, 'w', encoding='utf-8'), ensure_ascii=False)
print('title:', TITLE)
print('tags:', len(tags), tags[:3], '...', tags[-2:])
print('wrote', OUT)
