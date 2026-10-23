#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把分节稿合并的终稿 Markdown 编译成《遥测遥控》形态的投稿 PDF。

与 `paper_paginate.py` 的分工：
  - `paper_paginate.py` 只量页数（reportlab，公式是近似渲染，**不是投稿件**）；
  - 本脚本产出**真投稿件**：真数学（XeLaTeX + amsmath）、三线表、双栏流、
    跨栏图/表、页眉页脚、GB/T 7714 参考文献。

运行：python tools/paper_build_tex.py [--keep]
输入：output/论文/终稿.md
输出：output/论文/build/终稿.tex、output/论文/投稿版.pdf
"""
from __future__ import annotations

import io
import os
import re
import shutil
import subprocess
import sys
from dataclasses import dataclass

from PIL import Image as PILImage

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PAPER = os.path.join(ROOT, 'output', '论文')
BUILD = os.path.join(PAPER, 'build')
SRC = os.path.join(PAPER, '终稿.md')
TEX = os.path.join(BUILD, '终稿.tex')
PDF_OUT = os.path.join(PAPER, '投稿版.pdf')

MIKTEX_BIN = r'C:\Users\13427\AppData\Local\Programs\MiKTeX\miktex\bin\x64'


def find_xelatex() -> tuple[str, str]:
    """定位 xelatex，返回 (可执行文件, 其所在目录)。

    先认 PATH（macOS 的 MacTeX/TinyTeX、Linux 的 TeX Live 都走这条），
    再退回 Windows 上的 MiKTeX 安装目录；两处都没有才报错。
    """
    exe = shutil.which('xelatex')
    if exe:
        return exe, os.path.dirname(exe)
    win = os.path.join(MIKTEX_BIN, 'xelatex.exe')
    if os.path.exists(win):
        return win, MIKTEX_BIN
    raise SystemExit('未找到 xelatex：装一个 TeX 发行版（macOS: MacTeX / TinyTeX；'
                     'Windows: MiKTeX），或把它的 bin 目录加进 PATH')

# ---------------------------------------------------------------- 行内转换

GREEK = set('αβγδεζηθικλμνξπρστυφχψωΓΔΘΛΞΠΣΦΨΩ')

# 明确当标识符（等宽）排的，不当公式
TEXT_IDENT = {
    'case_id', 'corr', 'float', 'int', 'bool', 'Lx',
}
# 明确当公式排的短串（否则会被当成标识符）
MATH_FORCE = {
    'W', 'Q', 'x/y/z', 'G/P=5370', 'Lx', '0.99',
}

UNIT_RE = re.compile(r'^[−\-+]?\d+(?:\.\d+)?\s*(?:dB|Hz|kHz|MHz|GHz|m|mm|cm|s|ms|us|rad|°|%)$')
IDENT_RE = re.compile(r'^[A-Za-z][A-Za-z0-9_]*$')
NUM_RE = re.compile(r'^[−\-+]?\d+(?:\.\d+)?$')
UNIT_MAP = {'°': r'^\circ', '%': r'\%', 'us': r'\mu s'}


def _unit_math(s: str) -> str:
    m = re.match(r'^([−\-+]?\d+(?:\.\d+)?)\s*(.*)$', s)
    num, unit = m.group(1), m.group(2)
    num = num.replace('−', '-')
    unit = UNIT_MAP.get(unit, r'\mathrm{%s}' % unit)
    return '$%s\\ %s$' % (num, unit) if unit else '$%s$' % num


CJK_RE = re.compile(r'[\u4e00-\u9fff]')
CJK_RUN = re.compile(r'[\u4e00-\u9fff]+')

# Unicode 数学符号 → LaTeX 命令（让数学走数学字体，不靠正文字体兑字形）
UNI_MATH = {
    'λ': r'\lambda', 'π': r'\pi', 'Δ': r'\Delta', 'φ': r'\varphi',
    'γ': r'\gamma', 'ε': r'\varepsilon', 'δ': r'\delta', 'β': r'\beta',
    'σ': r'\sigma', 'τ': r'\tau', 'ω': r'\omega', 'α': r'\alpha',
    'μ': r'\mu', 'θ': r'\theta', 'ρ': r'\rho', 'η': r'\eta', 'ξ': r'\xi',
    'Λ': r'\Lambda', 'Σ': r'\Sigma', 'Φ': r'\Phi', 'Ω': r'\Omega',
    '×': r'\times', '≈': r'\approx', '≤': r'\le', '≥': r'\ge',
    '±': r'\pm', '≪': r'\ll', '≫': r'\gg', '≳': r'\gtrsim',
    '≲': r'\lesssim', '−': '-', '°': r'^\circ', '→': r'\to',
    '∞': r'\infty', '√': r'\surd', '·': r'\cdot', '∝': r'\propto',
    '≠': r'\ne', '⇒': r'\Rightarrow', '⟹': r'\Longrightarrow',
    '∥': r'\parallel', '⊥': r'\perp', '∑': r'\sum', '∫': r'\int',
    '∂': r'\partial', '∈': r'\in', '≈': r'\approx', '∼': r'\sim',
    '⁻': r'^{-}', '¹': r'^{1}', '²': r'^{2}', '³': r'^{3}',
    'γ̇': r'\dot\gamma', '≃': r'\simeq', '≡': r'\equiv',
}


def uni_math(s: str) -> str:
    """数学段内的 Unicode 符号换成 LaTeX 命令；长键优先；命令后补 {} 防吮字。"""
    for k in sorted(UNI_MATH, key=len, reverse=True):
        v = UNI_MATH[k]
        if re.search(r'[a-zA-Z]$', v):
            v = v + '{}'
        s = s.replace(k, v)
    return s


def sanitize_math(s: str) -> str:
    """数学段内的裸 % # & 必须转义，否则会被当成注释/对齐符。"""
    s = re.sub(r'(?<!\\)%', r'\\%', s)
    s = re.sub(r'(?<!\\)#', r'\\#', s)
    s = re.sub(r'(?<!\\)&', r'\\&', s)
    return s


