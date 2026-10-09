#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""L3 快数据 / 慢数据 / ZRZH 心跳 / 地面站帧的 ICD 编解码库（纯标准库，无第三方依赖）。

事实源为 docs/通信协议/ 下的三份头文件，本模块只做「按字节复现结构」，不引入新材料：

    icd_zrzhdata_api.h     快数据 L3 点云（Sensor_DataHeader_S / L3_Pack_Header_S /
                           L3_Chnl_Point_S / L3_PointPack_S）、慢数据
                           （L1IMU_S / GPSINFO_S / Inclinometer_S / SLOW_COMMON_DATAOUT_S）
    icd_zrzhprog_api.h     ZRZH 心跳（ZRZH_HeartBeat_S）
    icd_zrzh_ground_api.h  地面站↔盒子帧（ZRZHGround_HEAD_S / _Ack_S / _DeviceStat_S /
                           _DataStat_S / _Alarm_S / _CtrlReq_S / _MSG_S）、Sensor_Statistic_S

约定与假设（写成代码是为了可复现，不是为了改变协议）：

  * 全部小端；`#pragma pack(2)` 下本模块涉及的结构无隐式填充，故用显式 `<` 结构体格式；
  * L3 点位 `int64_t x:22; y:22; z:20` 共 8 字节，按 GCC/MSVC 惯例从低位起紧邻分配并做
    符号扩展：x→bit[0:22)、y→bit[22:44)、z→bit[44:64)。本模块用显式位移实现，
    并在 `pack_l3_point` / `unpack_l3_point` 上做边界与往返自检；
  * 结构体字节数在 `self_test()` 中与头文件的 `static_assert` 逐条比对。

