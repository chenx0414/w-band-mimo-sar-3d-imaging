#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""独立编码适配器：把仿真三维成像结果打包为 ZRZH L3 快数据字节流（离线、无硬件）。

它是**独立于 MATLAB 仿真主脚本**的一层：读 `第三版_长驻留子孔径提取结果.mat` 的复数体
数据 `cube_a1`，按 -10 dB 阈值（与报告图 03 同一口径）取点云，量化后按
`icd_zrzhdata_api.h` 的 `L3_PointPack_S`（16 B 头 + 32 B L3 头 + 128×10 B 点 = 1328 B）
分帧，写出 `.bin` 与 `.json` 清单，并**回读校验**解码结果 == 编码输入。

这样即使没有地面站硬件，也能离线验证地面站解析端（这是通信协议资料在仿真阶段唯一
有实际收益的用法）。同目录 `protocol_conformance_check.py` 复用的正是本模块里的
`extract_pointcloud()` / `origin_for()`，保证「校核的就是真正编码的口径」。

坐标参考原点（`--origin-mode`）：
    ref       默认。以去斜参考斜距 R_ref = 平台高度 5000 m 为 z 原点（x=y=0），
              与仿真 AMCS 口径 z = R_ref + dR 一致；z 编码值即 dR。
    auto      以点云包围盒中心为原点（整数取整）。
    absolute  不偏移，直接编码绝对坐标——z ≈ 5×10^6 mm 会**超出 20 bit 位域**
              （±524.288 m），用于复现 `protocol_conformance_check.py` 的 FAIL 结论。

用法：
    python tools/protocol/l3_pointcloud_encoder.py
    python tools/protocol/l3_pointcloud_encoder.py --mat <path> --level-db -10 --origin-mode ref
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import l3_icd as icd  # noqa: E402

REPO = Path(__file__).resolve().parents[2]
DEFAULT_MAT = REPO / "output" / "simulation_output_matlab_v3" / "第三版_长驻留子孔径提取结果.mat"
DEFAULT_OUT = REPO / "output" / "protocol"


def _rel(path: Path) -> str:
    """尽量以仓库根为基准显示路径，不在仓库内时退化为绝对路径。"""
    try:
        return str(path.relative_to(REPO)).replace("\\", "/")
    except ValueError:
        return str(path)

# 与 src/imaging_simulation_matlab_v3.m 一致的常量（仅用于参考原点与时间基准）
R_REF_M = 5000.0          # 去斜参考斜距 = 平台高度 H_p (m)
F_SNAP_HZ = 2750.0        # 方位快照率 = PRF/N_slot (Hz)
CLOCK_HZ = 100e6          # Sensor_DataHeader_S 的 100 MHz 时钟
DB_FLOOR = -50.0          # 与 db_norm(cube, -50) 一致
REFLECT_DB_SPAN = (-50.0, 0.0)   # reflect 8 bit 的映射区间
CONFIDENCE_DB_SPAN = (-50.0, 0.0)  # echo_tag 低 4 bit 的映射区间（占位口径）


# ============================================================
# 1. 读 .mat（MATLAB v7.3 / HDF5）：复数复合类型 + 轴序还原
# ============================================================

def load_mat_v73(path: Path) -> dict:
    """读取 MATLAB v7.3 .mat 为 {变量名: ndarray}；复数还原，轴序转回 MATLAB 顺序。"""
    import h5py

    out: dict[str, np.ndarray] = {}
    with h5py.File(str(path), "r") as f:
        for key in f.keys():
            ds = f[key]
            if not isinstance(ds, h5py.Dataset):
                continue
            arr = ds[()]
            if isinstance(arr, np.ndarray) and arr.dtype.names and \
                    {"real", "imag"} <= set(arr.dtype.names):
                arr = arr["real"] + 1j * arr["imag"]
            arr = np.asarray(arr)
            out[key] = np.squeeze(arr.T) if arr.ndim >= 1 else arr
    return out


# ============================================================
# 2. 点云提取（仿真结果 → 协议点位所需的直角坐标 + 幅度）
# ============================================================

