#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""给组会 ASR 逐句稿加说话人标识（三人：子程 / 主任 / 师姐）。

输入（同目录）：
    2026-10-20_16-39-41.fixed.srt    130 条字幕块，与 .fixed.txt 的 130 行一一对应
输出：
    2026-10-20_16-39-41.fixed.speakers.txt   带说话人 + 时间戳的逐句稿
    2026-10-20_16-39-41.fixed.speakers.srt   带说话人前缀的字幕

标注依据：录音没有分离音轨，也没有做 diarization，因此**全部为人工按内容/上下文推定**。
SPLITS 里的一句被两位说话人share 时，块内切分点按字数比例估时间（记为 ~），不是实测。

重跑：
    python asr_add_speakers.py
"""

from __future__ import annotations

import os
import sys

for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8")
    except Exception:
        pass

HERE = os.path.dirname(os.path.abspath(__file__))
SRC_SRT = os.path.join(HERE, "2026-10-20_16-39-41.fixed.srt")
OUT_TXT = os.path.join(HERE, "2026-10-20_16-39-41.fixed.speakers.txt")
OUT_SRT = os.path.join(HERE, "2026-10-20_16-39-41.fixed.speakers.srt")

S_ME = "子程"      # 汇报人
S_DIR = "主任"     # 主导评审
S_SIS = "师姐"     # 偶尔插话

# ---------------------------------------------------------------------------
# 默认归属：整块一个人
# ---------------------------------------------------------------------------
# 00:00–13:54 汇报（子程）；13:54 之后主任主导评审，子程回答；师姐 17:30 / 28:44 两处插话。
DEFAULT = {i: S_ME for i in range(1, 56)}          # 1–55 汇报
DEFAULT.update({i: S_DIR for i in range(56, 131)})  # 56–130 评审段默认为主任

# 例外：评审段里由汇报人直接说的话
ME_IN_REVIEW = [
    57,   # 14:25 回答「误差模型怎么进的」——参考已有论文的引入路线
    63,   # 15:45 向主任确认「姿态率是 6.3 度每秒嘛」
    87,   # 20:27 「……结合雷达特征，结合起来，这个是这个研究，其实不冲突」
    117,  # 26:14 「比哪个高」
]
SIS_TURNS = [
    71,   # 17:30 「好的，我问一下」——接下要上一句惯导数据的活
    130,  # 28:44 「后面好像开，后面听不清啊」
]
for _i in ME_IN_REVIEW:
    DEFAULT[_i] = S_ME
for _i in SIS_TURNS:
    DEFAULT[_i] = S_SIS

# ---------------------------------------------------------------------------
# 块内切分：一句里换人。pieces 拼起来必须等于原字幕文本
# ---------------------------------------------------------------------------
SPLITS = {
    11: [(S_ME, "什么偶尔是网不好没网"),
         (S_DIR, "我说呢你用我的网络,是什么,哪个,同样50,密码是〔已隐去〕")],
    12: [(S_ME, "我说呢,我说我什么也听不懂,现在也好,喂喂喂我刚刚那个,刚刚网断了,现在应该可以了不知道刚刚是在哪段,"),
         (S_DIR, "大概重新简单讲一下前面")],
    13: [(S_ME, "就是这个w这个大概分成四个步骤吧然后今天汇报就是简单汇报下第二个步骤"),
         (S_DIR, "就是主要你是上周上次讲的那个方法")],
    56: [(S_ME, "然后对差不多就是这样子"),
         (S_DIR, "这个误差我看就是第一个结论那个误差看肯定咱们是有误差模型主要是看你误差模型是怎么进的")],
    62: [(S_DIR, "运动位置误差包括你这个运动频率你说100运动频率振动的它这个就是"),
         (S_ME, "对对"),
         (S_DIR, "比如说姿态6.3度内 时装机内6.6度 相位约绕10圈")],
    71: [(S_DIR, "它以前的这个惯导数据嘛"),
         (S_SIS, "好的 我问一下"),
         (S_DIR, "对对对基于它的姿态的这个特征比如说它前飞一段它的姿态特征")],
    82: [(S_ME, "就是看这个来判断我大概明白"),
         (S_DIR, "对对对因为你看它这个积累时间相当于它是认为是0.1秒积分时间")],
    83: [(S_DIR, "对咱们实际的比如说8的话可能8的话可能就是几毫秒4毫秒"),
         (S_ME, "对就是它有一个这个关系"),
         (S_DIR, "当然如果比如说")],
    96: [(S_DIR, "能达到一个什么结果这个也是OK那到时候师姐就给我们一个数据"),
         (S_ME, "对"),
         (S_DIR, "一个就是飞机他们自己测的那个运动参数")],
    108: [(S_DIR, "就是都可以按阶段来"),
          (S_ME, "好")],
    110: [(S_DIR, "还有其他问题不？"),
          (S_ME, "没有"),
          (S_DIR, "到时候可能")],
    126: [(S_ME, "有点有点有点卡住了听不太清"),
          (S_DIR, "等我后面问问你啊就没有我就说两个一个是仿真一个就是刚才说的那个论文你先简单写")],
    127: [(S_ME, "啊论文"),
          (S_DIR, "对论文和仿真行吧要不今天就这样子 总之现在信号不好刚好咱们也差不多弄完了看其他问题咱们今天先这样子")],
    129: [(S_DIR, "把方向再明确一点"),
          (S_ME, "是的可能大家就挂了主任拜拜"),
          (S_DIR, "现在实际上是做一两个有其他问题吗行,那今天就这样了吧,散会")],
}

# 归属把握较低（只能靠上下文推，无法排除另一种分派）的块号
LOW_CONFIDENCE = {
    13: "末句「就是主要你是上周上次讲的那个方法」疑为主持语，也可能仍是子程",
    63: "「姿态率是 6.3 度每秒嘛」既可能是子程确认，也可能是主任自述",
    71: "「好的 我问一下」也可能是主任自己说要去问",
    83: "「对就是它有一个这个关系」为插话，可能是主任口气词",
    130: "末尾一句听不出发言人",
}


def fmt(t: float) -> str:
    t = max(t, 0.0)
    return "%02d:%02d:%02d" % (int(t) // 3600, int(t) % 3600 // 60, int(t) % 60)


def parse_srt(path: str) -> list[tuple[int, float, float, str]]:
    raw = open(path, encoding="utf-8").read().strip()
    out = []
    for block in raw.split("\n\n"):
        lines = block.strip().split("\n")
        if len(lines) < 3:
            continue
        a, b = lines[1].split(" --> ")
        hh, mm, ss = a.split(":")
        ss, ms = ss.split(",")
        start = int(hh) * 3600 + int(mm) * 60 + int(ss) + int(ms) / 1000
        hh, mm, ss = b.split(":")
        ss, ms = ss.split(",")
        end = int(hh) * 3600 + int(mm) * 60 + int(ss) + int(ms) / 1000
        out.append((len(out) + 1, start, end, " ".join(lines[2:])))
    return out


def turns_for(idx: int, start: float, end: float, text: str):
    """返回 [(speaker, start, end, text, time_is_estimated)]"""
    if idx not in SPLITS:
        return [(DEFAULT[idx], start, end, text, False)]
    pieces = SPLITS[idx]
    joined = "".join(p[1] for p in pieces)
    if joined.replace(" ", "") != text.replace(" ", ""):
        raise SystemExit(
            f"[块 {idx}] SPLITS 拼不回原文\n  原文：{text}\n  拼接：{joined}"
        )
    total = sum(len(p[1]) for p in pieces)
    acc = 0
    res = []
    for n, (speaker, piece) in enumerate(pieces):
        t0 = start + (end - start) * acc / total
        acc += len(piece)
        t1 = start + (end - start) * acc / total
        # 第一段起点就是字幕块起点，时间准确；之后各段按字数比例估
        res.append((speaker, t0, t1, piece, n > 0))
    return res


def main() -> None:
    blocks = parse_srt(SRC_SRT)
    if len(blocks) != 130:
        raise SystemExit(f"字幕块数 {len(blocks)} != 130，脚本按 130 行写的映射表，先核对")

    rows = []
    for idx, start, end, text in blocks:
        for speaker, t0, t1, piece, est in turns_for(idx, start, end, text):
            rows.append((idx, speaker, t0, t1, piece, est))

    # ---- 说话人份额 ----
    share = {}
    for _, speaker, t0, t1, _, _ in rows:
        share[speaker] = share.get(speaker, 0.0) + (t1 - t0)
    total = sum(share.values())

    # ---- 输出 txt ----
    head = [
        "# 2026-10-20 组会 · 逐句稿（说话人标注版）",
        "",
        "- 底稿：`2026-10-20_16-39-41.fixed.txt` / `.fixed.srt`（术语校订版，130 句），本文件只加说话人，不改字。",
        "- 说话人：**子程**（汇报人）· **主任** · **师姐**。00:00–13:54 汇报段基本是子程；13:54 之后主任主导评审，子程应答；师姐只在 17:30、28:44 附近插话。",
        "- 归属**全部是人工按上下文推定**（录音无分离音轨、未做 diarization）。行尾 `¹` 表示把握较低，见文末《存疑归属》。",
        "- 同一字幕块内换人时，切分时刻按字数比例估（标 `~`），不是实测。",
        "- 说话时长占比：" + " · ".join(
            f"{k} {v / total * 100:.1f}%" for k, v in sorted(share.items(), key=lambda x: -x[1])
        ),
        "",
        "---",
        "",
    ]
    body = []
    for idx, speaker, t0, t1, text, est in rows:
        mark = "¹" if idx in LOW_CONFIDENCE else ""
        tag = "~" if est else ""
        body.append(f"[{tag}{fmt(t0)}] {speaker}{mark}｜{text}")

    low = ["", "---", "", "## 存疑归属", ""]
    for idx in sorted(LOW_CONFIDENCE):
        low.append(f"- 块 {idx}（{fmt(blocks[idx - 1][1])}）：{LOW_CONFIDENCE[idx]}")

    open(OUT_TXT, "w", encoding="utf-8").write("\n".join(head + body + low) + "\n")

    # ---- 输出 srt ----
    cues = []
    for _, speaker, t0, t1, text, _ in rows:
        def stamp(t: float) -> str:
            ms = int(round(t * 1000))
            return "%02d:%02d:%02d,%03d" % (ms // 3600000, ms // 60000 % 60, ms // 1000 % 60, ms % 1000)

        cues.append(f"{len(cues) + 1}\n{stamp(t0)} --> {stamp(t1)}\n{speaker}：{text}\n")
    open(OUT_SRT, "w", encoding="utf-8").write("\n".join(cues))

    # ---- 自检：标注覆盖与每人句数 ----
    assert len({r[0] for r in rows}) == 130, "有字幕块没被标注"
    print(f"txt -> {os.path.basename(OUT_TXT)}  {len(body)} 行")
    print(f"srt -> {os.path.basename(OUT_SRT)}  {len(cues)} 条")
    for k, v in sorted(share.items(), key=lambda x: -x[1]):
        print(f"  {k}: {v:6.1f} s  ({v / total * 100:4.1f}%)  {sum(1 for r in rows if r[1] == k)} 句")


if __name__ == "__main__":
    main()
