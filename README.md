# W 波段机载稀疏 MIMO-SAR 三维成像仿真

本项目为"W 波段机载毫米波测绘雷达"的三维成像仿真与报告工程，体制为
**下视稀疏 MIMO-SAR 三维成像**。

雷达直接测得的是回波时延与相位，而成像需同时确定目标在 **跨航迹向 $x$、方位向
$y$、距离向（斜距）$z$** 上的坐标；高度向 $h$ 不作为独立处理维，由斜距换算
（$h = H_p - z$）。全项目统一采用 **AMCS** 坐标约定，术语口径见 `GLOSSARY.md`。
仿真采用"**三维分维处理、再合成**"思路：

```
距离压缩（拍频维） → 跨航迹压缩（576 虚拟通道） → 方位压缩（SAR 快照维）
```

---

## 目录结构

```
w波段/
├─ README.md                        本说明
├─ GLOSSARY.md                      项目术语表（AMCS 坐标约定等唯一口径）
├─ .gitignore / .gitattributes      版本管理约定（大文件排除、行尾策略）
├─ .agents/                         Agent Skills（grilling / matlab-patterns / show-me …）
├─ src/                             MATLAB 仿真源码
│  ├─ imaging_simulation_matlab.m   三维成像仿真主脚本（第 1 版，理想模型）
│  ├─ imaging_simulation_matlab_v2.m 第 2 版（真实方位波束 + BP + 子孔径提取）
│  ├─ imaging_simulation_matlab_v3.m 第 3 版（按文献 AMCS 统一坐标约定）
│  ├─ imaging_simulation_matlab_v4.m 第 4 版（位姿补偿误差注入干净基线）
│  └─ sim2_mimo_20and15mm_test.m    布阵设计阵列仿真（24 发 24 收）
├─ tools/                           工程脚本
│  ├─ show_me_sim2_mimo.py          show-me 产物生成
│  └─ protocol/                     通信协议对接（接口校核 + 独立编码适配器）
├─ docs/                            项目文档与原始资料
│  └─ 通信协议/                     地面站↔机载计算盒子↔载荷 通信协议 ICD（本项目规定的通信格式）
├─ 文献/                            参考文献
└─ output/                          仿真输出与报告成品
   ├─ simulation_output_matlab/     第 1 版数值结果与图件
   ├─ simulation_output_matlab_v2/  第 2 版数值结果与图件
   ├─ simulation_output_matlab_v3/  第 3 版数值结果与图件
   ├─ simulation_output_matlab_v4/  第 4 版数值结果与图件（注入基线）
   ├─ show-me/                       /show-me 可视化产物
   └─ 仿真报告/                      报告正文、成品与构建工程
```

### `src/` — 仿真源码

| 文件 | 说明 |
|------|------|
| `imaging_simulation_matlab.m` | 三维成像仿真主脚本（第 1 版，理想模型）。按 `%%` 分节：参数设置 → 观测几何 → MIMO 跨航迹压缩 → SAR 方位压缩 → 三维合成 → 剖面与点扩展函数 → 保存结果 |
| `imaging_simulation_matlab_v2.m` | 三维成像仿真第 2 版：在理想模型上引入**真实方位波束**（照射区约 529 m ≫ 12 m 处理孔径）、双程 sinc² 方向图包络与球面波斜距，方位处理由 FFT 改为 BP，并对比"中心 12 m + Hann"与"全长等间隔抽取 769 点"两种子孔径提取方式 |
| `imaging_simulation_matlab_v3.m` | 三维成像仿真第 3 版：坐标约定改为文献 *LA-MIMO SAR Tomography*（TGRS 2022, §II-A）的 **AMCS**——**x 跨航迹/MIMO 阵列、y 方位向/SAR/沿航迹、z 距离向/斜距**；物理模型与数值结果同第 2 版。另新增**方位角度域支路**（斜视角 sec 迁移 RCMC + FFT 方位匹配滤波），与 BP 逐点对照：12 m 处理孔径内一致到 1e-9，全长 529 m 驻留差 5.5%（RD 型近似），并验证双程 sinc² 包络在 θ 域为纯乘性加权 |
| `imaging_simulation_matlab_v4.m` | 三维成像仿真第 4 版：**位姿补偿误差注入的干净基线**。物理模型、信号模型与数值结果与第 3 版一致，仅去掉版本演进叙述、统一为自洽的模型描述并把输出改到 v4 目录；§1 标出「平台几何真值（误差注入基线入口）」，误差注入模块待 wayfinder ticket 定层级后接入 |
| `sim2_mimo_20and15mm_test.m` | 方案 §7.1.3 / §10.1.2 布阵设计的阵列仿真（24 发 24 收），验证子阵波束宽度、阵元数与栅瓣抑制；含抽法1（现役，方案方法1）与抽法2（注释，方案方法2）两套布阵 |