def extract_pointcloud(cube: np.ndarray, x_axis: np.ndarray, y_axis: np.ndarray,
                       z_axis: np.ndarray, level_db: float = -10.0,
                       db_floor: float = DB_FLOOR) -> dict:
    """从复三维体数据按 dB 阈值取点云，返回按幅度降序排列的坐标（单位 m）与幅度（dB，峰值 0）。"""
    mag = np.abs(cube)
    peak = float(mag.max())
    if peak <= 0:
        raise ValueError("体数据幅度全零，无法提取点云")
    db = np.maximum(20.0 * np.log10(np.maximum(mag / peak, 1e-30)), db_floor)
    idx = np.argwhere(db >= level_db)
    vals = db[idx[:, 0], idx[:, 1], idx[:, 2]]
    order = np.argsort(-vals, kind="stable")
    idx, vals = idx[order], vals[order]
    return {
        "x_m": np.asarray(x_axis)[idx[:, 0]].astype(float),
        "y_m": np.asarray(y_axis)[idx[:, 1]].astype(float),
        "z_m": np.asarray(z_axis)[idx[:, 2]].astype(float),
        "db": vals.astype(float),
        "n": int(idx.shape[0]),
        "grid": tuple(int(s) for s in cube.shape),
        "level_db": float(level_db),
        "db_floor": float(db_floor),
        "peak_mag": peak,
    }


def origin_for(mode: str, cloud: dict, r_ref_m: float = R_REF_M) -> tuple[float, float, float]:
    """按模式给出编码参考原点（m）；下游 L3 编码值 = 坐标 − 原点。"""
    if mode == "absolute":
        return (0.0, 0.0, 0.0)
    if mode == "ref":
        return (0.0, 0.0, float(r_ref_m))
    if mode == "auto":
        return (math.floor((cloud["x_m"].min() + cloud["x_m"].max()) / 2.0),
                math.floor((cloud["y_m"].min() + cloud["y_m"].max()) / 2.0),
                math.floor((cloud["z_m"].min() + cloud["z_m"].max()) / 2.0))
    raise ValueError(f"未知 origin-mode：{mode}")


# ============================================================
# 3. 量化映射
# ============================================================

def _quantize(db: np.ndarray, span: tuple[float, float], bits: int) -> np.ndarray:
    lo, hi = span
    frac = np.clip((db - lo) / (hi - lo), 0.0, 1.0)
    return np.rint(frac * ((1 << bits) - 1)).astype(np.int64)


def points_to_records(cloud: dict, origin_m: tuple[float, float, float]) -> np.ndarray:
    """转成整型记录 [echo_tag, reflect, x_mm, y_mm, z_mm]（mm 为相对原点的整数）。"""
    ox, oy, oz = origin_m
    x_mm = np.rint((cloud["x_m"] - ox) * 1000.0).astype(np.int64)
    y_mm = np.rint((cloud["y_m"] - oy) * 1000.0).astype(np.int64)
    z_mm = np.rint((cloud["z_m"] - oz) * 1000.0).astype(np.int64)
    reflect = _quantize(cloud["db"], REFLECT_DB_SPAN, 8)
    conf = _quantize(cloud["db"], CONFIDENCE_DB_SPAN, 4)
    echo_tag = (1 << 4) | conf          # bit7:4 回波号=1（单次回波），bit3:0 置信度
    return np.stack([echo_tag, reflect, x_mm, y_mm, z_mm], axis=1)


# ============================================================
# 4. 打包 / 回读
# ============================================================

def encode_stream(records: np.ndarray, origin_m, t0_unix: float, snap_rate_hz: float,
                  r_ref_m: float) -> tuple[bytes, list[dict]]:
    packs, meta = [], []
    for p, start in enumerate(range(0, len(records), icd.L3_POINTS_PER_PACK)):
        chunk = records[start:start + icd.L3_POINTS_PER_PACK]
        # 时戳：绝对时间 → 100 MHz 计数（先算绝对再取整，避免逐帧累积抖动）
        t_unix = t0_unix + p / snap_rate_hz
        ticks = int(round(t_unix * CLOCK_HZ))
        pkt = icd.pack_l3_pack(msg_id=0, msg_no=p % 65536,
                               points_mm=[tuple(int(v) for v in row) for row in chunk],
                               unit_id_first=0, chnl_num=1, unit_num=1)
        pkt = icd.with_timestamp(pkt, ticks)
        packs.append(pkt)
        meta.append({"pack": p, "msg_no": p % 65536, "n_points": int(len(chunk)),
                     "clock_stamp": ticks, "utime_sec": ticks // int(CLOCK_HZ),
                     "utime_nsec": (ticks % int(CLOCK_HZ)) * 10})
    return b"".join(packs), meta