命令行自检：python tools/protocol/l3_icd.py
"""
from __future__ import annotations

import struct
import zlib

# ============================================================
# 1. 常量：与头文件、设计文档口径一致
# ============================================================

SYNC_WORD_L3 = 0xFFEE                 # Sensor_DataHeader_S.sync_word
HEART_PKG_FLAG = 0xE4E3E2E1           # ZRZH_HeartBeat_S.pckg_flag
GROUND_SYNC = b"D7C7A5C\x00"          # EDGER_PACK_MARK[8]（地面站↔盒子）

# 地面侧默认端口（文档 §2.2）
PORT_GROUND_CTRL_STAT = 2113          # 控制与状态主通道
PORT_GROUND_FAST = 2114               # LiDAR L3 点云快数据
PORT_GROUND_SLOW = 2115               # IMU / 倾角仪慢数据
PORT_GROUND_GNSS = 2116               # GPS / GNSS
PORT_GROUND_HEART = 2117              # 心跳
PORT_GROUND_ALARM = 2130              # 告警（以实现为准）
PORT_GROUND_QUERY = 8080              # 查询服务（TCP，可选）

# 载荷侧默认端口（icd_zrzhprog_api.h）：与地面侧刻意分离
PORT_PAYLOAD_MESG = 2013
PORT_PAYLOAD_FAST = 2014
PORT_PAYLOAD_SLOW = 2015
PORT_PAYLOAD_GNSS = 2016
PORT_PAYLOAD_HEART = 2017

# L3 快数据布局
L3_HEADER_BYTES = 16                  # Sensor_DataHeader_S
L3_PACK_HEADER_BYTES = 32             # L3_Pack_Header_S
L3_POINT_BYTES = 10                   # L3_Chnl_Point_S
L3_POINTS_PER_PACK = 128              # L3PACK_POINTS_NUM
L3_PACK_BYTES = 1328                  # L3_PointPack_S = 16 + 32 + 128*10

# L3 点位位域（单位 mm）
L3_POINT_X_BITS, L3_POINT_X_SHIFT = 22, 0
L3_POINT_Y_BITS, L3_POINT_Y_SHIFT = 22, 22
L3_POINT_Z_BITS, L3_POINT_Z_SHIFT = 20, 44
L3_POINT_X_LIMIT_MM = 1 << (L3_POINT_X_BITS - 1)      # ±2_097_152 mm = ±2097.152 m
L3_POINT_Y_LIMIT_MM = 1 << (L3_POINT_Y_BITS - 1)
L3_POINT_Z_LIMIT_MM = 1 << (L3_POINT_Z_BITS - 1)      # ±524_288 mm = ±524.288 m

# 心跳设备类型 / 状态机（Ground 头里给的是地面站视角枚举）
ZRZH_TARGET_DEVICE = {"EDGER": 0x0001, "LiDAR": 0x0002, "RADAR": 0x0003, "CAMERA": 0x0004}
ZRZH_DEVICE_NAME = {v: k for k, v in ZRZH_TARGET_DEVICE.items()}

SCADA_STATE_NAME = {
    0: "NULL", 1: "IDLE", 2: "INIT", 3: "Ready", 4: "PROG", 5: "ACTN", 9: "STOP", 10: "ERROR",
}

# ============================================================
# 2. 结构体格式（显式小端、无隐式填充）
# ============================================================

_FMT_SENSOR_HEADER = "<HHHHQ"                 # sync/msg_id/msg_len/msg_no + (clock|utime)
_FMT_L3_PACK_HEADER = "<IHH B3s ff BB 6s BB H"
_FMT_L3_POINT = "<BBQ"                        # echo_tag/reflect + (x|y|z) 位域
_FMT_L1IMU = "<ffffffffffff"                  # 12 x float
_FMT_GPS = "<ffff"                            # 4 x float
_FMT_INCLINO = "<fff"                         # 3 x float
_FMT_HEARTBEAT = "<IIHHIHHHHHHIIIIIIfffffHHQQ8s"
_FMT_GROUND_HEAD = "<8sIHHHHI"
_FMT_GROUND_CTRLREQ = "<HHHHHH244s"
_FMT_GROUND_ACK = "<HHHHHH"
_FMT_SENSOR_STAT = "<HHHffffffffff"
_FMT_GROUND_DEVSTAT = "<HHHHHHIQ"
_FMT_GROUND_ALARM = "<HHHHQ240s"


def _sign_extend(value: int, bits: int) -> int:
    """把 value 的低 bits 位按二补码解释为有符号整数。"""
    mask = 1 << (bits - 1)
    return (value ^ mask) - mask


def _check_range(name: str, value: int, limit_mm: int, bits: int) -> None:
    if not (-limit_mm <= value < limit_mm):
        raise ValueError(
            f"L3 点位 {name} = {value} mm 超出 {bits} bit 位域量程 "
            f"[{-limit_mm}, {limit_mm - 1}] mm（±{limit_mm / 1000.0:.3f} m）"
        )


# ------------------------------------------------------------
# 2.1 公共报文头 Sensor_DataHeader_S（16 B）
# ------------------------------------------------------------

def pack_sensor_header(msg_id: int, msg_no: int, msg_len: int, time_u64: int) -> bytes:
    """msg_len = body 长度（不含本头）；time_u64 为 clock_stamp 或 utime_stamp。"""
    return struct.pack(_FMT_SENSOR_HEADER, SYNC_WORD_L3, msg_id & 0xFFFF, msg_len & 0xFFFF,
                       msg_no & 0xFFFF, time_u64 & 0xFFFFFFFFFFFFFFFF)


def unpack_sensor_header(buf: bytes) -> dict:
    sync_word, msg_id, msg_len, msg_no, time_u64 = struct.unpack(_FMT_SENSOR_HEADER, buf[:L3_HEADER_BYTES])
    return {
        "sync_word": sync_word,
        "msg_id": msg_id,
        "msg_len": msg_len,
        "msg_no": msg_no,
        "clock_stamp": time_u64,
        "utime_stamp": time_u64,
        "utime_sec": time_u64 >> 32,          # Byte7~4 为 s
        "utime_nsec": time_u64 & 0xFFFFFFFF,  # Byte3~0 为 ns
    }


def utime_stamp_encode(sec: int, nsec: int) -> int:
    """unix 时间 → utime_stamp（高 4 字节 s，低 4 字节 ns）。"""
    return ((sec & 0xFFFFFFFF) << 32) | (nsec & 0xFFFFFFFF)


# ------------------------------------------------------------
# 2.2 L3 点位 L3_Chnl_Point_S（10 B）
# ------------------------------------------------------------

def pack_l3_point(echo_tag: int, reflect: int, x_mm: int, y_mm: int, z_mm: int) -> bytes:
    _check_range("x", x_mm, L3_POINT_X_LIMIT_MM, L3_POINT_X_BITS)
    _check_range("y", y_mm, L3_POINT_Y_LIMIT_MM, L3_POINT_Y_BITS)
    _check_range("z", z_mm, L3_POINT_Z_LIMIT_MM, L3_POINT_Z_BITS)
    word = (((x_mm & ((1 << L3_POINT_X_BITS) - 1)) << L3_POINT_X_SHIFT)
            | ((y_mm & ((1 << L3_POINT_Y_BITS) - 1)) << L3_POINT_Y_SHIFT)
            | ((z_mm & ((1 << L3_POINT_Z_BITS) - 1)) << L3_POINT_Z_SHIFT))
    return struct.pack(_FMT_L3_POINT, echo_tag & 0xFF, reflect & 0xFF, word)


def unpack_l3_point(buf: bytes) -> dict:
    echo_tag, reflect, word = struct.unpack(_FMT_L3_POINT, buf[:L3_POINT_BYTES])
    return {
        "echo_tag": echo_tag,
        "echo_no": (echo_tag >> 4) & 0x0F,     # bit7:4 回波号
        "confidence": echo_tag & 0x0F,         # bit3:0 置信度
        "reflect": reflect,
        "x_mm": _sign_extend((word >> L3_POINT_X_SHIFT) & ((1 << L3_POINT_X_BITS) - 1), L3_POINT_X_BITS),
        "y_mm": _sign_extend((word >> L3_POINT_Y_SHIFT) & ((1 << L3_POINT_Y_BITS) - 1), L3_POINT_Y_BITS),
        "z_mm": _sign_extend((word >> L3_POINT_Z_SHIFT) & ((1 << L3_POINT_Z_BITS) - 1), L3_POINT_Z_BITS),
    }


# ------------------------------------------------------------
# 2.3 L3 包 L3_PointPack_S（1328 B）
# ------------------------------------------------------------

def pack_l3_pack(msg_id: int, msg_no: int, points_mm, t_offset: int = 0, fire_itval: int = 0,
                 temp_sens: int = 0, echo_mode: int = 0, s_angle_deg: float = 0.0,
                 z_angle_deg: float = 0.0, mirror_id: int = 0, unit_id_first: int = 0,
                 chnl_num: int = 1, unit_num: int = 1) -> bytes:
    """points_mm: 可迭代的 (echo_tag, reflect, x_mm, y_mm, z_mm)，最多 L3_POINTS_PER_PACK 个。"""
    pts = list(points_mm)
    if len(pts) > L3_POINTS_PER_PACK:
        raise ValueError(f"单包最多 {L3_POINTS_PER_PACK} 点，收到 {len(pts)}")
    body = struct.pack(
        _FMT_L3_PACK_HEADER,
        t_offset & 0xFFFFFFFF, fire_itval & 0xFFFF, temp_sens & 0xFFFF,
        echo_mode & 0xFF, b"\x00" * 3,
        float(s_angle_deg), float(z_angle_deg),
        mirror_id & 0xFF, unit_id_first & 0xFF, b"\x00" * 6,
        chnl_num & 0xFF, unit_num & 0xFF, len(pts) & 0xFFFF,
    )
    body += b"".join(pack_l3_point(*p) for p in pts)
    body += b"\x00" * ((L3_POINTS_PER_PACK - len(pts)) * L3_POINT_BYTES)  # 未用点位补零
    assert len(body) == L3_PACK_HEADER_BYTES + L3_POINTS_PER_PACK * L3_POINT_BYTES
    head = pack_sensor_header(msg_id, msg_no, len(body), 0)   # 时戳由调用方回填
    return head + body


def unpack_l3_pack(buf: bytes) -> dict:
    assert len(buf) == L3_PACK_BYTES, f"L3 包应为 {L3_PACK_BYTES} 字节，收到 {len(buf)}"
    head = unpack_sensor_header(buf)
    (t_offset, fire_itval, temp_sens, echo_mode, _r1, s_angle, z_angle,
     mirror_id, unit_id_first, _r2, chnl_num, unit_num, point_num) = struct.unpack(
        _FMT_L3_PACK_HEADER, buf[L3_HEADER_BYTES:L3_HEADER_BYTES + L3_PACK_HEADER_BYTES])
    pts = []
    base = L3_HEADER_BYTES + L3_PACK_HEADER_BYTES
    for i in range(point_num):
        pts.append(unpack_l3_point(buf[base + i * L3_POINT_BYTES: base + (i + 1) * L3_POINT_BYTES]))
    head.update({
        "t_offset": t_offset, "fire_itval": fire_itval, "temp_sens": temp_sens,
        "echo_mode": echo_mode, "s_angle_deg": s_angle, "z_angle_deg": z_angle,
        "mirror_id": mirror_id, "unit_id_first": unit_id_first,
        "chnl_num": chnl_num, "unit_num": unit_num, "point_num": point_num, "points": pts,
    })
    return head


def with_timestamp(pack: bytes, time_u64: int) -> bytes:
    """把 8 字节 clock_stamp 回填进已打包的 L3 包（头内偏移 8）。"""
    return pack[:8] + struct.pack("<Q", time_u64 & 0xFFFFFFFFFFFFFFFF) + pack[16:]


# ------------------------------------------------------------
# 2.4 慢数据
# ------------------------------------------------------------

def pack_imu(msg_no: int, accel, gyro, rpy, mag, clock_stamp: int = 0) -> bytes:
    body = struct.pack(_FMT_L1IMU, *accel, *gyro, *rpy, *mag)
    return pack_sensor_header(0, msg_no, len(body), clock_stamp) + body


def pack_gps(msg_no: int, lon: float, lat: float, speed: float, az_deg: float, clock_stamp: int = 0) -> bytes:
    body = struct.pack(_FMT_GPS, lon, lat, speed, az_deg)
    return pack_sensor_header(0, msg_no, len(body), clock_stamp) + body


def pack_inclinometer(msg_no: int, roll: float, pitch: float, yaw: float, clock_stamp: int = 0) -> bytes:
    body = struct.pack(_FMT_INCLINO, roll, pitch, yaw)
    return pack_sensor_header(0, msg_no, len(body), clock_stamp) + body


# ------------------------------------------------------------
# 2.5 ZRZH 心跳（100 B）
# ------------------------------------------------------------

def pack_heartbeat(pckg_numb: int, edev_type: int, scada_stat: int, clock_count: int,
                   opsys_time: int, **kw) -> bytes:
    return struct.pack(
        _FMT_HEARTBEAT,
        HEART_PKG_FLAG, pckg_numb & 0xFFFFFFFF,
        edev_type & 0xFFFF, kw.get("esub_model", 0) & 0xFFFF,
        kw.get("reserved_1", 0) & 0xFFFFFFFF,
        kw.get("hrtbt_msec", 1000) & 0xFFFF, scada_stat & 0xFFFF, 0,
        kw.get("edata_flow", 0) & 0xFFFF, kw.get("epack_form", 0) & 0xFFFF,
        kw.get("epack_size", 0) & 0xFFFF,
        *[kw.get(f"reserved_{i}", 0) & 0xFFFFFFFF for i in range(3, 8)],
        kw.get("digital_temp", 0) & 0xFFFFFFFF,
        float(kw.get("apd_temp", 0.0)), float(kw.get("core_temp", 0.0)), float(kw.get("snr_temp", 0.0)),
        float(kw.get("hemi_snra", 0.0)), float(kw.get("hemi_snrb", 0.0)),
        kw.get("lifeTime", 0) & 0xFFFF, 0,
        clock_count & 0xFFFFFFFFFFFFFFFF, opsys_time & 0xFFFFFFFFFFFFFFFF, b"\x00" * 8,
    )


def unpack_heartbeat(buf: bytes) -> dict:
    v = struct.unpack(_FMT_HEARTBEAT, buf[:100])
    return {
        "pckg_flag": v[0], "pckg_numb": v[1], "edev_type": v[2], "esub_model": v[3],
        "hrtbt_msec": v[6], "scada_stat": v[7], "edata_flow": v[9], "epack_form": v[10],
        "epack_size": v[11], "digital_temp": v[17], "apd_temp": v[18], "core_temp": v[19],
        "snr_temp": v[20], "hemi_snra": v[21], "hemi_snrb": v[22], "lifeTime": v[23],
        "clock_count": v[25], "opsys_time": v[26],
    }


# ------------------------------------------------------------
# 2.6 地面站↔盒子帧
# ------------------------------------------------------------

def pack_ground_head(cmd_id: int, req_id: int, body_size: int, check_sum: int = 0) -> bytes:
    return struct.pack(_FMT_GROUND_HEAD, GROUND_SYNC, cmd_id & 0xFFFFFFFF, req_id & 0xFFFF,
                       0, 24, body_size & 0xFFFF, check_sum & 0xFFFFFFFF)


def pack_ground_msg(cmd_id: int, req_id: int, body: bytes) -> bytes:
    """body 有效长度必须 <= 256；check_sum = CRC32(body[:body_size])，尾部零补齐到固定 256 B。"""
    n = len(body)
    if n > 256:
        raise ValueError(f"地面站包体最多 256 字节，收到 {n}")
    padded = body + b"\x00" * (256 - n)          # 联合体固定 256 B，body_size 记有效长度
    head = pack_ground_head(cmd_id, req_id, n, zlib.crc32(body) & 0xFFFFFFFF)
    return head + padded


def unpack_ground_msg(buf: bytes) -> dict:
    sync, cmd_id, req_id, _rsv, head_size, body_size, check_sum = struct.unpack(
        _FMT_GROUND_HEAD, buf[:24])
    body = buf[24:24 + 256]
    return {
        "sync_ok": sync == GROUND_SYNC, "cmd_id": cmd_id, "req_id": req_id,
        "head_size": head_size, "body_size": body_size, "check_sum": check_sum,
        "crc_ok": (zlib.crc32(body[:body_size]) & 0xFFFFFFFF) == check_sum,
        "body": body,
    }


def pack_ground_ack(ground_id: int, target_device: int, ack_state: int, reject_reason: int = 0,
                    box_stat: int = 0) -> bytes:
    return struct.pack(_FMT_GROUND_ACK, ground_id & 0xFFFF, target_device & 0xFFFF,
                       ack_state & 0xFFFF, reject_reason & 0xFFFF, box_stat & 0xFFFF, 0)


def pack_sensor_statistic(scada_stat: int, intens_min: int, intens_max: int, ranges_min: float,
                          ranges_max: float, f_atg: float, f_div: float, temp_snr: float,
                          temp_core: float, hemi_a: float, hemi_b: float, data_rate: float,
                          data_volumn: float) -> bytes:
    """data_rate 单位 MB/s，data_volumn 单位 MB（按设计文档口径）。"""
    return struct.pack(_FMT_SENSOR_STAT, scada_stat & 0xFFFF, intens_min & 0xFFFF,
                       intens_max & 0xFFFF, ranges_min, ranges_max, f_atg, f_div,
                       temp_snr, temp_core, hemi_a, hemi_b, data_rate, data_volumn)


def pack_ground_data_stat(target_device: int, stat: bytes) -> bytes:
    return struct.pack("<HH", target_device & 0xFFFF, 0) + stat


# ============================================================
# 3. 自检：与头文件 static_assert 逐条比对 + 位域往返
# ============================================================

# 来自 icd_zrzh_ground_api.h 的 static_assert 与 icd_zrzhdata_api.h 的注释尺寸
EXPECTED_SIZES = {
    "Sensor_DataHeader_S": (L3_HEADER_BYTES, struct.calcsize(_FMT_SENSOR_HEADER)),
    "L3_Pack_Header_S": (L3_PACK_HEADER_BYTES, struct.calcsize(_FMT_L3_PACK_HEADER)),
    "L3_Chnl_Point_S": (L3_POINT_BYTES, struct.calcsize(_FMT_L3_POINT)),
    "L3_PointPack_S": (L3_PACK_BYTES, L3_HEADER_BYTES + L3_PACK_HEADER_BYTES
                       + L3_POINTS_PER_PACK * L3_POINT_BYTES),
    "L1IMU_S": (48, struct.calcsize(_FMT_L1IMU)),
    "GPSINFO_S": (16, struct.calcsize(_FMT_GPS)),
    "Inclinometer_S": (12, struct.calcsize(_FMT_INCLINO)),
    "SLOW_COMMON_DATAOUT_S": (64, L3_HEADER_BYTES + struct.calcsize(_FMT_L1IMU)),
    "ZRZH_HeartBeat_S": (100, struct.calcsize(_FMT_HEARTBEAT)),
    "ZRZHGround_HEAD_S": (24, struct.calcsize(_FMT_GROUND_HEAD)),
    "ZRZHGround_CtrlReq_S": (256, struct.calcsize(_FMT_GROUND_CTRLREQ)),
    "ZRZHGround_Ack_S": (12, struct.calcsize(_FMT_GROUND_ACK)),
    "Sensor_Statistic_S": (46, struct.calcsize(_FMT_SENSOR_STAT)),
    "ZRZHGround_DeviceStat_S": (24, struct.calcsize(_FMT_GROUND_DEVSTAT)),
    "ZRZHGround_DataStat_S": (50, 2 + 2 + struct.calcsize(_FMT_SENSOR_STAT)),
    "ZRZHGround_Alarm_S": (256, struct.calcsize(_FMT_GROUND_ALARM)),
    "ZRZHGround_BODY_U": (256, 256),
    "ZRZHGround_MSG_S": (280, 24 + 256),
}


def self_test(verbose: bool = True) -> bool:
    """结构体尺寸 + L3 位域往返/边界自检。返回是否全部通过。"""
    ok = True
    for name, (expect, got) in EXPECTED_SIZES.items():
        good = expect == got
        ok &= good
        if verbose:
            print(f"  [{'OK ' if good else 'BAD'}] {name:<24} 期望 {expect:>4} B，实际 {got:>4} B")

    # 位域往返：含零、±1、各字段极值
    lim_x, lim_y, lim_z = L3_POINT_X_LIMIT_MM, L3_POINT_Y_LIMIT_MM, L3_POINT_Z_LIMIT_MM
    cases = [(0, 0, 0), (1, 1, 1), (-1, -1, -1),
             (lim_x - 1, lim_y - 1, lim_z - 1), (-lim_x, -lim_y, -lim_z),
             (1234567, -765432, 524287), (-2097152, 2097151, -524288)]
    for x, y, z in cases:
        back = unpack_l3_point(pack_l3_point(0b0001_1010, 0xAB, x, y, z))
        good = (back["x_mm"], back["y_mm"], back["z_mm"]) == (x, y, z) and \
            back["echo_no"] == 1 and back["confidence"] == 0xA and back["reflect"] == 0xAB
        ok &= good
        if verbose and not good:
            print(f"  [BAD] 位域往返 {x},{y},{z} -> {back}")
    # 越界必须报错
    for bad in [(lim_x, 0, 0), (0, lim_y, 0), (0, 0, lim_z)]:
        try:
            pack_l3_point(0, 0, *bad)
            ok = False
            if verbose:
                print(f"  [BAD] 越界未报错：{bad}")
        except ValueError:
            pass
    if verbose:
        print(f"  [{'OK ' if ok else 'BAD'}] L3 位域往返与边界（{len(cases)} 组 + 3 组越界）")
    return bool(ok)


if __name__ == "__main__":
    print("l3_icd 自检：结构体字节数 vs 头文件 static_assert，L3 位域往返")
    sys_ok = self_test()
    print("结果：", "全部通过" if sys_ok else "存在不一致")
    raise SystemExit(0 if sys_ok else 1)
