# -*- coding: utf-8 -*-
"""一键把《W 波段机载稀疏 MIMO-SAR 三维成像仿真报告》markdown 转成
符合《北航毕业设计（论文）格式规定》的 .docx。

用法：  python report_build/build_v2.py
输出：  W波段机载稀疏MIMO-SAR三维成像仿真报告.docx
依赖：  pandoc（命令行）、python-docx

流程：preprocess_v2.py -> pandoc -> postprocess_v2.py -> validate_order.py
"""
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def run(cmd, **kw):
    print('>>', ' '.join(cmd) if isinstance(cmd, list) else cmd)
    subprocess.run(cmd, check=True, cwd=ROOT, **kw)


def main():
    run([sys.executable, 'report_build/preprocess_v2.py'])

    pandoc = shutil.which('pandoc') or 'pandoc'
    run([pandoc, 'report_build/report_v2.md', '-o', 'report_build/out_v2.docx',
         '--toc', '--toc-depth=2',
         '--from=markdown-smart-implicit_figures-citations',
         '--resource-path=.'])

    run([sys.executable, 'report_build/postprocess_v2.py'])
    run([sys.executable, 'report_build/validate_order.py',
         'W波段机载稀疏MIMO-SAR三维成像仿真报告.docx'])
    print('完成：W波段机载稀疏MIMO-SAR三维成像仿真报告.docx')
    print('提示：Word 打开后若目录为空白，按 F9 或 Ctrl+A→F9 更新域。')


if __name__ == '__main__':
    main()
