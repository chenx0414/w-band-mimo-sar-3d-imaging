#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""组会录音的**唯一最终版**：术语校订 + 音色说话人标注，输出一份 txt + 一份字幕。

上游（都放在 _superseded/，只作输入/对照，不再单独发布）：
    `2026-10-20_16-39-41.fixed.{txt,srt}`     术语校订版逐句稿（130 块）
    `2026-10-20_16-39-41.fixed.speakers.*`    早期「按内容推断」的说话人版
输出：
    `2026-10-20_16-39-41.final.txt` / `.final.srt`

说话人怎么定的：

做法（不需要事先知道谁是谁，只用「哪一段是汇报」这一条会议结构）：
    1. 1 s 步长的 3 s 窗，能量 VAD 丢掉静音与断网段，逐窗取 ECAPA-TDNN 192 维说话人嵌入；
    2. 余弦距离平均链接层次聚类 k=4（3 个说话人 + 1 个「同一人被劣化通道/断网」的畸变簇）；
    3. 身份锚定：
         - 「00:01:30–00:13:50 汇报段」里窗数最多的簇 = 子程；
         - 剩下簇里「00:14:05–00:28:10 评审段」窗数最多的 = 主任；
         - 剩下簇里中位基频 ≥190 Hz 的 = 师姐（另两个簇 ≈133/147 Hz）；
         - 其余低基频畸变簇并入子程（4:47–5:14 断网段的同一人）。
    4. 逐窗算到各簇质心的余弦相似度，<0.35 视为不可用（断网/糊音）不参与投票；
    5. 按字幕块（130 条）投票，块内出现 ≥2 窗的稳定换人则在换点切分；时间按窗数占比切。

结果核对：子程 133–147 Hz、主任 ≈133 Hz、师姐 ≈250 Hz（1 s 细看时 0.5 左右的相似度出现在
17:32–17:35、25:38–25:47、26:10–26:11、26:17–26:18，与「师姐偶尔插两句」一致）。

依赖：torch(cu124) + speechbrain 1.0.3。注意 speechbrain 1.1.x 要求 torch>=2.7，会把本机 cu124
torch 换成 CPU 版，故锁 1.0.3；聚类自己用 numpy 写（本机 sklearn↔pandas 二进制不兼容）。

重跑：
    python asr_final.py            # 用缓存嵌入
    python asr_final.py --reembed  # 重算嵌入