def fix_math(s: str) -> str:
    r"""\mathrm/\rm 包住中文时把 CJK 段拆成 \text（xeCJK 不允许 CJK 进 \mathrm）。"""
    def _split(inner: str, cmd: str) -> str:
        parts, buf, cur = [], '', None
        for ch in inner:
            is_cjk = bool(CJK_RE.match(ch))
            if cur is None:
                cur = is_cjk
            if is_cjk != cur:
                parts.append((cur, buf))
                buf, cur = '', is_cjk
            buf += ch
        if buf:
            parts.append((cur, buf))
        return ''.join((r'\text{%s}' % t) if c else (r'\%s{%s}' % (cmd, t))
                       for c, t in parts)

    def rep(m):
        inner = m.group(2)
        if not CJK_RE.search(inner):
            return m.group(0)
        return _split(inner, m.group(1))

    return re.sub(r'\\(mathrm|rm|mathbf)\{([^{}]*)\}', rep, s)


def cjk_in_math(s: str) -> str:
    """把数学里剩下的裸中文搬进 \\text{}（已在 \\text{} 内的不动）。"""
    tokens = re.split(r'(\\text\{[^{}]*\})', s)
    out = []
    for t in tokens:
        if t.startswith(r'\text{'):
            out.append(t)
        else:
            out.append(CJK_RUN.sub(lambda m: r'\text{%s}' % m.group(0), t))
    return ''.join(out)


def classify_span(s: str) -> str:
    """判断反引号 span 是 'math' 还是 'text'。"""
    if s in MATH_FORCE:
        return 'math'
    if s in TEXT_IDENT:
        return 'text'
    if re.search(r'\\', s):               # 含任意 LaTeX 命令 / 转义
        return 'math'
    if re.search(r'[α-ωΑ-Ω]', s):            # 含希腊字母
        return 'math'
    if re.search(r'[_^]', s):                # 含上下标
        # 但长标识符（case id / 文件名）判文本
        if IDENT_RE.match(s) and len(s) >= 6 and (s.count('_') >= 1):
            return 'text'
        return 'math'
    if any(ch in s for ch in '=<>≈≤≥×±≪≫≳≲≃≡'):
        return 'math'
    if UNIT_RE.match(s) or NUM_RE.match(s):
        return 'math'
    if re.search(r'[一-鿿]', s) or '/' in s:   # 含中文或路径
        return 'text'
    if IDENT_RE.match(s) and len(s) >= 4:     # 长单词标识符
        return 'text'
    if len(s) <= 2:                           # 单字母符号
        return 'math'
    return 'text'


