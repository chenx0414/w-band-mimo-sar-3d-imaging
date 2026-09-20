# -*- coding: utf-8 -*-
"""预处理 markdown：
   1) 剥离原 YAML，把正文一级标题提升为 YAML title（这样不进目录）
   2) 标题层级上移一级（章 = H1，节 = H2）
   3) 移除独立分隔线 ---
   4) 抽取 \\tag{...} 公式编号并删除标记
   5) \\rm xxx -> \\mathrm{xxx}（pandoc 3.9 的 texmath 不再接受 \\rm）
   6) 图片清空 alt、固定宽度 15cm
   7) 给表题/图题/结束语加哨兵前缀，便于后处理精确定位
"""
import re, io, json

SRC = 'w三维成像_仿真报告_正式版.md'
OUT = 'report_build/report.md'

text = io.open(SRC, encoding='utf-8').read()

# 1) 剥离 YAML frontmatter
if text.startswith('---'):
    end = text.find('\n---', 3)
    text = text[end + 4:]

lines = text.split('\n')

# 2) 取出正文一级标题作为 title；标题层级上移；加哨兵
title = None
out = []
for ln in lines:
    if title is None and ln.startswith('# '):
        title = ln[2:].strip()
        continue
    if ln.strip() == '---':
        continue
    # 表题：整行以 **表 ...** 开头
    m = re.match(r'^\*\*(表\s+[\dA-Z]+[-–]\d+.*?)\*\*(.*)$', ln)
    if m:
        out.append('@@TABCAP@@' + m.group(1) + m.group(2))
        continue
    # 图题：整行斜体 *图 ...*
    m = re.match(r'^\*(图\s+.*)\*\s*$', ln)
    if m:
        out.append('@@FIGCAP@@' + m.group(1))
        continue
    # 结束语
    m = re.match(r'^\*（报告完）\*\s*$', ln)
    if m:
        out.append('@@CENTER@@（报告完）')
        continue
    if ln.startswith('#### '):
        out.append('### ' + ln[5:])
    elif ln.startswith('### '):
        out.append('## ' + ln[4:])
    elif ln.startswith('## '):
        out.append('# ' + ln[3:])
    else:
        out.append(ln)
assert title, 'title not found'
text = '\n'.join(out)

# 3) 抽取 \tag{...} 公式编号（按出现顺序），并从正文中删去
TAG = re.compile(r'\\tag\{([^}]*)\}')
tags = TAG.findall(text)
text = TAG.sub('', text)

# 4) \rm xxx -> \mathrm{xxx}
text = re.sub(r'\\rm\s+([A-Za-z]+)', r'\\mathrm{\1}', text)
assert '\\rm' not in text, 'still \\rm left'

# 5) 图片：清空 alt（图题另起一段），固定宽度 15cm
IMG = re.compile(r'!\[([^\]]*)\]\(([^)]+)\)')
text = IMG.sub(lambda m: '![](%s){width=15cm}' % m.group(2), text)

header = '---\ntitle: "%s"\n---\n\n' % title
io.open(OUT, 'w', encoding='utf-8', newline='\n').write(header + text)
json.dump(tags, io.open('report_build/tags.json', 'w', encoding='utf-8'), ensure_ascii=False)
print('title:', title)
print('tags:', len(tags), tags[:3], '...', tags[-2:])