五个脚本均为 **UTF-8 编码、LF 行尾**，代码逻辑与注释一致可读。

### `output/show-me/` — 版本演进可视化

`output/show-me/sim2_mimo_版本演进.html` 由 `.agents/skills/show-me` 技能产出（可视化规范：
时间线 / diff / 聚焦 HTML），展示 `sim2_mimo_20and15mm_test.m` 的版本演进：git 历史、
文件内部"现役/注释"阶段，以及抽法1/抽法2 两套布阵对比。需要复核或重新生成时，可运行
`tools/show_me_sim2_mimo.py`（现场重算并校验抽法1 == 方案表 6-2、抽法2 == 方案表 6-4）：

```bash
python tools/show_me_sim2_mimo.py
```

### `docs/` — 文档与资料

```
docs/毫米波线阵三维成像雷达详细方案设计（公开）.docx   项目总体设计方案
docs/毫米波线阵三维成像雷达详细方案设计（公开）.pdf    同上，PDF 版
docs/MinerU_markdown_毫米波线阵三维成像雷达详细方案设计（公开）_*.md
                                                     方案设计的 MinerU 提取稿
docs/W波段_作用距离20260107（公开）.xlsx             项目设计参数表
docs/MinerU_markdown_W波段_作用距离20260107（公开）_*.md
                                                     设计参数的 MinerU 提取稿
docs/三维成像仿真说明.md                             仿真的运行方法、模型说明与工程化取舍
docs/通信协议/                                       地面站↔机载计算盒子↔载荷 通信协议 ICD
                                                     见下方「通信协议与仿真的关系」
```

#### `docs/通信协议/` — 项目规定的通信格式（ICD）

收纳本项目**要求实现的对外通信格式**：地面站 ↔ 机载计算盒子 ↔ 载荷设备（LiDAR /
RADAR / CAMERA / EDGER）的接口控制文件与配套设计说明书（ZRZH 协议体系）。它是系统
集成/数据链层面的**接口契约**，与 `src/` 的成像算法仿真是同一项目的不同层次。

| 文件 | 说明 |
|------|------|
| `地面站与机载计算盒子通信协议设计.md` | 协议设计正文（ZRZH-GCS-PROTO-V1.0，V1.4），10 章，覆盖控制/状态/慢数据、快数据（L3 点云）、查询附章、可靠性与异常、旧版映射与示例报文 |
| `icd_zrzh_ground_api.h` | 地面站 ↔ 盒子帧结构（24 B 头 + 256 B 体，命令码 `0x40xx`） |
| `icd_zrzhprog_api.h` | 盒子 ↔ 载荷 ZRZH 原生协议（含 **RADAR `0x20xx`** 命令段与心跳结构） |
| `icd_zrzhdata_api.h` | 快数据（L3 点云 1328 B/包）与慢数据（IMU / GPS / 倾角仪）结构 |
| `README.md` | 目录内的文件清单、关键口径与使用须知 |

### 通信协议与仿真的关系

通信协议属于**数据链/系统集成层**，本次成像仿真是**信号处理层**，两者不互相依赖，
但在这两个接口上存在天然衔接：

- **输出侧**：仿真的三维点云结果，最终要按 `icd_zrzhdata_api.h` 的 L3 点云
  (`L3_PointPack_S`) 帧格式上送地面站——仿真的**坐标范围与量化精度**必须落在协议的
  位域（x/y 22 bit、z 20 bit，单位 mm）与帧长约束之内。
- **输入侧**：协议中的慢数据（IMU / GPS / 倾角仪，`icd_zrzhdata_api.h`）正是姿态
  补偿/运动补偿支路的数据来源；其**上送率与量化精度**决定了该支路可达的补偿效果。