def span_to_tex(s: str) -> str:
    if s in ('✓', '☑'):
        return r'$\checkmark$'
    if s in ('✗', '✘'):
        return r'$\times$'
    if s in ('☐', '□', '☒'):
        return r'$\square$'
    if classify_span(s) == 'math':
        if UNIT_RE.match(s) and not re.search(r'\\', s):
            return _unit_math(s)
        return prep_math('$%s$' % s)
    return r'\texttt{%s}' % s.replace('_', r'\_').replace('%', r'\%')


def prep_math(s: str) -> str:
    s = re.sub(r'([A-Za-z])\u0307', r'\\dot{\1}', s)
    s = s.replace('\u0307', '')
    return sanitize_math(cjk_in_math(fix_math(uni_math(s))))


ESCAPES = [('\\', r'\textbackslash{}'), ('%', r'\%'), ('&', r'\&'),
           ('#', r'\#'), ('_', r'\_'), ('^', r'\^{}'), ('~', r'\textasciitilde{}')]


def escape_text(s: str) -> str:
    for a, b in ESCAPES:
        s = s.replace(a, b)
    s = s.replace('⚠️', r'\textbf{注意}\quad').replace('⚠', r'\textbf{注意}\quad')
    s = s.replace('✓', r'$\checkmark$').replace('✗', r'$\times$')
    s = s.replace('☐', r'$\square$').replace('□', r'$\square$')
    return s


TOKEN_RE = re.compile(r'(\$[^$]*\$|`[^`]*`)')


def inline(text: str) -> str:
    """行内 Markdown → LaTeX。数学原样保留，反引号按 classify 分流。"""
    out = []
    for part in TOKEN_RE.split(text):
        if not part:
            continue
        if part.startswith('$') and part.endswith('$') and len(part) > 1:
            out.append(prep_math(part))
        elif part.startswith('`') and part.endswith('`') and len(part) > 1:
            out.append(span_to_tex(part[1:-1]))
        else:
            out.append(escape_text(part))
    s = ''.join(out)
    s = re.sub(r'\*\*(.+?)\*\*', r'\\textbf{\1}', s, flags=re.S)
    s = re.sub(r'(?<!\*)\*(?!\*)(.+?)(?<!\*)\*(?!\*)', r'\\emph{\1}', s)
    return s


# ---------------------------------------------------------------- 表格

def split_row(t: str) -> list[str]:
    """按 | 拆表格行，但 $...$ 与 `...` 内部的 | 不拆。"""
    cells, buf = [], ''
    in_math = in_code = False
    k = 0
    while k < len(t):
        ch = t[k]
        if ch == '\\' and in_math and k + 1 < len(t):
            buf += t[k:k + 2]
            k += 2
            continue
        if ch == '$':
            in_math = not in_math
        elif ch == '`' and not in_math:
            in_code = not in_code
        if ch == '|' and not in_math and not in_code:
            cells.append(buf)
            buf = ''
        else:
            buf += ch
        k += 1
    cells.append(buf)
    if cells and not cells[0].strip():
        cells = cells[1:]
    if cells and not cells[-1].strip():
        cells = cells[:-1]
    return [c.strip() for c in cells]


def parse_pipe(lines: list[str]) -> list[list[str]]:
    rows = []
    for ln in lines:
        t = ln.strip()
        if re.match(r'^\|[\s:\-|]+\|$', t):
            continue
        rows.append(split_row(t))
    ncol = max(len(r) for r in rows)
    return [r + [''] * (ncol - len(r)) for r in rows]


def _weight(s: str) -> float:
    w = 0.0
    for ch in s:
        w += 2.0 if re.match(r'[\u4e00-\u9fff\u3000-\u303f\uff00-\uffef]', ch) else 1.0
    return w