def decode_and_verify(blob: bytes, records: np.ndarray) -> dict:
    """回读字节流，逐点比对坐标 / reflect / echo_tag（验证地面站解析端可达性）。"""
    n_packs = len(blob) // icd.L3_PACK_BYTES
    assert len(blob) % icd.L3_PACK_BYTES == 0, "字节流长度不是 1328 的整数倍"
    got, sync_bad, len_bad = [], 0, 0
    for i in range(n_packs):
        d = icd.unpack_l3_pack(blob[i * icd.L3_PACK_BYTES:(i + 1) * icd.L3_PACK_BYTES])
        if d["sync_word"] != icd.SYNC_WORD_L3:
            sync_bad += 1
        if d["msg_len"] != icd.L3_PACK_HEADER_BYTES + icd.L3_POINTS_PER_PACK * icd.L3_POINT_BYTES:
            len_bad += 1
        for pt in d["points"]:
            got.append((pt["echo_tag"], pt["reflect"], pt["x_mm"], pt["y_mm"], pt["z_mm"]))
    got_arr = np.array(got, dtype=np.int64).reshape(-1, 5)
    expect = records
    same = got_arr.shape == expect.shape and bool(np.array_equal(got_arr, expect))
    max_err = int(np.abs(got_arr[:len(expect)] - expect).max()) if got_arr.shape[0] == expect.shape[0] \
        else None
    return {"n_packs": n_packs, "n_points": int(got_arr.shape[0]),
            "roundtrip_ok": same, "max_field_error": max_err,
            "sync_bad": sync_bad, "msg_len_bad": len_bad}


# ============================================================
# 5. CLI
# ============================================================

def _sha256(path: Path, chunk: int = 1 << 20) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        while True:
            b = fh.read(chunk)
            if not b:
                break
            h.update(b)
    return h.hexdigest()