因此当前阶段**不把协议逻辑并入成像仿真主链**（会把物理模型与链路实现耦合，且本项目
尚无实测数据可对照）；协议以「**只读接口契约 + 接口校核 + 独立编码适配器**」的方式
配合仿真，工具见 `tools/protocol/`。

### `tools/protocol/` — 通信协议对接（接口校核 + 独立编码适配器）

把 `docs/通信协议/` 的 ICD 与仿真结果接起来，**不改动仿真主脚本**：

| 脚本 | 作用 |
|------|------|
| `l3_icd.py` | ICD 编解码库。按字节复现 L3 快数据 / 慢数据 / ZRZH 心跳 / 地面站帧；自检 18 个结构体字节数与头文件 `static_assert`，并做 L3 点位 22/22/20 bit 的往返与越界检查 |
| `protocol_conformance_check.py` | 接口校核：仿真结果 × ICD 逐条对照，输出 PASS / WARN / FAIL 表 |
| `l3_pointcloud_encoder.py` | 独立编码适配器：点云 → `L3_PointPack_S` 字节流，并回读校验解码 == 编码 |

```bash
python tools/protocol/l3_icd.py                       # 结构体自检
python tools/protocol/protocol_conformance_check.py   # 接口校核（有 FAIL 时返回码非 0）
python tools/protocol/l3_pointcloud_encoder.py        # 编码 → output/protocol/*.bin + manifest
```

输入 `output/simulation_output_matlab_v3/第三版_长驻留子孔径提取结果.mat`；产物在
`output/protocol/`（由 `.mat` 重新生成，不入版本管理）。当前结果（1048 点 → 9 包 = 11952 B，
回读一致）为 **PASS 17 / WARN 7 / FAIL 0**，其中 7 项 WARN 是需联合体确认的接口项：
L3 的 z 必须用相对原点（绝对斜距超出 20 bit 位域约 9.5 倍）、`echo_tag`/`reflect` 语义未定义、
L3 头部 `chnl_num`/`unit_num` 等是 LiDAR 口径、L3 `msg_id` 无取值表、`msg_no` 16 bit 约 23.8 s
回绕、慢数据来源缺失、以及运动补偿所需的 < λ/16 = 0.200 mm 斜距精度必须由慢数据提供。
详见 `tools/protocol/README.md`。

### `文献/` — 参考文献

```
文献/文献推荐.md                              位姿补偿方向文献推荐（含元数据核对）
文献/W-band_MIMO_3D_imaging_TGRS2022.pdf      首选文献原文（TGRS 2022）
```

### `output/simulation_output_matlab/` — 仿真数值结果

| 文件 | 说明 |
|------|------|
| `三维分维处理结果.mat` | 三维体数据 `cube`、各维坐标轴、目标真值与定位误差等（v7.3，**体积大，未纳入版本管理**） |
| `仿真参数摘要.txt` | 波形、去斜、时序、分辨率与定位误差等参数摘要 |
| `01_*.png` ~ `10_*.png` | 早期版本（MIMO / SAR 分步成像）遗留图件，可忽略或删除 |
| `MIMO成像结果.mat`、`SAR成像结果.mat`、`三维成像结果.mat`、`汽车三维成像结果.mat` | 早期版本遗留数据，当前脚本不再生成 |

> **注意**：`.gitignore` 已排除 `simulation_output_matlab/*.mat`（合计约 386 MB，
> 其中 `三维分维处理结果.mat` 单个约 324 MB）。克隆仓库后运行一次主仿真即可重新生成，
> 无需人工获取；`仿真参数摘要.txt` 与 PNG 图件仍正常入库。

### `output/仿真报告/` — 报告正文、成品与构建工程

```
W 波段机载稀疏 MIMO-SAR 三维成像仿真报告.md   正式报告正文（Markdown 源，含公式逐行推导）
W波段机载稀疏MIMO-SAR三维成像仿真报告.docx     正式报告成品（Word，北航毕设格式）
w三维成像_仿真报告.md                          早期报告正文（分维处理版）
格式规定.md                                    北航毕业设计（论文）格式规定
毕设论文模板.doc                               北航毕设论文模板（排版参照）
├─ simulation_report/   仿真报告成品（HTML）与出图脚本
└─ report_build/        Markdown → docx 的自动排版工程
```