def build_table(rows: list[list[str]], caption: str, note: str) -> str:
    ncol = len(rows[0])
    # 末尾全空列（手填空欄）不挤占横向宽度；这类表固定在栏内，以便随文流排
    empty_cols = sum(1 for c in range(ncol)
                     if all(not r[c].strip() for r in rows[1:]))
    full = ncol >= 5 and empty_cols == 0
    # 按内容长度分配列宽（tabularx 的 X 权重之和须等于列数）
    weights = []
    for c in range(ncol):
        hdr = _weight(rows[0][c])
        data = [_weight(r[c]) for r in rows[1:] if r[c].strip()]
        weights.append(max(3.0, hdr, (sum(data) / len(data)) if data else 0.0))
    total = sum(weights)
    weights = [max(0.45, w * ncol / total) for w in weights]
    scale = ncol / sum(weights)
    tags = []
    for k, w in enumerate(weights):
        w *= scale
        align = r'\raggedright' if k == 0 else r'\centering'
        tags.append(r'>{\hsize=%.2f\hsize%s\arraybackslash}X' % (w, align))
    cols = ''.join(tags)
    body = []
    for k, r in enumerate(rows):
        body.append(' & '.join(inline(c) for c in r) + r' \\')
        if k == 0:
            body.append(r'\midrule')
    env = 'table*' if full else 'table'
    width = r'\textwidth' if full else r'\columnwidth'
    lines = [
        r'\begin{%s}[tbp]' % env,
        r'\centering',
        r'\begin{minipage}{%s}' % width,
        r'\zihao{-6}\setlength{\tabcolsep}{2.5pt}',
    ]
    if caption:
        lines.append(r'\captionof{table}{%s}' % inline(caption))
    lines += [r'\begin{tabularx}{\linewidth}{%s}' % cols, r'\toprule']
    lines += body
    lines += [r'\bottomrule', r'\end{tabularx}']
    if note:
        lines.append(r'\par\vspace{1pt}{\zihao{-6}%s}' % inline(note))
    lines += [r'\end{minipage}', r'\end{%s}' % env]
    return '\n'.join(lines)


# ---------------------------------------------------------------- 图

def build_figure(path: str, caption: str) -> str:
    full_path = os.path.join(PAPER, path)
    w, h = PILImage.open(full_path).size
    ar = w / h
    star = ar >= 2.0
    env = 'figure*' if star else 'figure'
    width = r'\textwidth' if star else r'\columnwidth'
    return '\n'.join([
        r'\begin{%s}[tbp]' % env,
        r'\centering',
        r'\includegraphics[width=%s]{%s}' % (width, path),
        r'\caption{%s}' % inline(caption),
        r'\end{%s}' % env,
    ])


# ---------------------------------------------------------------- 参考文献

def build_bib(entries: list[str]) -> str:
    out = [
           r'{\zihao{-6}\setlength{\bibindent}{1.8em}\setlength{\itemsep}{1pt}',
           r'\begin{thebibliography}{99}']
    for e in entries:
        m = re.match(r'^\[(\d+)\]\s*(.*)$', e.strip())
        if not m:
            continue
        out.append(r'\bibitem{%s}%s' % (m.group(1), inline(m.group(2))))
    out.append(r'\end{thebibliography}}')
    return '\n'.join(out)


# ---------------------------------------------------------------- 主体

CAP_TABLE = re.compile(r'^\*\*表\s*(\d+)([^*]*)\*\*\s*(.*)$')
CAP_FIG = re.compile(r'^\*\*图\s*(\d+)\*\*\s*(.*)$')
HEAD = re.compile(r'^(#{2,4})\s+(.*)$')


@dataclass
class Doc:
    title: str
    authors: str
    abstract: str
    keywords: str
    clc: str
    body: str


