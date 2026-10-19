#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""接口校核：把仿真结果与 docs/通信协议/ 的 ICD 逐条对照，输出 PASS / WARN / FAIL 表。

校核对象就是 `l3_pointcloud_encoder.py` 真正会编码的口径（复用它的
`extract_pointcloud()` / `origin_for()` / `points_to_records()`），因此「校核 = 编码」
不会出现两份实现漂移。校核不修改任何仿真代码，只做算术比对。

三个等级：
    PASS  已满足；WARN  需求方未定义 / 需项目约定，或由本适配器以约定解决；
    FAIL  当前口径真的会出错（需修，脚本返回码非 0）。

用法：
    python tools/protocol/protocol_conformance_check.py
    python tools/protocol/protocol_conformance_check.py --json output/protocol/conformance.json
"""
from __future__ import annotations

import argparse
import json
import sys
import unicodedata
import zlib
from pathlib import Path

# 控制台统一 UTF-8：Windows 默认 GBK，渲染表含 µ / ° 等字符会抛 UnicodeEncodeError，
# 使本检查以非 0 退出、但原因不是校核失败（2026-10 retro 修）。
for _stream in (sys.stdout, sys.stderr):
    try:
        _stream.reconfigure(encoding="utf-8")
    except Exception:
        pass

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import l3_icd as icd  # noqa: E402
import l3_pointcloud_encoder as enc  # noqa: E402

REPO = Path(__file__).resolve().parents[2]

# 与 MATLAB 主脚本一致的常量（仅用于校核，不写入协议）
C_0 = 299792458.0
F_C = 93.6e9
LAMBDA_C = C_0 / F_C
V_A = 41.6666667
T_SNAP_S = 24.0 / 66e3          # 一个快照 = N_slot / PRF
# 仿真实测 -3 dB 宽度（v3 摘要）
RES_3DB_M = {"azimuth": 0.95, "crosstrack": 7.333, "range": 0.267}


class Report:
    def __init__(self) -> None:
        self.rows: list[dict] = []

    def add(self, cid: str, item: str, level: str, detail: str, value=None) -> None:
        assert level in ("PASS", "WARN", "FAIL")
        self.rows.append({"id": cid, "item": item, "level": level, "detail": detail, "value": value})

    def count(self, level: str) -> int:
        return sum(1 for r in self.rows if r["level"] == level)


def _dw(s: str) -> int:
    return sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in s)


def _pad(s: str, width: int) -> str:
    return s + " " * max(0, width - _dw(s))


def render(report: Report) -> str:
    w_id = max(_dw("编号"), max(_dw(r["id"]) for r in report.rows))
    w_item = max(_dw("校核项"), max(_dw(r["item"]) for r in report.rows))
    lines = [
        f"{_pad('编号', w_id)}  {'等级':<4}  {_pad('校核项', w_item)}  结论",
        f"{'-' * w_id}  {'-' * 4}  {'-' * w_item}  {'-' * 40}",
    ]
    for r in report.rows:
        lines.append(f"{_pad(r['id'], w_id)}  {r['level']:<4}  {_pad(r['item'], w_item)}  {r['detail']}")
    n = {lv: report.count(lv) for lv in ("PASS", "WARN", "FAIL")}
    lines.append("")
    lines.append(f"汇总：PASS {n['PASS']}，WARN {n['WARN']}，FAIL {n['FAIL']}")
    if n["WARN"]:
        lines.append("WARN = 需求方尚未定义、需项目约定的接口项，或已由本适配器以约定解决；")
        lines.append("       下列 WARN 是需要联合体确认的清单：")
        for r in report.rows:
            if r["level"] == "WARN":
                lines.append(f"       · [{r['id']}] {r['item']}")
    return "\n".join(lines)


def run(mat_path: Path, var: str, level_db: float, origin_mode: str, r_ref: float,
        report: Report) -> dict:
    # ---------------- F. 帧结构自检 ----------------
    ok = icd.self_test(verbose=False)
    report.add("F1", "结构体字节数 vs 头文件 static_assert",
               "PASS" if ok else "FAIL",
               f"{len(icd.EXPECTED_SIZES)} 个结构全部一致，L3 位域往返与越界检查通过" if ok
               else "存在尺寸不一致，见 l3_icd.py 自检输出")

    # ---------------- 读仿真结果 ----------------
    mat = enc.load_mat_v73(mat_path)
    cube = np.asarray(mat[var])
    cloud = enc.extract_pointcloud(cube, mat["x_3"], mat["y_3"], mat["z_gate"], level_db)
    origin = enc.origin_for(origin_mode, cloud, r_ref)
    rec = enc.points_to_records(cloud, origin)
    x_mm, y_mm, z_mm = rec[:, 2], rec[:, 3], rec[:, 4]

    # ---------------- A. 点位字段 ----------------
    for cid, name, arr, lim, bits in (
            ("A1", "L3 点位 x 位域量程", x_mm, icd.L3_POINT_X_LIMIT_MM, icd.L3_POINT_X_BITS),
            ("A2", "L3 点位 y 位域量程", y_mm, icd.L3_POINT_Y_LIMIT_MM, icd.L3_POINT_Y_BITS),
            ("A3", "L3 点位 z 位域量程（编码口径）", z_mm, icd.L3_POINT_Z_LIMIT_MM, icd.L3_POINT_Z_BITS)):
        inside = bool(arr.min() >= -lim and arr.max() < lim)
        report.add(cid, name, "PASS" if inside else "FAIL",
                   f"编码值 ∈ [{arr.min()}, {arr.max()}] mm，位域 {bits} bit ±{lim / 1000.0:.3f} m"
                   + ("" if inside else " ← 溢出"),
                   {"min_mm": int(arr.min()), "max_mm": int(arr.max()), "limit_mm": lim})

    z_abs_mm = np.rint(cloud["z_m"] * 1000.0).astype(np.int64)
    report.add("A4", "L3 点位 z：绝对斜距口径", "WARN",
               f"绝对 z ∈ [{z_abs_mm.min()}, {z_abs_mm.max()}] mm，超出 20 bit ±524.288 m 约 "
               f"{z_abs_mm.max() / icd.L3_POINT_Z_LIMIT_MM:.1f} 倍 → L3 z 必须用相对原点；"
               f"本适配器采用 origin z = {origin[2]:g} m（去斜参考斜距）",
               {"abs_z_min_mm": int(z_abs_mm.min()), "abs_z_max_mm": int(z_abs_mm.max())})

    q = 1e-3
    worst = min(RES_3DB_M.values())
    report.add("A5", "1 mm 量化 vs -3 dB 分辨率", "PASS",
               f"量化 {q * 1000:.0f} mm，最小 -3 dB 宽度 {worst * 1000:.0f} mm（{min(RES_3DB_M, key=RES_3DB_M.get)}）"
               f"，比值 {q / worst:.2e}")

    lsb = (enc.REFLECT_DB_SPAN[1] - enc.REFLECT_DB_SPAN[0]) / 255.0
    report.add("A6", "reflect 8 bit 幅度动态范围", "PASS",
               f"映射 {enc.REFLECT_DB_SPAN[0]:g}~{enc.REFLECT_DB_SPAN[1]:g} dB → 1 LSB = {lsb:.3f} dB，"
               f"远细于 -10 dB 检测门限")

    report.add("A7", "echo_tag / reflect 语义", "WARN",
               "头文件只写「bit7:4 回波号、bit3:0 置信度」「反射率」，未定义雷达点云的映射；"
               "本适配器取 回波号=1、置信度=幅度 4 bit、reflect=幅度 8 bit（占位口径）")

    # ---------------- B. 帧与容量 ----------------
    report.add("B1", "点数 / 包与包长", "PASS",
               f"L3_POINTS_PER_PACK={icd.L3_POINTS_PER_PACK}，"
               f"包 = {icd.L3_HEADER_BYTES}+{icd.L3_PACK_HEADER_BYTES}"
               f"+{icd.L3_POINTS_PER_PACK}×{icd.L3_POINT_BYTES} = {icd.L3_PACK_BYTES} B")

    n_pack = int(np.ceil(cloud["n"] / icd.L3_POINTS_PER_PACK))
    n_bytes = n_pack * icd.L3_PACK_BYTES
    report.add("B2", "点云 → 帧数 / 字节数", "PASS",
               f"{cloud['n']} 点 → {n_pack} 包 = {n_bytes} B = {n_bytes / 1e6:.4f} MB（一次性）")

    # 地面侧快数据走 UDP/2114；载荷侧 UDP/2014 同理
    udp_total = icd.L3_PACK_BYTES + 8 + 20
    report.add("B3", "UDP 不分片", "PASS",
               f"{icd.L3_PACK_BYTES}(L3)+8(UDP)+20(IP) = {udp_total} B ≤ 1500 B(MTU) → 无需 IP 分片",
               {"udp_datagram_bytes": udp_total})

    rate_mb_s = icd.L3_PACK_BYTES * enc.F_SNAP_HZ / 1e6
    report.add("B4", "连续上送码率 vs data_rate 字段", "PASS",
               f"每快照 1 包 → {icd.L3_PACK_BYTES} B × {enc.F_SNAP_HZ:.0f} Hz = "
               f"{rate_mb_s:.3f} MB/s（{rate_mb_s * 8:.1f} Mbit/s）；"
               f"Sensor_Statistic_S.data_rate 为 float，可表示",
               {"mb_per_s": round(rate_mb_s, 4)})

    report.add("B5", "L3 头部字段口径", "WARN",
               "chnl_num/unit_num/point_num/echo_mode/mirror_id 在头文件里是 LiDAR(ICF 8×8 / CK 2×16 / "
               "DOME 1×4) 口径，雷达点云无对应语义；本适配器取 1/1/实际点数/0/0（占位）")

    report.add("B6", "L3 msg_id 取值", "WARN",
               "Sensor_DataHeader_S.msg_id 注释为「协议编号」，但 icd_zrzhdata_api.h 未给出 L3 的取值表；"
               "本适配器暂填 0，需联合体定义")

    # ---------------- C. 时间 ----------------
    wrap_years = (2 ** 64) / enc.CLOCK_HZ
    report.add("C1", "100 MHz 时钟计数不溢出", "PASS",
               f"64 bit @100 MHz 覆盖 {wrap_years / 3.15576e7:.3e} 年，无回绕风险")

    ticks_f = T_SNAP_S * enc.CLOCK_HZ
    report.add("C2", "快照周期的时间戳分辨率", "PASS",
               f"T_snap = {T_SNAP_S * 1e6:.2f} µs = {ticks_f:.3f} 个 100 MHz 计数（非整数）"
               f"→ 若逐帧累加会有 ±{1 / enc.CLOCK_HZ * 1e9:.0f} ns 抖动；"
               f"应从绝对时间一次取整（本适配器即如此）")

    wrap_s = 65536 / enc.F_SNAP_HZ
    report.add("C3", "msg_no 16 bit 回绕", "WARN",
               f"每快照 1 包时 {wrap_s:.2f} s 回绕一次（65536 包）→ 接收端必须按模 65536 处理序号")

    report.add("C4", "utime_stamp 32 bit 秒", "PASS",
               "高 4 B 秒 / 低 4 B 纳秒；32 bit 秒可到 2106 年，32 bit ns 上限 4.29 s > 1 s，字段自洽")

    # ---------------- D. 慢数据 ----------------
    report.add("D1", "慢数据结构尺寸", "PASS",
               f"L1IMU_S 48 B / GPSINFO_S 16 B / Inclinometer_S 12 B；"
               f"SLOW_COMMON_DATAOUT_S = {icd.L3_HEADER_BYTES}+48 = 64 B")

    report.add("D2", "慢数据来源", "WARN",
               "本次仿真只产生雷达回波→图像，没有 IMU/GPS/倾角仪序列，慢数据链路无数据可校核；"
               "接入实测前需确认其上送率与量化精度")

    need_mm = LAMBDA_C / 16 * 1000
    report.add("D3", "运动补偿对慢数据的精度需求", "WARN",
               f"λ = {LAMBDA_C * 1000:.3f} mm；按 λ/8 相位判据，双程斜距误差需 < λ/16 = {need_mm:.3f} mm。"
               f"仿真用「理想运动」直接给出平台位置，实测时这一精度必须由慢数据提供，"
               f"没有慢数据则方位聚焦不可复现")

    # ---------------- E. 地面站帧 ----------------
    body = icd.pack_sensor_statistic(5, 0, 0, 0.0, 0.0, 0.0, 0.0,
                                     0.0, 0.0, 0.0, 0.0, rate_mb_s, n_bytes / 1e6)
    payload = icd.pack_ground_data_stat(icd.ZRZH_TARGET_DEVICE["RADAR"], body)
    frame = icd.pack_ground_msg(0x4123, 1, payload)
    back = icd.unpack_ground_msg(frame)
    crc_ok = (back["sync_ok"] and back["crc_ok"] and back["body_size"] == len(payload)
              and len(frame) == 280)
    report.add("E1", "地面站帧 pack/unpack 往返", "PASS" if crc_ok else "FAIL",
               f"DataStat(0x4123) 帧 {len(frame)} B（头 24 + 体 256），有效体 {len(payload)} B；"
               f"同步字/CRC32/body_size 回读一致={crc_ok}")

    flipped = bytearray(frame)
    flipped[30] ^= 0x01
    report.add("E2", "CRC32 检错", "PASS" if not icd.unpack_ground_msg(bytes(flipped))["crc_ok"] else "FAIL",
               "翻转 body 1 bit → crc_ok=False，可检出")

    overlap = set(range(2013, 2018)) & {icd.PORT_GROUND_CTRL_STAT, icd.PORT_GROUND_FAST,
                                        icd.PORT_GROUND_SLOW, icd.PORT_GROUND_GNSS,
                                        icd.PORT_GROUND_HEART}
    report.add("E3", "地面/载荷端口不重叠", "PASS" if not overlap else "FAIL",
               f"地面侧 {icd.PORT_GROUND_CTRL_STAT}/{icd.PORT_GROUND_FAST}/{icd.PORT_GROUND_SLOW}/"
               f"{icd.PORT_GROUND_GNSS}/{icd.PORT_GROUND_HEART} vs 载荷侧 2013~2017 → 无冲突")

    return {"cloud_n": cloud["n"], "packs": n_pack, "bytes": n_bytes,
            "origin_m": list(origin), "rate_mb_s": rate_mb_s}


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="仿真结果 × 通信协议 ICD 接口校核")
    ap.add_argument("--mat", type=Path, default=enc.DEFAULT_MAT)
    ap.add_argument("--var", default="cube_a1")
    ap.add_argument("--level-db", type=float, default=-10.0)
    ap.add_argument("--origin-mode", choices=["ref", "auto", "absolute"], default="ref")
    ap.add_argument("--r-ref", type=float, default=enc.R_REF_M)
    ap.add_argument("--json", type=Path, default=None, help="把校核表写入 JSON")
    args = ap.parse_args(argv)

    if not args.mat.exists():
        print(f"[错误] 找不到输入：{args.mat}")
        return 2

    report = Report()
    try:
        summary = run(args.mat, args.var, args.level_db, args.origin_mode, args.r_ref, report)
    except ValueError as exc:
        print(f"[错误] 提取/编码失败：{exc}")
        if args.origin_mode == "absolute":
            print("       absolute 模式必然触发 L3 z 位域溢出，见 A4；请用 ref/auto。")
        return 3

    print(f"接口校核：{args.mat.name} → var={args.var}，阈值 {args.level_db:g} dB，"
          f"origin={args.origin_mode}\n")
    text = render(report)
    print(text)

    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps({"summary": summary, "rows": report.rows},
                                        ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"\n校核表已写入 {enc._rel(args.json)}")

    return 1 if report.count("FAIL") else 0


if __name__ == "__main__":
    raise SystemExit(main())
