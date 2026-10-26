#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""仓库闸门：**只收机械可判的检查**。

判断题（口径措辞、跨节叙事一致性、图是否好看）归 `/code-review`，**不进这里** ——
闸门一旦有假阳性，人就会绕过它，于是等于没有闸门。

用法：
    python tools/check_all.py            # 全量
    python tools/check_all.py --hook     # pre-commit 调用（同一集合，只为语义清楚）

退出码：0 = 无 FAIL（可有 WARN / SKIP）；1 = 有 FAIL。

检查项：
    1  4π/λ 的用法：与「双程」类量同现即错（相位一律写成 (2π/λ)·双程路差）
    2  冻结常量：禁用字面量不得出现（docs/constants.json）
    3  内部引用完整性：提到的 docs/adr 与仓库内 .md 路径必须存在
    4  图件可重生成覆盖（WARN，不拦）
    5  既有自检：paper_final_check / paper_a_check / l3_icd / protocol_conformance_check / 投稿版编译
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys

# 控制台统一 UTF-8（Windows 默认 GBK，表里含 µ / ° / π 会崩）
for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8")
    except Exception:
        pass

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# 只看「活文档」——被引用、会被更新的那些。外部文献与生成物不在内。
LIVE_GLOBS = [
    "AGENTS.md",
    "GLOSSARY.md",
    "README.md",
    "docs/**/*.md",
    "docs/*.json",
    "output/论文/**/*.md",
    "output/仿真报告/**/*.md",
    "output/simulation_output_matlab_v4/*.md",
    "output/指标分配/*.md",
    "src/*.m",
    "tools/*.py",
]
SKIP_DIRS = {".git", ".agents", "文献", "node_modules", "__pycache__"}
# 按设计含「禁用字面量」的文件：检查器自身（作为模式）与常量表（作为登记）
SELF_FILES = {"tools/check_all.py", "tools/paper_a_check.py", "docs/constants.json"}

results: list[tuple[str, str, str]] = []   # (level, name, detail)


def add(level: str, name: str, detail: str = "") -> None:
    results.append((level, name, detail))


def walk_live() -> list[str]:
    import glob

    files: list[str] = []
    for pat in LIVE_GLOBS:
        for p in glob.glob(os.path.join(ROOT, pat), recursive=True):
            rel = os.path.relpath(p, ROOT).replace("\\", "/")
            if any(part in SKIP_DIRS for part in rel.split("/")):
                continue
            if rel in SELF_FILES:
                continue
            if os.path.isfile(p):
                files.append(rel)
    return sorted(set(files))


def read(rel: str) -> str:
    try:
        return open(os.path.join(ROOT, rel), encoding="utf-8", errors="replace").read()
    except OSError:
        return ""


def lines(rel: str):
    for i, ln in enumerate(read(rel).splitlines(), 1):
        yield i, ln


# ---------------------------------------------------------------- 1  4π/λ
PHASE_BAD = ("4π/λ", "4\\pi/\\lambda", "4π/\\lambda", "4\\pi/λ")
TWO_WAY = ("S_q", "S_γ", "S_z", "S_x", "S_y", "双程", "2k_c", "ΔR₂", "R_2way")
ALLOW_MARK = ("errata", "笔误", "原稿", "旧式", "等价", "单程", "不是")


def check_phase_prefactor() -> None:
    bad = []
    for rel in walk_live():
        for i, ln in lines(rel):
            if not any(t in ln for t in PHASE_BAD):
                continue
            if any(m in ln for m in ALLOW_MARK):
                continue
            if any(t in ln for t in TWO_WAY):
                bad.append(f"{rel}:{i}")
    if bad:
        add("FAIL", "1 · 4π/λ 用法",
            "与双程类量同现（相位应写 (2π/λ)·双程路差；若确为 4π/λ × 单程距离，同行注明「单程」）：\n      "
            + "\n      ".join(bad))
    else:
        add("PASS", "1 · 4π/λ 用法", "无「4π/λ × 双程类量」的用法")