def convert(lines: list[str], start: int, end: int) -> str:
    out: list[str] = []
    i = start
    while i < end:
        raw = lines[i]
        s = raw.strip()
        if not s:
            i += 1
            continue
        if s == '---':
            i += 1
            continue

        # 标题
        m = HEAD.match(s)
        if m:
            level = len(m.group(1))
            title = m.group(2).strip()
            if title.startswith('附录'):
                title = re.sub(r'^附录\s*[A-Z]\s*', '', title)
                out.append(r'\appendix')
                out.append(r'\setcounter{section}{0}')
                out.append(r'\section*{附录~A\quad %s}' % inline(title))
                out.append(r'\addtocounter{section}{1}')
            else:
                title = re.sub(r'^\d+(\.\d+)*\s*', '', title)
                title = re.sub(r'^[A-Z]\.\d+\s*', '', title)
                out.append(r'\section{%s}' % inline(title) if level == 2
                           else r'\subsection{%s}' % inline(title) if level == 3
                           else r'\subsubsection{%s}' % inline(title))
            i += 1
            continue

        # 图片块
        m = re.match(r'^!\[[^\]]*\]\(([^)]+)\)$', s)
        if m:
            path = m.group(1)
            cap = ''
            j = i + 1
            while j < end and not lines[j].strip():
                j += 1
            if j < end:
                mc = CAP_FIG.match(lines[j].strip())
                if mc:
                    cap = mc.group(2)
                    i = j
            out.append(build_figure(path, cap))
            i += 1
            continue

        # 表格块：题注在前，表体在后，可选脚注
        mc = CAP_TABLE.match(s)
        if mc:
            mid = mc.group(2).strip()
            tail = mc.group(3).strip()
            caption = mid if mid else tail
            note = tail if mid else ''
            j = i + 1
            while j < end and not lines[j].strip():
                j += 1
            if j < end and lines[j].strip().startswith('|'):
                k = j
                block = []
                while k < end and lines[k].strip().startswith('|'):
                    block.append(lines[k])
                    k += 1
                rows = parse_pipe(block)
                # 紧跟的表注
                m2 = k
                while m2 < end and not lines[m2].strip():
                    m2 += 1
                if m2 < end and re.match(r'^>\s*表注', lines[m2].strip()):
                    extra = re.sub(r'^>\s*表注[：:]\s*', '', lines[m2].strip())
                    note = (note + '　' if note else '') + extra
                    k = m2 + 1
                out.append(build_table(rows, caption, note))
                i = k
                continue
            out.append(r'\par{\zihao{-5}\textbf{%s}}\par' % inline(caption))
            i += 1
            continue

        # 无编号表（§0.1 等栏内小表）
        if s.startswith('|'):
            block = []
            while i < end and lines[i].strip().startswith('|'):
                block.append(lines[i])
                i += 1
            rows = parse_pipe(block)
            m2 = i
            while m2 < end and not lines[m2].strip():
                m2 += 1
            note = ''
            if m2 < end and re.match(r'^>\s*表注', lines[m2].strip()):
                note = re.sub(r'^>\s*表注[：:]\s*', '', lines[m2].strip())
                i = m2 + 1
            out.append(build_table(rows, '', note))
            continue

        # 显示公式
        if s == '$$':
            j = i + 1
            block = []
            while j < end and lines[j].strip() != '$$':
                block.append(lines[j].strip())
                j += 1
            body = prep_math('\n'.join(block))
            env = 'equation' if r'\tag' in body else 'equation*'
            out.append('\\begin{%s}\n%s\n\\end{%s}' % (env, body, env))
            i = j + 1
            continue

        # 引文（口径注 / 表注）
        if s.startswith('> '):
            block = []
            while i < end and lines[i].strip().startswith('> '):
                block.append(lines[i].strip()[2:])
                i += 1
            out.append(r'\begin{notebox}%s\end{notebox}' % inline(' '.join(block)))
            continue

        # 列表
        if re.match(r'^\d+\.\s+', s):
            block = []
            while i < end and re.match(r'^\d+\.\s+', lines[i].strip()):
                block.append(re.sub(r'^\d+\.\s+', '', lines[i].strip()))
                i += 1
            out.append(r'\begin{enumerate}[leftmargin=1.6em,itemsep=1pt,topsep=2pt]')
            for b in block:
                out.append(r'\item %s' % inline(b))
            out.append(r'\end{enumerate}')
            continue
        if re.match(r'^[-*]\s+', s):
            block = []
            while i < end and re.match(r'^[-*]\s+', lines[i].strip()):
                block.append(re.sub(r'^[-*]\s+', '', lines[i].strip()))
                i += 1
            out.append(r'\begin{itemize}[leftmargin=1.4em,itemsep=1pt,topsep=2pt]')
            for b in block:
                out.append(r'\item %s' % inline(b))
            out.append(r'\end{itemize}')
            continue

        # 段
        para = [s]
        i += 1
        while i < end:
            nxt = lines[i].strip()
            if not nxt or nxt == '$$' or nxt.startswith('|') or nxt.startswith('#') \
               or nxt.startswith('![') or nxt.startswith('> ') or nxt == '---' \
               or re.match(r'^\d+\.\s+', nxt) or re.match(r'^[-*]\s+', nxt) \
               or CAP_TABLE.match(nxt):
                break
            para.append(nxt)
            i += 1
        out.append(inline(' '.join(para)) + '\n')
    return '\n'.join(out)