"""

from __future__ import annotations

import os
import sys

import numpy as np

for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8")
    except Exception:
        pass

HERE = os.path.dirname(os.path.abspath(__file__))
WAV = r"C:\Users\13427\Videos\2026-10-20_16-39-41.wav"
SUPERSEDED = os.path.join(HERE, "_superseded")
SRC_SRT = os.path.join(SUPERSEDED, "2026-10-20_16-39-41.fixed.srt")        # 术语校订版（管线输入）
CONV_TXT = os.path.join(SUPERSEDED, "2026-10-20_16-39-41.fixed.speakers.txt")  # 内容推断版，只用于差异对照
OUT_TXT = os.path.join(HERE, "2026-10-20_16-39-41.final.txt")              # 唯一最终版
OUT_SRT = os.path.join(HERE, "2026-10-20_16-39-41.final.srt")
CACHE_DIR = r"C:\Users\13427\Videos\.spk_ecapa"        # 模型与嵌入缓存，不进仓库

SR = 16000
WIN = 3.0            # 嵌入窗长 (s)——1.5 s 太短，同人相似度掉到 0.2 级，三簇分不开
HOP = 1.0            # 窗移 (s)
T_START, T_END = 85.0, 1740.0
K = 4
MIN_SIM = 0.45       # 低于此值视为糊音/断网，不参与投票
MIN_SHARE = 0.10     # 块内某段时长占比低于此值即不为它单独出一行（并到相邻段）
# 断网/试音/掉线区间：音频本身不可辨（ASR 也是糊的），这里的归属只作示意，一律打 `?`
UNSAFE_SPANS = [(150.0, 320.0), (1690.0, 1745.0)]
F0_SIS = 190.0       # 基频 ≥ 此值判为师姐（另两人 ≈133/147 Hz）

ANCHOR_ME = (90.0, 830.0)      # 00:01:30–00:13:50 汇报段
ANCHOR_DIR = (845.0, 1690.0)   # 00:14:05–00:28:10 评审段

S_ME, S_DIR, S_SIS = "子程", "主任", "师姐"
CACHE_NPZ = os.path.join(CACHE_DIR, f"emb_meeting_w{WIN:.1f}_h{HOP:.1f}.npz")


# --------------------------------------------------------------------------- 音频 → 嵌入
def load_wav(path: str) -> np.ndarray:
    import scipy.io.wavfile as wavfile

    sr, x = wavfile.read(path)
    assert sr == SR, sr
    x = x.astype(np.float32) / 32768.0
    if x.ndim > 1:
        x = x.mean(axis=1)
    return x


def frame_rms(x: np.ndarray, flen: int = 400, hop: int = 160) -> np.ndarray:
    n = 1 + (len(x) - flen) // hop
    idx = np.arange(flen)[None, :] + hop * np.arange(n)[:, None]
    return np.sqrt((x[idx] ** 2).mean(axis=1))


def voice_mask(x: np.ndarray) -> np.ndarray:
    """按 10 ms 帧能量判有声：阈值取噪声底（5 分位）的 3 倍，且不低于 −48 dBFS。"""
    rms = frame_rms(x)
    thr = max(np.percentile(rms, 5) * 3.0, 10 ** (-48 / 20))
    return rms > thr


def embed(x: np.ndarray, reembed: bool = False):
    if os.path.exists(CACHE_NPZ) and not reembed:
        z = np.load(CACHE_NPZ)
        return z["t"], z["emb"]

    import torch
    from speechbrain.inference.speaker import EncoderClassifier
    from speechbrain.utils.fetching import LocalStrategy

    clf = EncoderClassifier.from_hparams(
        source="speechbrain/spkrec-ecapa-voxceleb",
        savedir=CACHE_DIR,
        local_strategy=LocalStrategy.COPY,      # Windows 无符号链接权限，必须 COPY
        run_opts={"device": "cuda" if torch.cuda.is_available() else "cpu"},
    )

    vm = voice_mask(x)
    nwin = int(WIN * SR)
    keep, segs = [], []
    for tw in np.arange(T_START, min(T_END, len(x) / SR - WIN), HOP):
        f0_, f1_ = int(tw * SR / 160), int((tw + WIN) * SR / 160)
        if vm[f0_:min(f1_, len(vm))].mean() < 0.5:   # 窗内过半无声：断网/静音
            continue
        keep.append(tw)
        i0 = int(tw * SR)
        segs.append(x[i0:i0 + nwin])

    embs = []
    with torch.no_grad():
        for i in range(0, len(segs), 16):
            b = torch.from_numpy(np.stack(segs[i:i + 16]))
            embs.append(clf.encode_batch(b).squeeze(1).cpu().numpy())
    emb = np.concatenate(embs)
    emb /= np.linalg.norm(emb, axis=1, keepdims=True)
    t = np.array(keep)

    os.makedirs(CACHE_DIR, exist_ok=True)
    np.savez(CACHE_NPZ, t=t, emb=emb)
    return t, emb


# --------------------------------------------------------------------------- 聚类 / 锚定
def cluster(emb: np.ndarray, k: int = K) -> np.ndarray:
    """平均链接层次聚类（余弦）。自己实现：本机 sklearn 1.8 导 pandas 会二进制不兼容。

    Lance–Williams：d(i∪j, m) = (n_i·d(i,m) + n_j·d(j,m)) / (n_i+n_j)
    """
    n = len(emb)
    d = np.clip(1.0 - emb @ emb.T, 0.0, 2.0)
    np.fill_diagonal(d, np.inf)
    members = {i: [i] for i in range(n)}
    alive = list(range(n))
    while len(alive) > k:
        sub = d[np.ix_(alive, alive)]
        i, j = np.unravel_index(np.argmin(sub), sub.shape)
        a, b = alive[i], alive[j]
        na, nb = len(members[a]), len(members[b])
        new = (d[a] * na + d[b] * nb) / (na + nb)
        d[a] = new
        d[:, a] = new
        d[a, a] = np.inf
        d[b, :] = np.inf
        d[:, b] = np.inf
        members[a] = members[a] + members.pop(b)
        alive.pop(j)
    labels = np.empty(n, dtype=int)
    for c, root in enumerate(alive):
        labels[members[root]] = c
    return labels


def median_f0(x: np.ndarray, wins: np.ndarray, max_win: int = 60) -> float:
    """自相关法估基频中位数（音色交叉核对，不当判据用）。"""
    vals = []
    for tw in wins[:max_win]:
        seg = x[int(tw * SR):int((tw + 1.0) * SR)]
        for k in range(0, max(len(seg) - 640, 1), 320):
            fr = seg[k:k + 640]
            if len(fr) < 640 or np.sqrt((fr ** 2).mean()) < 1e-3:
                continue
            fr = fr - fr.mean()
            ac = np.correlate(fr, fr, mode="full")[639:]
            if ac[0] <= 0:
                continue
            ac = ac / ac[0]
            lo, hi = int(SR / 400), int(SR / 60)
            lag = lo + int(np.argmax(ac[lo:hi]))
            if ac[lag] > 0.35:
                vals.append(SR / lag)
    return float(np.median(vals)) if vals else float("nan")


def assign_names(lab: np.ndarray, t: np.ndarray, x: np.ndarray):
    """簇 → 人名，并返回审计信息。"""
    cs = [int(c) for c in np.unique(lab)]
    stats = {}
    for c in cs:
        m = lab == c
        stats[c] = dict(
            n=int(m.sum()),
            f0=median_f0(x, t[m]),
            me=float((t[m] < ANCHOR_ME[1]).mean()),
            dir=float((t[m] >= ANCHOR_DIR[0]).mean()),
            first=float(t[m].min()),
        )
    me = max(cs, key=lambda c: stats[c]["me"])
    di = max([c for c in cs if c != me], key=lambda c: stats[c]["dir"])
    rest = [c for c in cs if c not in (me, di)]
    sis = max(rest, key=lambda c: stats[c]["f0"]) if rest else None
    names = {me: S_ME, di: S_DIR}
    if sis is not None and stats[sis]["f0"] >= F0_SIS:
        names[sis] = S_SIS
    elif sis is not None:
        sis = None                   # 低基频畸变簇：断网段的同一人
    for c in cs:                     # 剩下的畸变簇并入子程
        names.setdefault(c, S_ME)
    return names, stats, sis


# --------------------------------------------------------------------------- 字幕块 → 说话人段
def parse_srt(path: str):
    raw = open(path, encoding="utf-8").read().strip()
    out = []

    def sec(s):
        hh, mm, ss = s.split(":")
        ss, ms = ss.split(",")
        return int(hh) * 3600 + int(mm) * 60 + int(ss) + int(ms) / 1000

    for block in raw.split("\n\n"):
        lines = block.strip().split("\n")
        if len(lines) < 3:
            continue
        a, b = lines[1].split(" --> ")
        out.append((int(lines[0]), sec(a), sec(b), " ".join(lines[2:])))
    return out


def in_unsafe(span_start: float, span_end: float, min_frac: float = 0.0) -> bool:
    """与断网区间的重叠是否超过 min_frac（0 = 有一点重叠就算）。"""
    if min_frac <= 0:
        return any(span_start < b and span_end > a for a, b in UNSAFE_SPANS)
    for a, b in UNSAFE_SPANS:
        ov = min(span_end, b) - max(span_start, a)
        if ov > 0 and ov / max(span_end - span_start, 1e-6) > min_frac:
            return True
    return False


def block_runs(start: float, end: float, t: np.ndarray, lab: np.ndarray,
               sim: np.ndarray) -> list[tuple[int, float, float, int, int]]:
    """块内逐窗投票 → [(簇, t0, t1, 窗数, 可靠窗数)]。

    切分点用**窗位置**定：相邻两窗中心的中点，不做按比例插值——比例插值会把边界挪好几秒
    （15:31–15:34 的子程插话曾被挪到 15:27，见 2026-10-22 逐行核对）。
    """
    center = t + WIN / 2
    m = (center >= start) & (center < end)
    if not m.any():                                        # 块比窗还短：取最近的窗
        d = np.abs(center - (start + end) / 2)
        m = d == d.min()
    c, l, ss = center[m], lab[m], sim[m]
    n_all = len(l)
    ok = ss >= MIN_SIM
    if ok.any():                       # 不可用窗（糊音）不投票：继承最近可靠窗的标签
        idx = np.where(ok)[0]
        pos = np.arange(n_all)
        l = l[idx[np.abs(pos[:, None] - idx[None, :]).argmin(axis=1)]]
    runs = []                                              # [簇, i0, i1, 可靠窗数]
    for i, (cl, o) in enumerate(zip(l, ok)):
        if runs and runs[-1][0] == cl:
            runs[-1][2] = i
            runs[-1][3] += int(o)
        else:
            runs.append([int(cl), i, i, int(o)])

    def bounds(i0: int, i1: int) -> tuple[float, float]:
        t0 = start if i0 == 0 else (c[i0 - 1] + c[i0]) / 2
        t1 = end if i1 == n_all - 1 else (c[i1] + c[i1 + 1]) / 2
        return t0, t1

    for i in range(len(runs) - 1, -1, -1):                  # 单窗 / 占比过低的碎段视为抖动
        if len(runs) == 1:
            break
        i0, i1 = runs[i][1], runs[i][2]
        t0, t1 = bounds(i0, i1)
        if (i1 - i0 + 1) < 2 or (t1 - t0) / (end - start) < MIN_SHARE:
            j = i - 1 if i > 0 and (i == len(runs) - 1 or
                                    runs[i - 1][2] - runs[i - 1][1] >= runs[i + 1][2] - runs[i + 1][1]) else i + 1
            runs[j][1] = min(runs[j][1], i0)
            runs[j][2] = max(runs[j][2], i1)
            runs[j][3] += runs[i][3]
            runs.pop(i)

    out = []
    for cl, i0, i1, ok in runs:
        t0, t1 = bounds(i0, i1)
        out.append((cl, t0, t1, i1 - i0 + 1, ok))
    return out


def main() -> None:
    reembed = "--reembed" in sys.argv
    x = load_wav(WAV)
    t, E = embed(x, reembed)
    lab = cluster(E)
    names, stats, sis = assign_names(lab, t, x)

    # 簇质心 → 两轮最近质心重指派（让「归属」与「置信」同源）+ 置信 = 到最近质心的余弦
    cs = np.unique(lab)
    for _ in range(2):
        cent = np.stack([E[lab == c].mean(0) for c in cs])
        cent /= np.linalg.norm(cent, axis=1, keepdims=True)
        S = E @ cent.T
        lab = cs[np.argmax(S, axis=1)]
    sim = S.max(axis=1)
    reliable_all = sim >= MIN_SIM

    print(f"有声窗 {len(t)} 个（{fmt(t[0])}–{fmt(t[-1])}），可用窗 {int(reliable_all.sum())}")
    for c in np.unique(lab):
        st = stats[int(c)]
        print(f"  簇{c} → {names[int(c)]:3s} {st['n']:4d}窗 f0≈{st['f0']:.0f}Hz "
              f"汇报段{st['me'] * 100:.0f}% 评审段{st['dir'] * 100:.0f}%")

    # ---- 逐块出段 ----
    blocks = parse_srt(SRC_SRT)
    turns, diffs = [], []
    content = read_conversation()
    for idx, start, end, text in blocks:
        runs = block_runs(start, end, t, lab, sim)
        nwin = sum(r[3] for r in runs) or 1
        okwin = sum(r[4] for r in runs)
        # 块内主说话人＝块内时长合计最多的那位（不是最长单段，避免 3 段时误判）
        dur_by = {}
        for c, t0, t1, _n, _ok in runs:
            dur_by[c] = dur_by.get(c, 0.0) + (t1 - t0)
        prim = max(dur_by, key=lambda k: dur_by[k])
        cs = content_at(content, start)
        if cs and names[prim] != cs and not in_unsafe(start, end):
            diffs.append((idx, fmt(start), cs, names[prim], f"{okwin}/{nwin} 窗可用"))
        for c, t0, t1, n, ok in runs:
            bad = 1 - ok / n
            if in_unsafe(t0, t1, 0.5):
                bad = 1.0                   # 该段过半落在断网区间：不认这份归属
            turns.append((names[c], t0, t1, (t1 - t0) / (end - start), bad, text, n))

    # 师姐出现的位置（连续可靠窗）
    sis_spans = []
    if sis is not None:
        m = (lab == sis) & reliable_all
        ts = t[m]
        if len(ts):
            s0 = prev = ts[0]
            for v in ts[1:]:
                if v - prev > WIN + 0.5:
                    sis_spans.append((s0, prev + WIN))
                    s0 = v
                prev = v
            sis_spans.append((s0, prev + WIN))
        sis_spans = [(a, b) for a, b in sis_spans if not in_unsafe(a, b)]

    by_name: dict[str, dict] = {}
    for c in np.unique(lab):
        sp = names[int(c)]
        st = by_name.setdefault(sp, dict(n=0, dur=0.0, f0j=[]))
        st["n"] += stats[int(c)]["n"]
        st["dur"] += stats[int(c)]["n"] * HOP
        st["f0j"].append((stats[int(c)]["f0"], stats[int(c)]["n"]))
    for st in by_name.values():
        st["f0"] = sum(f * n for f, n in st["f0j"]) / max(st["n"], 1)

    head = [
        "# 2026-10-20 组会 · 逐句稿（最终版：术语校订 + 音色说话人标注）",
        "",
        "- 方法：ECAPA-TDNN 说话人嵌入（`speechbrain/spkrec-ecapa-voxceleb`），3 s 窗 / 1 s 跳，"
        "能量 VAD，余弦层次聚类 k=4，身份按会议结构锚定（汇报段→子程、评审段→主任、高基频簇→师姐）。脚本 `asr_final.py`。",
        "- 音色分离度（中位基频 / 窗数 / 时长）：" + "、".join(
            f"**{k}** {by_name[k]['f0']:.0f} Hz / {by_name[k]['n']} 窗 / {by_name[k]['dur'] / 60:.1f} min"
            for k in sorted(by_name, key=lambda v: -by_name[v]['dur'])),
        "- 括号里是该说话人**在本字幕块内占的窗数比例**；`~` 表示块内切分点按窗数插值，非实测边界。",
        "- `断网不可辨` = 落在断网/试音/掉线区间（"
        + "、".join(f"{fmt(a)}–{fmt(b)}" for a, b in UNSAFE_SPANS)
        + "），或全部窗都低于相似度门限，不给名字。`?` = 可用窗（到质心余弦 ≥ "
        + f"{MIN_SIM}）不足 60%，名字仅供参考。",
        "- 上游稿与早期按内容推断的版本都在 `_superseded/`；与之不一致的地方见文末对照表。",
        "",
        "---",
        "",
    ]
    body = []
    for sp, t0, t1, share, bad, text, n in turns:
        if bad >= 0.99:                     # 断网/全窗糊音：不认任何归属
            sp_out, flag = "断网不可辨", ""
        else:
            # 窗数 ≤1 时只有 3 s 证据，名字仅供参考
            sp_out, flag = sp, ("?" if (bad >= 0.4 or n < 2) else "")
        tilde = "~" if share < 0.999 else ""
        body.append(f"[{tilde}{fmt(t0)}] {sp_out}{flag}（{share * 100:.0f}%）｜{text}")

    tail = ["", "---", "", "## 音色证据：师姐说话的时段", ""]
    if sis_spans:
        for a, b in sis_spans:
            tail.append(f"- {fmt(a)}–{fmt(b)}")
    else:
        tail.append("- 未检出（基频 ≥190 Hz 的独立簇缺失）")

    tail += ["", "## 与早期「按内容推断」版的差异（`_superseded/`）", ""]
    if diffs:
        tail += ["| 块 | 时间 | 内容推断 | 音色判定 | 证据 |", "|---|---|---|---|---|"]
        tail += [f"| {i} | {ts} | {a} | {b} | {ev} |" for i, ts, a, b, ev in diffs]
    else:
        tail.append("逐块主说话人一致。")

    open(OUT_TXT, "w", encoding="utf-8").write("\n".join(head + body + tail) + "\n")

    cues = []
    for sp, t0, t1, share, bad, text, n in turns:
        sp = "断网不可辨" if bad >= 0.99 else (sp + ("?" if (bad >= 0.4 or n < 2) else ""))
        ms0, ms1 = int(round(t0 * 1000)), int(round(t1 * 1000))

        def stamp(ms: int) -> str:
            return "%02d:%02d:%02d,%03d" % (ms // 3600000, ms // 60000 % 60, ms // 1000 % 60, ms % 1000)

        cues.append(f"{len(cues) + 1}\n{stamp(ms0)} --> {stamp(ms1)}\n{sp}：{text}\n")
    open(OUT_SRT, "w", encoding="utf-8").write("\n".join(cues))

    dur = {}
    for sp, t0, t1, share, bad, text, _n in turns:
        dur[sp] = dur.get(sp, 0.0) + (t1 - t0)
    print(f"txt -> {os.path.basename(OUT_TXT)}  {len(body)} 行")
    print(f"srt -> {os.path.basename(OUT_SRT)}  {len(cues)} 条")
    print("说话时长：" + "、".join(f"{k} {v / 60:.1f} min" for k, v in sorted(dur.items(), key=lambda x: -x[1])))
    print(f"与内容推断版差异块：{len(diffs)}")
    for d in diffs:
        print("   ", d)


def read_conversation() -> list[tuple[float, str]]:
    """读内容推断版：[(起点秒, 说话人)]。"""
    if not os.path.exists(CONV_TXT):
        return []
    out = []
    for ln in open(CONV_TXT, encoding="utf-8"):
        ln = ln.strip()
        if not (ln.startswith("[") and "｜" in ln):
            continue
        ts = ln[ln.index(":") - 2:ln.index("]")]
        sp = ln.split("｜")[0].split("]")[1].replace("¹", "").strip()
        h, m, s = [int(v) for v in ts.split(":")]
        out.append((h * 3600 + m * 60 + s, sp))
    return out


def content_at(content: list[tuple[float, str]], start: float) -> str | None:
    """取离该块起点最近的内容推断标签（内容版与音色版时间刻度相同，±1 s 内必有）。"""
    best, name = 1e9, None
    for ts, sp in content:
        if abs(ts - start) < best:
            best, name = abs(ts - start), sp
    return name if best <= 1.5 else None


def fmt(v: float) -> str:
    v = max(v, 0.0)
    return "%02d:%02d:%02d" % (int(v) // 3600, int(v) % 3600 // 60, int(v) % 60)


if __name__ == "__main__":
    main()