# ---------------------------------------------------------------- 2  冻结常量
def check_constants() -> None:
    cfg_path = os.path.join(ROOT, "docs", "constants.json")
    if not os.path.exists(cfg_path):
        add("SKIP", "2 · 冻结常量", "未找到 docs/constants.json")
        return
    cfg = json.load(open(cfg_path, encoding="utf-8"))
    register = set(cfg.get("register_files", []))
    allow_mark = ("errata", "笔误", "原稿", "旧式", "登记", "vs", "曾")
    hits = []
    for item in cfg.get("forbidden_literals", []):
        lit = item["literal"]
        for rel in walk_live():
            if rel in register:
                continue
            for i, ln in lines(rel):
                if lit in ln and not any(m in ln for m in allow_mark):
                    hits.append(f"{rel}:{i}  含禁用值 {lit}（应为 {item['canonical']} —— {item['id']}）")
    if hits:
        add("FAIL", "2 · 冻结常量", "\n      ".join(hits))
    else:
        add("PASS", "2 · 冻结常量",
            f"{len(cfg.get('forbidden_literals', []))} 条禁用字面量未出现（登记文件豁免）")


# ---------------------------------------------------------------- 3  引用完整性
ADR_RE = re.compile(r"docs/adr/(\d{4})-")
MD_PATH_RE = re.compile(r"(?<![\w/])((?:docs|output|src|tools|文献)/[\w\-./\u4e00-\u9fff]+?\.(?:md|mat|m|py|json|pdf))(?![\w])")


def gitignored(rel: str) -> bool:
    """该路径是否被 `.gitignore` 排除 —— 即「生成物」（.mat / output/protocol/ / 投稿版.pdf）。

    生成物允许被正文引用而不要求已生成（它由脚本重跑产生，不入库）；
    不在此列的缺失路径仍是死链。
    """
    try:
        p = subprocess.run(["git", "check-ignore", "-q", "--no-index", rel],
                           cwd=ROOT, capture_output=True)
    except OSError:
        return False
    return p.returncode == 0


def check_references() -> None:
    adr_dir = os.path.join(ROOT, "docs", "adr")
    adr_ids = {f[:4] for f in os.listdir(adr_dir)} if os.path.isdir(adr_dir) else set()
    dead = []
    generated = set()
    for rel in walk_live():
        for i, ln in lines(rel):
            for num in ADR_RE.findall(ln):
                if num not in adr_ids:
                    dead.append(f"{rel}:{i}  引用了不存在的 ADR-{num}")
            for path in MD_PATH_RE.findall(ln):
                if path.startswith("文献/"):
                    continue
                if os.path.exists(os.path.join(ROOT, path)):
                    continue
                if gitignored(path):
                    generated.add(path)
                    continue
                dead.append(f"{rel}:{i}  路径不存在：{path}")
    tail = (f"；另有 {len(generated)} 处指向 gitignore 生成物（不要求入库）："
            + "、".join(sorted(generated))) if generated else ""
    if dead:
        add("FAIL", "3 · 引用完整性", "\n      ".join(sorted(set(dead))))
    else:
        add("PASS", "3 · 引用完整性",
            f"{len(adr_ids)} 张 ADR 与全部仓库内路径均存在{tail}")


# ---------------------------------------------------------------- 4  图件可重生成
def check_figures() -> None:
    fig_dir = os.path.join(ROOT, "output", "论文", "figs")
    if not os.path.isdir(fig_dir):
        add("SKIP", "4 · 图件可重生成", "未找到 output/论文/figs")
        return
    tool_text = ""
    for pat in ("tools/*.py", "tools/**/*.py"):
        import glob

        for f in glob.glob(os.path.join(ROOT, pat), recursive=True):
            tool_text += read(os.path.relpath(f, ROOT).replace("\\", "/"))
    figs = sorted(f for f in os.listdir(fig_dir) if f.lower().endswith(".png"))
    copied = [f for f in figs if f not in tool_text]
    if copied:
        add("WARN", "4 · 图件可重生成",
            f"{len(copied)}/{len(figs)} 张图无生成脚本（技术债，见 output/论文/README.md）："
            + "、".join(copied))
    else:
        add("PASS", "4 · 图件可重生成", f"{len(figs)} 张图均有生成脚本")


