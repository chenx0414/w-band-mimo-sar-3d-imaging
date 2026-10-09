# 通信协议对接工具（接口校核 + 独立编码适配器）

本目录把 `docs/通信协议/` 的 ICD 与 `src/` 的成像仿真结果接起来，**不修改仿真主脚本**，
只做两件事：

| 脚本 | 作用 |
|---|---|
| `l3_icd.py` | ICD 编解码库。按字节复现 L3 快数据 / 慢数据 / ZRZH 心跳 / 地面站帧，`self_test()` 把 18 个结构体的字节数与头文件 `static_assert` 逐条比对，并对 L3 的 22/22/20 bit 点位做往返与越界检查 |
| `protocol_conformance_check.py` | **接口校核**。把仿真结果与该 ICD 逐条对照，输出 PASS / WARN / FAIL 表；WARN 即"需联合体确认的接口项" |
| `l3_pointcloud_encoder.py` | **独立编码适配器**。把点云按 `L3_PointPack_S` 打包成字节流，回读校验解码结果 == 编码输入 |

校核脚本复用的就是适配器里的 `extract_pointcloud()` / `origin_for()` / `points_to_records()`，
所以「校核的就是真正编码的口径」，不存在两份实现漂移。

## 运行

```bash
python tools/protocol/l3_icd.py                          # 结构体自检
python tools/protocol/protocol_conformance_check.py      # 接口校核（返回码非 0 表示有 FAIL）
python tools/protocol/l3_pointcloud_encoder.py           # 编码 → .bin + .manifest.json
```

输入依赖 `output/simulation_output_matlab_v3/第三版_长驻留子孔径提取结果.mat`
（由 `src/imaging_simulation_matlab_v3.m` 生成，v7.3 / HDF5）。
产物写入 `output/protocol/`，可从 `.mat` 重新生成，不入版本管理。

## 编码口径（本适配器采用的约定）

| 项 | 取值 | 依据 |
|---|---|---|
| 点云来源 | `cube_a1`（方案 1，12 m 处理孔径），-10 dB 阈值、幅度降序 | 与报告图 03「三维强散射点云」同口径 |
| 坐标原点 | `ref`：x=y=0，z=R_ref=5000 m（去斜参考斜距） | 与仿真 AMCS 口径 `z = R_ref + dR` 一致；**绝对 z 会溢出 L3 的 20 bit 位域**，见 A4 |
| 量化 | 坐标 1 mm；reflect = 幅度 8 bit 映射 -50~0 dB；echo_tag 高 4 bit 回波号=1、低 4 bit 置信度=幅度 4 bit | 头文件只给了字段宽度，未给映射，此为占位口径，见 A7 |
| 分帧 | 128 点/包，1328 B/包，按幅度降序切分 | `L3_PACK_POINTS_NUM` |
| 时戳 | 100 MHz 绝对时间一次取整（避免逐帧累加抖动） | `Sensor_DataHeader_S.clock_stamp` |

`--origin-mode absolute` 会按预期报错（z ≈ 5×10⁶ mm 超出 20 bit ±524.288 m），用于复现校核结论。

## 本次校核结果（v3，-10 dB）

输入：`第三版_长驻留子孔径提取结果.mat`，1048 点 → 9 包 = 11952 B，回读一致。
**PASS 17，WARN 7，FAIL 0。**

需要联合体确认的 7 项 WARN：

| 编号 | 项 | 说明 |
|---|---|---|
| A4 | L3 点位 z 必须用相对原点 | 绝对 z ∈ [4996592, 4997590] mm，超出 20 bit 位域约 9.5 倍 |
| A7 | `echo_tag` / `reflect` 语义 | 头文件未定义雷达点云的映射口径 |
| B5 | L3 头部字段口径 | `chnl_num` / `unit_num` / `echo_mode` / `mirror_id` 是 LiDAR(ICF/CK/DOME) 口径，雷达点云无对应语义 |
| B6 | L3 `msg_id` 取值 | `icd_zrzhdata_api.h` 未给出 L3 的取值表 |
| C3 | `msg_no` 16 bit 回绕 | 每快照 1 包时约 23.83 s 回绕一次，接收端须按模 65536 处理 |
| D2 | 慢数据来源 | 本次仿真未产生 IMU/GPS/倾角仪序列，慢数据链路无数据可校核 |
| D3 | 运动补偿精度需求 | λ/8 相位判据 → 双程斜距误差需 < λ/16 = 0.200 mm；实测时须由慢数据提供该精度 |

已通过的要点：结构体字节数全部对齐头文件；点云 → 9 包；L3 包 1356 B ≤ MTU 无需 IP 分片；
连续上送 3.652 MB/s 在 `data_rate`(float) 可表示；100 MHz 时戳 64 bit 不回绕；
地面站 DataStat 帧（280 B，CRC32）pack/unpack 往返一致且可检出 1 bit 错误；
地面侧端口 2113~2117 与载荷侧 2013~2017 不重叠。

## 与仿真主链的关系

这层**刻意独立于 MATLAB 仿真主脚本**：仿真只输出体数据，适配器把它翻译成链路字节流。
好处是没有地面站硬件也能离线验证解析端，且成像误差与格式误差在报告里分得开。
进入实测数据阶段后，链路验证应另起独立的链路仿真，而不是改动成像仿真。