#### `output/仿真报告/simulation_report/`

| 文件 | 说明 |
|------|------|
| `仿真报告.html` | 仿真报告（单文件、图件内嵌），含参数分类、算法选择依据、结果分析、保真度评估与已知局限 |
| `公式逐行详解.html` | 分维处理版仿真公式的逐行详解（ELI5） |
| `make_report_figs.m` | 报告出图与数值汇总脚本（MATLAB，调用主仿真后导出图件） |
| `make_report_figs_array.py` | 阵列方向图与阵因子校验图（图 07~11，对应 `sim2` 脚本） |
| `make_report_figs_extra.py` | 补充分析图（图 04b、05、06），直接读取 `.mat` 体数据 |
| `figs/` | 报告用图件（`00_*` ~ `11_*`），由上述脚本生成 |
| `report_numbers.txt` | 报告正文引用的数值汇总（运行 `make_report_figs.m` 后生成） |

#### `output/仿真报告/report_build/`

Markdown → docx 的自动排版流水线，使报告符合《北航毕业设计（论文）格式规定》：

```
preprocess_v2.py  →  pandoc  →  postprocess_v2.py  →  validate_order.py
   清理/规范化        md→docx      版式重排             元素顺序校验
   frontmatter_v2.py  生成封面 / 书脊 / 任务书 / 声明 / 中英文摘要
   make_flowchart.py  生成三维分维处理仿真流程图
```

| 文件 | 说明 |
|------|------|
| `build_v2.py` | **当前使用**：一键构建正式报告 docx |
| `preprocess_v2.py` / `postprocess_v2.py` / `frontmatter_v2.py` / `validate_order.py` | 上述流水线各环节 |
| `make_flowchart.py` | 生成仿真流程图（`00_仿真流程图.png`） |
| `assets/` | 封面用校徽、校名图片 |
| `preprocess.py` / `postprocess.py` / `build_docx.py` | 早期报告的构建脚本，**已遗留**（源文件 `w三维成像_仿真报告_正式版.md` 已不存在） |

---

## 环境依赖

| 类别 | 依赖 | 用途 |
|------|------|------|
| 仿真 | MATLAB（实测 **R2022b**；用到 `exportgraphics`，需 R2020a+） | 主仿真、出图 |
| 出图 | Python 3 + `numpy`、`matplotlib`、`scipy` | 阵列/补充分析图（`make_report_figs_*.py`） |
| 出图 | Python 3 + `h5py` | 读取 v7.3 格式的 `.mat` 体数据 |
| 报告 | `pandoc`（实测 3.9.0.2） | Markdown → docx |
| 报告 | Python 3 + `python-docx`、`lxml` | docx 版式重排与校验 |
| 字体 | 宋体、黑体、Times New Roman（Linux/macOS 需有中文字体） | 图表与报告版式 |

---

## 运行仿真

**坐标约定（注意版本差异）**：主脚本 `src/imaging_simulation_matlab.m`（第 1 版）与第 2 版
仍用**旧约定**——`x` 为方位向（沿航迹，SAR 孔径）、`y` 为距离向（跨航迹，MIMO 阵元方向）、
`h` 为高度向；其中 `x`/`y` 与 AMCS 的 `y`/`x` **互换**，`h` 轴即 AMCS 的 `z`（斜距轴）。
第 3 版起统一为 **AMCS**（第 4 版沿用），全项目术语以 `GLOSSARY.md` 为准。

```matlab
cd('<项目根目录>/src');
imaging_simulation_matlab;
```

脚本直接打开 5 组 Figure 窗口，不主动导出 PNG：

1. 三维观测几何；
2. MIMO 阵列布阵与 TDMA 时序；
3. MIMO-SAR 三维融合点云（-10 dB 阈值，按高度着色，点大小随幅度）；
4. 三个维度分别的剖面；
5. 三维点扩展函数。

数值结果写入 **脚本所在目录**下的 `simulation_output_matlab/`：

- `三维分维处理结果.mat`：三维体数据 `cube`、各维坐标轴、目标真值与定位误差等；
- `仿真参数摘要.txt`：波形、去斜、时序、分辨率与定位误差等参数摘要。

### 运行 v3 / v4（AMCS 版）

