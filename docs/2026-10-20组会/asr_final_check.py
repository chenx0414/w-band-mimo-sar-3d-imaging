#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""逐行核对 `2026-10-20_16-39-41.final.{txt,srt}`。

纯文本检查（默认，毫秒级）：
    C1 每条成品行的文本必须**原样**来自某个源块（`_superseded/...fixed.srt`），不多字少字改字；
    C2 130 个源块每个都至少出现一次，没有整块漏掉；
    C3 同一源块被拆成多段时，各段首尾相接、并集恰好等于原块时间区间；
    C4 全局时间单调、无重叠，首条起点/末条终点与原稿一致；
    C5 txt 与 srt 逐条对应（同一说话人、同一文本，时间差 < 1 s 的显示取整）；
    C6 「断网不可辨」只出现在断网/掉线区间，反之间隙里不许出现；
    C7 文末差异表里每一行的「音色判定」与该块正文的主说话人一致。

音色复核（`--audio`，需要 GPU + 缓存嵌入，约 1 分钟）：
    C8 对每一行**只用自己的音频**重新判一次（行长内所有 3 s 窗投票），
       与标好的说话人不符且票数 ≥60% 的行会被列出。

用法：
    python asr_final_check.py
    python asr_final_check.py --audio
"""

from __future__ import annotations

import os
import sys
from collections import Counter, defaultdict

for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8")
    except Exception:
        pass

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "_superseded", "2026-10-20_16-39-41.fixed.srt")
TXT = os.path.join(HERE, "2026-10-20_16-39-41.final.txt")
SRT = os.path.join(HERE, "2026-10-20_16-39-41.final.srt")
UNSAFE = [(150.0, 320.0), (1690.0, 1745.0)]


def sec(s: str) -> float:
    h, m, x = s.split(":")
    if "," in x:
        x, ms = x.split(",")
        return int(h) * 3600 + int(m) * 60 + int(x) + int(ms) / 1000
    return int(h) * 3600 + int(m) * 60 + int(x)


def parse_srt(path: str):
    raw = open(path, encoding="utf-8").read().strip()
    out = []
    for b in raw.split("\n\n"):
        L = b.strip().split("\n")
        a, z = L[1].split(" --> ")
        out.append((int(L[0]), sec(a), sec(z), " ".join(L[2:])))
    return out


def parse_final_txt(path: str):
    """→ [(t0, speaker_tag, text)]"""
    out = []
    for ln in open(path, encoding="utf-8"):
        ln = ln.rstrip("\n")
        if not ln.startswith("["):
            continue
        t0 = sec(ln[ln.index(":") - 2:ln.index("]")].lstrip("~"))
        sp = ln.split("｜")[0].split("]")[1].strip().split("（")[0]
        out.append((t0, sp, ln.split("｜", 1)[1]))
    return out


def main() -> None:
    res: list[tuple[str, bool, str]] = []
    src = parse_srt(SRC)
    fin = parse_srt(SRT)
    txt = parse_final_txt(TXT)

    # C1 文本原样
    srcT = [t for *_x, t in src]
    bad1 = [(i, t[:20]) for i, t in enumerate(srcT) if t not in srcT]
    bad1 = [(n, t.split("：", 1)[1][:20]) for n, a, b, t in fin if t.split("：", 1)[1] not in srcT]
    res.append(("C1 每条文本原样来自源块", not bad1, f"{len(fin)} 条 / 异常 {len(bad1)}"))
    # C2 源块全覆盖
    body = [t.split("：", 1)[1] for n, a, b, t in fin]
    cov = Counter(body)
    miss = [t[:15] for t in srcT if t not in cov]
    res.append(("C2 源块无遗漏", not miss, f"漏 {len(miss)} 块"))
    # C3 块内拼接 & C4 全局时间
    g = defaultdict(list)
    for n, a, b, t in fin:
        g[t.split("：", 1)[1]].append((n, a, b))
    p3 = []
    for idx, a, b, t in src:
        cues = g[t]
        if abs(cues[0][1] - a) > 0.002 or abs(cues[-1][2] - b) > 0.002:
            p3.append((idx, "端点不符"))
        for (n0, a0, b0), (n1, a1, b1) in zip(cues, cues[1:]):
            if abs(a1 - b0) > 0.002:
                p3.append((idx, "块内断口", round(b0, 2), round(a1, 2)))
    res.append(("C3 块内分段首尾相接且并集=原块", not p3, str(p3[:3])))
    p4 = [(fin[i - 1][0], fin[i][0]) for i in range(1, len(fin)) if fin[i][1] < fin[i - 1][2] - 0.002]
    ends_ok = abs(fin[0][1] - src[0][1]) < 0.002 and abs(fin[-1][2] - src[-1][2]) < 0.002
    res.append(("C4 全局单调无重叠、首末对齐", not p4 and ends_ok, f"重叠 {len(p4)}，首末对齐 {ends_ok}"))
    # C5 txt ↔ srt
    p5 = []
    for (t0, sp, tx), (n, a, b, t) in zip(txt, fin):
        sp_s, tx_s = t.split("：", 1)
        if sp != sp_s or tx != tx_s or abs(t0 - a) > 1.0:
            p5.append((n, sp, sp_s))
    res.append(("C5 txt 与 srt 逐条对应", not p5 and len(txt) == len(fin), f"不一致 {len(p5)}"))
    # C6 断网标记
    def unsafe_start(t0: float) -> bool:
        return any(a <= t0 < b for a, b in UNSAFE)
    p6 = [t0 for t0, sp, tx in txt if sp == "断网不可辨" and not unsafe_start(t0)]
    p6 += [t0 for t0, sp, tx in txt
           if sp != "断网不可辨" and any(a <= t0 < b and (b - a) > 20 for a, b in UNSAFE if t0 + 30 < b)]
    res.append(("C6 断网标记只落在断网区间", not p6, f"越界 {len(p6)}"))
    # C7 差异表自洽
    rows = []
    started = False
    for ln in open(TXT, encoding="utf-8"):
        if ln.startswith("| 块 |"):
            started = True
            continue
        if started and ln.startswith("|"):
            cells = [c.strip() for c in ln.strip().strip("|").split("|")]
            if len(cells) >= 4 and cells[0].isdigit():
                rows.append((int(cells[0]), cells[2], cells[3]))
    primary = {}
    for idx, a, b, t in src:
        votes = Counter()
        for n, aa, bb, tt in fin:
            if tt.split("：", 1)[1] == t:
                votes[tt.split("：", 1)[0].replace("?", "")] += bb - aa
        primary[idx] = votes.most_common(1)[0][0]
    p7 = [(i, want) for i, cs, want in rows if primary.get(i) != want and want not in ("断网不可辨",)]
    res.append(("C7 差异表与正文一致", not p7, f"{len(rows)} 行，不符 {len(p7)} {p7[:3]}"))

    print("== 逐行核对 · 纯文本 ==")
    for name, ok, det in res:
        print(f"[{'PASS' if ok else 'FAIL'}] {name}  —— {det}")

    if "--audio" in sys.argv:
        print("\n== 逐行核对 · 音色（每行只用自己的音频重判） ==")
        import importlib.util

        import numpy as np
        import torch
        from speechbrain.inference.speaker import EncoderClassifier
        from speechbrain.utils.fetching import LocalStrategy

        spec = importlib.util.spec_from_file_location("af", os.path.join(HERE, "asr_final.py"))
        af = importlib.util.module_from_spec(spec)
        sys.argv = ["x"]
        spec.loader.exec_module(af)

        x = af.load_wav(af.WAV)
        t, E = af.embed(x)
        lab = af.cluster(E)
        cs = np.unique(lab)
        for _ in range(2):
            C = np.stack([E[lab == c].mean(0) for c in cs])
            C /= np.linalg.norm(C, axis=1, keepdims=True)
            S = E @ C.T
            lab = cs[np.argmax(S, axis=1)]
        names, _stats, _sis = af.assign_names(lab, t, x)
        clf = EncoderClassifier.from_hparams(
            source="speechbrain/spkrec-ecapa-voxceleb", savedir=af.CACHE_DIR,
            local_strategy=LocalStrategy.COPY,
            run_opts={"device": "cuda" if torch.cuda.is_available() else "cpu"})

        flags, checked, skipped = [], 0, 0
        for _n, a, b, tx in fin:
            sp = tx.split("：", 1)[0].replace("断网不可辨", "").replace("?", "")
            if not sp:
                skipped += 1
                continue
            starts = list(np.arange(a, max(b - 3.0, a), 1.0)) or [max(a - 0.5, 0.0)]
            votes = []
            for s0 in starts:
                seg = x[int(s0 * af.SR):int(min(s0 + 3.0, b) * af.SR)]
                if len(seg) < af.SR:
                    continue
                with torch.no_grad():
                    e = clf.encode_batch(torch.from_numpy(seg)[None]).squeeze().cpu().numpy()
                e /= np.linalg.norm(e)
                sims = C @ e
                o = int(np.argmax(sims))
                if sims[o] >= af.MIN_SIM:
                    votes.append(names[int(cs[o])])
            if not votes:
                skipped += 1
                continue
            checked += 1
            top, cn = Counter(votes).most_common(1)[0]
            if top != sp and cn / len(votes) >= 0.6:
                flags.append((af.fmt(a), sp, top, f"{cn}/{len(votes)}", round(b - a, 1),
                              tx.split("：", 1)[1][:20]))
        print(f"[{'PASS' if not flags else 'FAIL'}] C8 每行与自己音频相符  —— "
              f"按音色复核 {checked} 行（{skipped} 行过短/糊音跳过），不符 {len(flags)}")
        for f in flags:
            print("   ", f)

    hard = [r for r in res if not r[1]]
    sys.exit(1 if hard else 0)


if __name__ == "__main__":
    main()