# ---------------------------------------------------------------- 5  既有自检
def run_script(name: str, cmd: list[str], cwd: str | None = None, skip_if: str | None = None) -> None:
    full = cmd
    if skip_if and not os.path.exists(os.path.join(ROOT, skip_if)):
        add("SKIP", f"5 · {name}", f"输入缺失（{skip_if}），跳过")
        return
    env = dict(os.environ, PYTHONIOENCODING="utf-8")
    p = subprocess.run(full, cwd=cwd or ROOT, capture_output=True, text=True,
                       encoding="utf-8", errors="replace", env=env)
    tail = (p.stdout or "").strip().splitlines()
    tail_s = tail[-1] if tail else ""
    if p.returncode == 0:
        add("PASS", f"5 · {name}", tail_s)
    else:
        last_err = (p.stderr or "").strip().splitlines()
        add("FAIL", f"5 · {name}",
            f"退出码 {p.returncode}；stdout 末行：{tail_s}；stderr 末行：{last_err[-1] if last_err else '—'}")


def check_tex_build() -> None:
    """投稿版能否编出来。

    两道环境门（都算 SKIP，不算失败）：
      - 找不到 `xelatex`（PATH 优先，Windows MiKTeX 目录兜底）；
      - TeX 装得上但缺 `ctexart.cls` —— BasicTeX / 精简 TeX Live 的典型状态。
    两门都过、编译仍挂，才是仓库回归，报 FAIL。
    """
    import shutil

    xelatex = shutil.which("xelatex") or (
        r"C:\Users\13427\AppData\Local\Programs\MiKTeX\miktex\bin\x64\xelatex.exe"
        if os.path.exists(r"C:\Users\13427\AppData\Local\Programs\MiKTeX\miktex\bin\x64\xelatex.exe")
        else None)
    if not xelatex:
        add("SKIP", "6 · 投稿版编译",
            "未找到 xelatex，跳过；需装 TeX 发行版（macOS: MacTeX / Windows: MiKTeX）并加进 PATH")
        return

    kpsewhich = shutil.which("kpsewhich") or os.path.join(os.path.dirname(xelatex), "kpsewhich")
    if not os.path.exists(kpsewhich):
        add("SKIP", "6 · 投稿版编译", "未找到 kpsewhich，无法确认 ctex 是否在位，跳过")
        return
    cls = subprocess.run([kpsewhich, "ctexart.cls"], capture_output=True, text=True)
    if not (cls.stdout or "").strip():
        add("SKIP", "6 · 投稿版编译",
            "TeX 缺 ctexart.cls（BasicTeX 默认不含），跳过；需 sudo tlmgr install ctex fandol xecjk zhnumber")
        return

    run_script("投稿版编译", [sys.executable, "tools/paper_build_tex.py"],
               skip_if="output/论文/终稿.md")