# ---------------------------------------------------------------- 组装

PREAMBLE = r'''
\documentclass[UTF8,twocolumn,fontset=windows]{ctexart}
\usepackage[a4paper,top=19mm,bottom=17mm,left=17mm,right=17mm,columnsep=6mm,headsep=4mm,footskip=8mm]{geometry}
\usepackage{amsmath,amssymb,amsfonts,bm}
\usepackage{graphicx}
\usepackage{booktabs,array,tabularx}
\usepackage{caption}
\usepackage{enumitem}
\usepackage{float}
\usepackage{fancyhdr}
\usepackage{xcolor}

\graphicspath{{../}}

% ---- 字体 ----
\xeCJKDeclareCharClass{CJK}{"2460 -> "24FF, "25A0 -> "27BF}
\setmainfont{Times New Roman}
\setCJKmonofont{FangSong}

% ---- 版式 ----
\renewcommand{\normalsize}{\fontsize{9pt}{12pt}\selectfont}
\renewcommand{\small}{\fontsize{8pt}{10.5pt}\selectfont}
\renewcommand{\footnotesize}{\fontsize{7pt}{9pt}\selectfont}
\AtBeginDocument{\normalsize}
\setlength{\parindent}{2em}
\setlength{\abovedisplayskip}{3pt plus 1pt}
\setlength{\belowdisplayskip}{3pt plus 1pt}
\setlength{\abovedisplayshortskip}{2pt}
\setlength{\belowdisplayshortskip}{2pt}
\setlength{\floatsep}{8pt plus 2pt minus 1pt}
\setlength{\textfloatsep}{8pt plus 1pt}
\setlength{\intextsep}{5pt plus 1pt}
\captionsetup{font={small},labelsep=quad,justification=centering,skip=3pt}
\captionsetup[table]{position=top}
\ctexset{
  section/name={,},
  section/number=\arabic{section},
  section/aftername=\quad,
  section/format=\zihao{5}\heiti\raggedright,
  section/beforeskip=7pt,
  section/afterskip=3pt,
  subsection/format=\zihao{-5}\heiti\raggedright,
  subsection/beforeskip=5pt,
  subsection/afterskip=2pt,
  subsubsection/format=\zihao{-5}\heiti\raggedright,
}
\renewcommand{\theequation}{\thesection-\arabic{equation}}

% ---- 引文盒 ----
\newenvironment{notebox}%
  {\par\vspace{2pt}\begingroup\zihao{-6}%
   \setlength{\leftskip}{1em}\setlength{\rightskip}{1em}%
   \noindent\color{black!78}\rule[-0.2em]{1.6pt}{1.0em}\hspace{4pt}\ignorespaces}%
  {\par\endgroup\vspace{2pt}}

% ---- 页眉页脚 ----
\pagestyle{fancy}
\fancyhf{}
\renewcommand{\headrulewidth}{0.4pt}
\fancyhead[L]{\zihao{-6}\songti 遥测遥控\quad\textit{J. Telemetry, Tracking and Command}}
\fancyhead[R]{\zihao{-6}\songti 第 47 卷\quad 第 X 期}
\fancyfoot[C]{\zihao{-6}\thepage}

\begin{document}
\setcounter{section}{-1}
\sloppy
'''


