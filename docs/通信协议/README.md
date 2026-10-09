# 通信协议 ICD（ZRZH 协议体系）

本目录收纳本项目**规定的通信格式**：地面站 ↔ 机载计算盒子 ↔ 载荷设备（LiDAR / RADAR /
CAMERA / EDGER）的接口控制文件（ICD）与配套设计说明书。它是系统集成/数据链层面的
**接口规范**，与 `src/` 下的成像算法仿真属于同一机载测绘项目的不同层次。

> 定位：这是**要求实现的对外通信格式**，不是仿真产物。仿真侧引用它时，应把它当作只读的
> 外部接口契约，而不是需要修改的仿真代码。

## 文件清单

| 文件 | 层次 | 说明 |
|---|---|---|
| `地面站与机载计算盒子通信协议设计.md` | 说明书 | 协议设计正文（ZRZH-GCS-PROTO-V1.0，V1.4）。共 10 章：设计目标与范围、总体架构（分层/端口/复用结构）、控制·状态·慢数据协议、快数据（L3 点云）协议、查询服务附章、可靠性与异常处理、与旧版 `EDGE-01~05` 的映射、示例报文、联调验收、结论 |
| `icd_zrzh_ground_api.h` | 地面站 ↔ 盒子 | 地空链路帧结构（C++）。24 B 包头 `ZRZHGround_HEAD_S` + 256 B 包体联合体；命令码 `0x40xx`（`Config 0x4011` / `Prgstart 0x4031` / `Prgstop 0x403F` / `Ack 0x4091` / `Nack 0x409F`、盒子上报 `BoxHeartBeat 0x4121` / `DeviceStat 0x4122` / `DataStat 0x4123` / `Alarm 0x4130`）；目标设备枚举 `EDGER / LiDAR / RADAR / CAMERA`；状态机 `NULL/IDLE/INIT/Ready/PROG/ACTN/STOP/ERROR`。所有结构体以 `static_assert` 锁定字节数 |
| `icd_zrzhprog_api.h` | 盒子 ↔ 载荷 | 载荷侧 ZRZH 原生协议。载荷默认 IP `192.168.20.10/20/30/50`（LiDAR/RADAR/CAMERA/EDGER）与包标记 `A7C7A5C / B7C7A5C / C7C7A5C / D7C7A5C`；命令码按设备分段（`0x00xx` 通用、`0x10xx` LiDAR、**`0x20xx` RADAR**、`0x30xx` CAMERA），段内统一为 `Config / ReInit / HrtBeat / LidMeta / Prgstart / Prgtune / Prgstop`；定义心跳 `ZRZH_HeartBeat_S`、`ZRZHSensor_CMDRPT_S` 命令/回报帧 |
| `icd_zrzhdata_api.h` | 快/慢数据 | 公共报文头 `Sensor_DataHeader_S`（同步字 `0xFFEE`、msg_id/len/no、100 MHz 时戳）。**快数据**：L3 点云 `L3_PointPack_S` = 16 B 头 + 32 B `L3_Pack_Header_S` + 128×10 B 点（x/y/z 位域、单位 mm、反射率、回波/置信度），共 1328 B/包。**慢数据**：`SLOW_COMMON_DATAOUT_S` 联合体，承载 IMU、GPS、倾角仪 |

## 关键口径

- **通道语义对齐 ZRZH，地面侧端口独立**。地面侧默认端口组：`UDP 2113`（控制与状态主通道）、
  `2114`（快数据 / L3 点云）、`2115`（慢数据 / IMU·倾角仪）、`2116`（GNSS）、`2117`（心跳）、
  `2130`（告警，以实现为准）、`TCP 8080`（查询服务，可选）。载荷侧仍用 ZRZH 原生
  `2013~2017/2030`，两侧不共用端口，避免机载盒子内的 socket 绑定冲突与抓包歧义。
- **控制完成判据为「最新状态反显 + 人工判断」**，`cmd_isask`（ACK 关联）只作辅助，
  不对业务成功构成强约束。
- **帧结构原生复用 ZRZH**，业务层只补充地面站关心的会话、任务关联、异常与展示语义；
  查询服务单列附章，故障不影响实时链路。

## 使用须知

- 三份 `.h` 是**从更大协议头文件集中摘出的片段**，不自洽：
  `icd_zrzhprog_api.h` 的 `COMMAND_BODY_U` 引用了未在本目录定义的
  `SNRRPT_TIMEPOS_S`、`Sensor_Heartbeat_S`、`Sensor_Programer_S`、`ZRZH_ID_E`。
  作为**字段与语义参考**使用，直接编译需补齐这些类型。
- 文档依据的 `zrzh_protocol_design.md`、《灾害测绘数据处理与指挥调度系统设计说明书 V2.0》、
  「全链路 V2」、联合体确认清单等**不在本仓库内**，因此本目录内容无法在仓库内自洽校验，
  修改前应先取得这些上游文件。
- 与仿真代码的关系见根目录 `README.md` 的「通信协议与仿真的关系」一节。