```matlab
cd('<项目根目录>/src');
imaging_simulation_matlab_v3;   % 第 3 版：AMCS + 方位角度域支路
imaging_simulation_matlab_v4;   % 第 4 版：位姿补偿误差注入干净基线（数值同 v3）
```

两者用 `fileparts(mfilename('fullpath'))` 定位脚本目录，结果写入
`output/simulation_output_matlab_v3/`、`output/simulation_output_matlab_v4/`
（对应 `第三版_*` / `第四版_*` 的 `.mat` 与参数结论摘要），无需手工 `cd` 到项目根。

### 生成报告图件与数值

```matlab
cd('<项目根目录>/output/仿真报告/simulation_report');
make_report_figs;
```

该脚本调用一次主仿真（约 20 s），将 5 张图件导出到 `figs/`，并把报告正文引用的
数值写入 `report_numbers.txt`。

补充图件由 Python 脚本生成（需先有 `.mat` 结果）：

```bash
python output/仿真报告/simulation_report/make_report_figs_array.py
python output/仿真报告/simulation_report/make_report_figs_extra.py
```

### 构建正式报告 docx

```bash
python output/仿真报告/report_build/build_v2.py
```

输出 `output/仿真报告/W波段机载稀疏MIMO-SAR三维成像仿真报告.docx`
（流程：`preprocess_v2.py` → pandoc → `postprocess_v2.py` → `validate_order.py`）。

---

## 关键参数

源头数据见 `output/simulation_output_matlab/仿真参数摘要.txt`。

| 项目 | 取值 |
|------|------|
| 载频 / 带宽 / 脉宽 | 93.6 GHz / 800 MHz / 5 µs（LFM + 去斜） |
| 拍频采样 / 点数 | 200 MS/s / 1001 点（无模糊斜距窗 187.4 m） |
| 平台高度 / 速度 | 5000 m / 41.67 m/s |
| PRF / TDMA 时隙 | 66 kHz / 24（快照率 2750 Hz，快照 363.64 µs） |
| 阵列 | 24 发 × 24 收 → 576 等效相位中心（虚拟孔径 1.4975 m） |
| 方位合成孔径 / 快照数 | 12.0 m / 769（采样间隔 15.625 mm） |
| 数据立方体 | 576 通道 × 769 快照 × 1001 拍频采样 |
| 名义分辨率（方位向 $y$ / 跨航迹向 $x$ / 距离向 $z$） | 0.6673 m / 5.3471 m / 0.1874 m |
| 实测 -3 dB 宽度（同序：方位 / 跨航迹 / 距离） | 0.95 m / 7.60 m / 0.267 m（Hann 加权，展宽 ≈1.42） |
| 方案给出 0° 俯仰方向分辨率（俯仰向，即 AMCS 跨航迹向 $x$） | 6.6672 m |

---

## 版本管理约定

- **大文件不入库**：`simulation_output_matlab/*.mat`（约 386 MB）与
  `report_build/` 的构建产物（`out*.docx`、`report*.md`、`tags*.json`、`compare/`、
  `__pycache__/`）均已忽略，可由脚本重新生成。
- **行尾统一 LF**：见 `.gitattributes`。文本文件统一 LF，Office/PDF/图片/`.mat`
  等标记为二进制，避免 macOS 与 Windows(MATLAB) 之间反复改动行尾。
- **编码统一 UTF-8**：所有文本文件（含 MATLAB 源码与中文注释）均为 UTF-8。

---

## 已知问题（目录整理后待同步）

以下位置在目录重组（源码移入 `src/`、产物移入 `output/`）后仍按旧路径寻找文件，
直接运行会报错；修复前请按上一节的手工 `cd` 方式运行：

| 位置 | 问题 |
|------|------|
| `src/imaging_simulation_matlab.m` | 结果写入自身所在目录（现为 `src/simulation_output_matlab/`），而现有结果在 `output/simulation_output_matlab/` |
| `output/仿真报告/simulation_report/make_report_figs.m` | `cd` 到的是 `output/仿真报告/`（旧的项目根目录），找不到 `src/` 下的主脚本 |
| `output/仿真报告/simulation_report/make_report_figs_extra.py` | 从 `output/仿真报告/` 而非 `output/` 下查找 `.mat` |
| `docs/三维成像仿真说明.md` | 仍引用旧目录与 Windows 路径 |