def check_run_logs() -> None:
    """执行凭据：#34 起的交付运行日志，前 4 行必须写清「读数由哪条链、在哪台机器跑出」。

    事故背景（retro P1）：#38 / #39 各留一个只做过静态检查的 `.m`，事实藏在 389 行说明的 §13；
    日志里其实写了镜像关系，只是没有固定形状，闸门看不见。

    只验「说清楚了」，**不验「跑没跑」**：本机没有 MATLAB，验后者必然假阳性。
    """
    import glob

    pat = re.compile(r"t(?:3[4-9]|[4-9]\d)[^/]*_运行日志\.txt$")
    mark = re.compile(r"^执行：(MATLAB|Octave|Python镜像|未执行|未登记)", re.M)
    logs = [os.path.relpath(p, ROOT).replace("\\", "/")
            for p in glob.glob(os.path.join(ROOT, "output", "**", "*_运行日志.txt"), recursive=True)
            if pat.search(os.path.relpath(p, ROOT).replace("\\", "/"))]
    if not logs:
        add("SKIP", "7 · 执行凭据", "output/ 下没有 #34 起的运行日志")
        return
    missing = [rel for rel in sorted(logs)
               if not mark.search("\n".join(read(rel).splitlines()[:4]))]
    if missing:
        add("FAIL", "7 · 执行凭据",
            f"{len(missing)}/{len(logs)} 个日志前 4 行无「执行：」行"
            "（需 `执行：<MATLAB|Octave|Python镜像|未执行|未登记> · <平台> · <脚本>`）："
            + "、".join(missing))
    else:
        add("PASS", "7 · 执行凭据", f"{len(logs)} 个交付日志均在前 4 行声明了执行链与平台")


def check_secrets() -> None:
    """0 · 敏感信息：docs/ 下不得出现「密码 / 口令 / wifi + 6 位以上数字」模式。"""
    pat = re.compile(r"(?:密码|口令|wifi|wi-?fi|网络).{0,20}?\d{6,}", re.I)
    hits = []
    docs = os.path.join(ROOT, "docs")
    for dirpath, dirnames, filenames in os.walk(docs):
        dirnames[:] = [d for d in dirnames if d not in {"__pycache__", ".git"}]
        for fn in filenames:
            if not fn.lower().endswith((".md", ".txt", ".srt", ".py", ".json")):
                continue
            full = os.path.join(dirpath, fn)
            rel = os.path.relpath(full, ROOT).replace("\\", "/")
            try:
                fh = open(full, encoding="utf-8", errors="replace")
            except OSError:
                continue
            with fh:
                for i, ln in enumerate(fh, 1):
                    if pat.search(ln):
                        hits.append(f"{rel}:{i}  疑似明文口令（值已隐去）")
    if hits:
        add("FAIL", "0 · 敏感信息", chr(10).join(hits))
    else:
        add("PASS", "0 · 敏感信息", "docs/ 下未发现「密码 / 口令 / wifi + 长数字」模式")


def main() -> int:
    print("=" * 72)
    print("仓库闸门 · tools/check_all.py")
    print("=" * 72)

    check_secrets()
    check_phase_prefactor()
    check_constants()
    check_references()
    check_figures()

    py = sys.executable
    run_script("paper_final_check", [py, "tools/paper_final_check.py"])
    run_script("paper_a_check", [py, "tools/paper_a_check.py"])
    run_script("l3_icd 自检", [py, "tools/protocol/l3_icd.py"])
    run_script("protocol_conformance_check",
               [py, "tools/protocol/protocol_conformance_check.py"],
               skip_if="output/simulation_output_matlab_v3/第三版_长驻留子孔径提取结果.mat")
    check_tex_build()
    check_run_logs()

    order = {"FAIL": 0, "WARN": 1, "SKIP": 2, "PASS": 3}
    for level, name, detail in sorted(results, key=lambda r: (order[r[0]], r[1])):
        print(f"[{level:4}] {name}")
        if detail:
            print(f"      {detail}")
    print("-" * 72)
    n_fail = sum(1 for r in results if r[0] == "FAIL")
    n_warn = sum(1 for r in results if r[0] == "WARN")
    n_skip = sum(1 for r in results if r[0] == "SKIP")
    print(f"共 {len(results)} 项：FAIL {n_fail} / WARN {n_warn} / SKIP {n_skip} / "
          f"PASS {len(results) - n_fail - n_warn - n_skip}")
    return 1 if n_fail else 0


if __name__ == "__main__":
    sys.exit(main())
