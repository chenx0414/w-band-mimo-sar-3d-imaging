# -*- coding: utf-8 -*-
"""一键构建：markdown -> docx（含公式编号、三线表、页眉页码、目录域）。

用法：  python report_build/build_docx.py
输出：  w三维成像_仿真报告_正式版.docx
依赖：  pandoc（通过 pypandoc_binary 提供）、python-docx
"""
import subprocess
import sys
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def run(cmd, **kw):
    print('>>', ' '.join(cmd) if isinstance(cmd, list) else cmd)
    subprocess.run(cmd, check=True, cwd=ROOT, **kw)


def main():
    run([sys.executable, 'report_build/preprocess.py'])

    import pypandoc
    pandoc = pypandoc.get_pandoc_path()
    if not pandoc.lower().endswith('.exe'):
        pandoc_candidate = pandoc + '.exe'
        if os.path.exists(pandoc_candidate):
            pandoc = pandoc_candidate

    run([pandoc, 'report_build/report.md', '-o', 'report_build/out.docx',
         '--toc', '--toc-depth=2',
         '--from=markdown-implicit_figures-citations',
         '--resource-path=.'])

    run([sys.executable, 'report_build/postprocess.py'])
    run([sys.executable, 'report_build/validate_order.py',
         'w三维成像_仿真报告_正式版.docx'])
    print('完成：w三维成像_仿真报告_正式版.docx（打开后如目录为空白，按 F9 更新域）')


if __name__ == '__main__':
    main()