def front_matter(doc: Doc) -> str:
    tpl = r'''
\twocolumn[{%%
\begin{center}
{\zihao{2}\heiti @@TITLE@@\par}
\vspace{4pt}
{\zihao{4}\fangsong @@AUTHORS@@\par}
\vspace{2pt}
{\zihao{-5}\songti （北京遥测技术研究所，北京\ 100076）\par}
\vspace{5pt}
\end{center}

\noindent{\zihao{-5}\heiti 摘\quad 要：}{\zihao{-5}\songti @@ABSTRACT@@\par}
\vspace{3pt}

\noindent{\zihao{-5}\heiti 关键词：}{\zihao{-5}\songti @@KEYWORDS@@\par}
\vspace{3pt}

\noindent{\zihao{-6}\songti 中图分类号：@@CLC@@\qquad 文献标志码：A\qquad DOI：10.12347/j.ycyk.XXXXXXXXXX\par}
\vspace{2pt}
\noindent{\zihao{-6}\songti 收稿日期：20XX-XX-XX；修回日期：20XX-XX-XX。基金项目：XXXXX。作者简介：×××（19XX—），男，硕士，主要研究方向为 SAR 三维成像。\par}
\vspace{4pt}
\hrule height 0.4pt
\vspace{4pt}
}]
'''
    out = (tpl.replace('@@TITLE@@', inline(doc.title))
              .replace('@@AUTHORS@@', doc.authors)
              .replace('@@ABSTRACT@@', inline(doc.abstract))
              .replace('@@KEYWORDS@@', inline(doc.keywords))
              .replace('@@CLC@@', inline(doc.clc)))
    return out.replace('%%', '%')


def split_doc(md: str) -> Doc:
    lines = md.split('\n')
    title, authors = '', ''
    abstract, keywords, clc = '', '', 'TN957.52'
    i = 0
    while i < len(lines):
        s = lines[i].strip()
        if s.startswith('# '):
            title = s[2:].strip()
        elif s.startswith('> 作者'):
            i += 1
            continue
        elif s.startswith('## 摘要'):
            j = i + 1
            buf = []
            while j < len(lines) and not lines[j].strip().startswith('**关键词'):
                if lines[j].strip():
                    buf.append(lines[j].strip())
                j += 1
            abstract = ' '.join(buf)
            i = j
            continue
        elif s.startswith('**关键词**'):
            keywords = re.sub(r'^\*\*关键词\*\*[：:]\s*', '', s)
        elif s.startswith('**中图分类号**'):
            m = re.search(r'([A-Z]{1,3}\d+(?:\.\d+)?)', s)
            if m:
                clc = m.group(1)
        i += 1
    body_start = md.index('## 0 符号')
    body_end = md.index('## 参考文献')
    tail = md[body_end:]
    body_lines = md[body_start:body_end].split('\n')
    tex_body = convert(body_lines, 0, len(body_lines))
    # 参考文献
    ref_lines = []
    for ln in tail.split('\n'):
        t = ln.strip()
        if t.startswith('>') or t in ('---', '## 参考文献', ''):
            continue
        ref_lines.append(t)
    tex_bib = build_bib(ref_lines)
    authors = authors or '×××　×××'
    return Doc(title, authors, abstract, keywords, clc, tex_body + '\n\n' + tex_bib)


def main() -> None:
    md = io.open(SRC, encoding='utf-8').read()
    os.makedirs(BUILD, exist_ok=True)
    doc = split_doc(md)
    tex = PREAMBLE + front_matter(doc) + '\n' + doc.body + '\n\\end{document}\n'
    io.open(TEX, 'w', encoding='utf-8').write(tex)
    print('wrote', TEX)

    xelatex, xelatex_dir = find_xelatex()
    env = dict(os.environ)
    env['PATH'] = xelatex_dir + os.pathsep + env.get('PATH', '')
    for k in range(2):
        r = subprocess.run([xelatex, '-interaction=nonstopmode', '-halt-on-error',
                            os.path.basename(TEX)], cwd=BUILD, env=env,
                           capture_output=True, text=True, encoding='utf-8', errors='replace')
        print('xelatex pass', k + 1, '->', r.returncode)
        if r.returncode != 0:
            tail = r.stdout.splitlines()[-40:]
            print('\n'.join(tail))
            sys.exit(1)
    shutil.copyfile(os.path.join(BUILD, '终稿.pdf'), PDF_OUT)
    print('written', PDF_OUT)


if __name__ == '__main__':
    main()