def build_manifest(mat_path: Path, cloud: dict, origin_m, records: np.ndarray, blob: bytes,
                   meta: list[dict], verify: dict, t0_unix: float, snap_rate_hz: float) -> dict:
    ox, oy, oz = origin_m
    return {
        "generated_by": "tools/protocol/l3_pointcloud_encoder.py",
        "source": {"mat": _rel(mat_path), "sha256": _sha256(mat_path), "bytes": mat_path.stat().st_size},
        "icd": {"header_bytes": icd.L3_HEADER_BYTES, "pack_header_bytes": icd.L3_PACK_HEADER_BYTES,
                "point_bytes": icd.L3_POINT_BYTES, "points_per_pack": icd.L3_POINTS_PER_PACK,
                "pack_bytes": icd.L3_PACK_BYTES,
                "point_bits": [icd.L3_POINT_X_BITS, icd.L3_POINT_Y_BITS, icd.L3_POINT_Z_BITS],
                "point_limits_m": [icd.L3_POINT_X_LIMIT_MM / 1000.0,
                                   icd.L3_POINT_Y_LIMIT_MM / 1000.0,
                                   icd.L3_POINT_Z_LIMIT_MM / 1000.0]},
        "cloud": {"level_db": cloud["level_db"], "db_floor": cloud["db_floor"],
                  "n_points": cloud["n"], "grid_shape": list(cloud["grid"]),
                  "extent_m": {"x": [float(cloud["x_m"].min()), float(cloud["x_m"].max())],
                               "y": [float(cloud["y_m"].min()), float(cloud["y_m"].max())],
                               "z": [float(cloud["z_m"].min()), float(cloud["z_m"].max())]}},
        "frame": {"origin_m": [float(ox), float(oy), float(oz)],
                  "reconstruct": "absolute = origin_m + l3_field_mm/1000"},
        "quantization": {"reflect_bits": 8, "reflect_db_span": list(REFLECT_DB_SPAN),
                         "confidence_bits": 4, "confidence_db_span": list(CONFIDENCE_DB_SPAN),
                         "echo_no": 1, "coord_lsb_mm": 1},
        "stream": {"packs": len(meta), "bytes": len(blob),
                   "first_clock_stamp": meta[0]["clock_stamp"] if meta else None,
                   "last_clock_stamp": meta[-1]["clock_stamp"] if meta else None},
        "timing": {"t0_unix": t0_unix, "snap_rate_hz": snap_rate_hz, "clock_hz": CLOCK_HZ,
                   "note": "msg_no 为 16 bit，按 65536 取模回绕"},
        "verify": verify,
    }


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="仿真点云 → L3 快数据字节流（独立编码适配器）")
    ap.add_argument("--mat", type=Path, default=DEFAULT_MAT, help="输入 .mat（v7.3）")
    ap.add_argument("--var", default="cube_a1", help="体数据变量名（默认 cube_a1，方案 1）")
    ap.add_argument("--level-db", type=float, default=-10.0, help="点云幅度阈值 (dB)")
    ap.add_argument("--origin-mode", choices=["ref", "auto", "absolute"], default="ref",
                    help="坐标参考原点（默认 ref = 去斜参考斜距）")
    ap.add_argument("--r-ref", type=float, default=R_REF_M, help="ref 模式下的 z 原点 (m)")
    ap.add_argument("--t0", type=float, default=0.0, help="起始 unix 时间 (s)")
    ap.add_argument("--snap-rate", type=float, default=F_SNAP_HZ, help="上送快照率 (Hz)")
    ap.add_argument("--out-dir", type=Path, default=DEFAULT_OUT, help="输出目录")
    ap.add_argument("--stem", default="l3_pointcloud", help="输出文件名前缀")
    args = ap.parse_args(argv)

    if not args.mat.exists():
        print(f"[错误] 找不到输入：{args.mat}\n       请先用 MATLAB 运行 src/imaging_simulation_matlab_v3.m 生成。")
        return 2

    print(f"[1/5] 读取 {args.mat.name} …")
    mat = load_mat_v73(args.mat)
    for need in (args.var, "x_3", "y_3", "z_gate"):
        if need not in mat:
            print(f"[错误] .mat 中缺少变量 {need}；现有：{sorted(mat.keys())}")
            return 2
    cube = np.asarray(mat[args.var])

    print(f"[2/5] 提取点云（阈值 {args.level_db:g} dB，与报告图 03 同口径）…")
    cloud = extract_pointcloud(cube, mat["x_3"], mat["y_3"], mat["z_gate"], args.level_db)
    origin_m = origin_for(args.origin_mode, cloud, args.r_ref)
    print(f"      点数 {cloud['n']}；原点模式 {args.origin_mode} → origin = "
          f"({origin_m[0]:g}, {origin_m[1]:g}, {origin_m[2]:g}) m")

    print("[3/5] 量化并分帧…")
    records = points_to_records(cloud, origin_m)
    try:
        blob, meta = encode_stream(records, origin_m, args.t0, args.snap_rate, args.r_ref)
    except ValueError as exc:
        print(f"[错误] 编码失败：{exc}")
        print("       这是预期的：absolute 模式下 z ≈ 5e6 mm 超出 20 bit 位域（±524288 mm）。")
        print("       请改用 --origin-mode ref 或 auto。")
        return 3

    print("[4/5] 回读校验（模拟地面站解析端）…")
    verify = decode_and_verify(blob, records)

    args.out_dir.mkdir(parents=True, exist_ok=True)
    bin_path = args.out_dir / f"{args.stem}.bin"
    json_path = args.out_dir / f"{args.stem}.manifest.json"
    bin_path.write_bytes(blob)
    manifest = build_manifest(args.mat, cloud, origin_m, records, blob, meta, verify,
                              args.t0, args.snap_rate)
    json_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")

    print(f"[5/5] 写出：{_rel(bin_path)}（{len(blob)} B，{len(meta)} 包）")
    print(f"            {_rel(json_path)}")
    print(f"      回读一致：{verify['roundtrip_ok']}，同步字异常 {verify['sync_bad']}，"
          f"msg_len 异常 {verify['msg_len_bad']}")
    return 0 if verify["roundtrip_ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
