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
│  ├─ imaging_simulation_matlab_v5.m 第 5 版（两叉架构「三口径」对比，MVP）
│  ├─ design_antialias_azimuth.m    机上抗混叠窗型×窗长设计（v5 续作）
│  ├─ Sim_2Steps_Sar.m              复现主任仿真（全孔径 / 粗图 / 二次合成）
│  ├─ proto_two_branch.m            两叉架构本项目参数原型
│  ├─ proto_azimuth_two_step.m      沿航迹两步首轮原型
│  └─ sim2_mimo_20and15mm_test.m    布阵设计阵列仿真（24 发 24 收）
├─ tools/                           工程脚本
│  ├─ show_me_sim2_mimo.py          show-me 产物生成
│  ├─ show_me_azimuth_two_step.py   沿航迹两步机理页生成（数据：output/show-me/data/）
│  ├─ show_me_azimuth_two_step.template.html  同上模板
│  ├─ show_me_charts.py             **共享渲染库**（SVG 图表 + 数据表 + CSV 装载）
│  ├─ show_me_two_branch_report.py  **两叉架构研究报告生成**（连续阅读版）
│  ├─ show_me_two_branch.template.html        同上模板（正文与版式）
│  ├─ show_me_two_branch_deck.py    **两叉架构阶段汇报生成**（翻页发布会版）
│  ├─ show_me_two_branch_deck.template.html   同上模板（幻灯片版式与翻页脚本）
│  ├─ show_me_reading_map.py        **show-me 阅读地图生成**（产物索引 + 勘误表）
│  ├─ show_me_reading_map.template.html       同上模板（版式与过滤/已读脚本）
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
   │  └─ data/                       报告用 CSV（由 v5 导出）
   └─ 仿真报告/                      报告正文、成品与构建工程
```

### `src/` — 仿真源码

| 文件 | 说明 |
|------|------|
| `imaging_simulation_matlab.m` | 三维成像仿真主脚本（第 1 版，理想模型）。按 `%%` 分节：参数设置 → 观测几何 → MIMO 跨航迹压缩 → SAR 方位压缩 → 三维合成 → 剖面与点扩展函数 → 保存结果 |
| `imaging_simulation_matlab_v2.m` | 三维成像仿真第 2 版：在理想模型上引入**真实方位波束**（照射区约 529 m ≫ 12 m 处理孔径）、双程 sinc² 方向图包络与球面波斜距，方位处理由 FFT 改为 BP，并对比"中心 12 m + Hann"与"全长等间隔抽取 769 点"两种子孔径提取方式 |
| `imaging_simulation_matlab_v3.m` | 三维成像仿真第 3 版：坐标约定改为文献 *LA-MIMO SAR Tomography*（TGRS 2022, §II-A）的 **AMCS**——**x 跨航迹/MIMO 阵列、y 方位向/SAR/沿航迹、z 距离向/斜距**；物理模型与数值结果同第 2 版。另新增**方位角度域支路**（斜视角 sec 迁移 RCMC + FFT 方位匹配滤波），与 BP 逐点对照：12 m 处理孔径内一致到 1e-9，全长 529 m 驻留差 5.5%（RD 型近似），并验证双程 sinc² 包络在 θ 域为纯乘性加权 |
| `imaging_simulation_matlab_v4.m` | 三维成像仿真第 4 版：**位姿补偿误差注入的干净基线**。物理模型、信号模型与数值结果与第 3 版一致，仅去掉版本演进叙述、统一为自洽的模型描述并把输出改到 v4 目录；§1 标出「平台几何真值（误差注入基线入口）」，误差注入模块待 wayfinder ticket 定层级后接入 |
| `imaging_simulation_matlab_v5.m` | 三维成像仿真第 5 版（**MVP**，无系统框图/无冗余绘图）：**两叉架构的三口径公平对比**。机上用长度 W 的 Hann 窗对沿航迹回波加窗求和并按 Δ 抽取（推荐 Δ = W/4），存下 `N_st = L_illum/Δ` 点铺满整个驻留；支路 A 再求和到 `L_e` 得粗图（2.0~3.1 m），支路 B 做全域匹配滤波得细图（地面统一用 ω-k，避免算法差异混入数据量差异）。**核心机理**：机上滑动求和 = 多普勒滤波器组，把孔径位置映射成多普勒频率 `k_x = 2k·y_n/R_0`，窗的频谱 `Ŵ(k_x)` 的双边裙带给出等效合成孔径 **2λR/W**（W=1 m → 32 m），细图 = **窗的 −3 dB 宽度 ≈ 0.363W**，与 Δ 无关。**必须分三个口径比，否则会误判**：A 等孔径（普通子孔径 `L_A = 2λR/W`）→ 打平（差 1~9%）；B 等数据（`L_B = N_st·dy_snap`）→ 打平（差 <1%）；C 等驻留覆盖（覆盖 528.97 m：两叉 `N_st` vs 普通 `N_illum`）→ **两叉 16× 优势、分辨率持平，代价是幅宽 `\|y\| < λR/(4Δ)`**。参考基线：中心 12 m 子孔径 + Hann + ω-k = 0.9599 m——**它只有两叉等效孔径的 1/3，所以「两叉赢基线」是小孔径打大孔径，不是算法更强**。输出 `output/simulation_output_matlab_v5/` |
| `design_antialias_azimuth.m` | **机上抗混叠滤波器设计**（v5 的续做）。给定抽取步长 Δ，扫窗型（矩形 / Hann / Hamming / Blackman）与窗长 W，实测最高旁瓣与细图分辨率，给出设计表。三条结论：① 细图 ≈ 0.36W（Hann），与 Δ 无关；② 同 W/Δ 下 Hann/Hamming/Blackman 比矩形窗好 6~12 dB；③ 抗混叠需 W ≳ 4Δ，故 **压缩 ≈ 44 × ρ_细(m)**（v5 里按 W = 2Δ 得到的 88 偏乐观）；④ Δ ≤ ~0.35 m（压 ≤ 22×）时旁瓣可做到 −39 dB 以下，Δ ≥ 0.7 m 时崩到 −10 dB 以下（⚠️ **机制已由 ticket #15 更正**：崩的是 **SNR 30 dB 口径下的噪限旁瓣** —— 细图信噪比 `∝ 1/√(Δ·W)`（`≈ 43.1 − 10·log₁₀(ΔW)` dB），**不是抽取混叠的结构旁瓣**（无噪结构旁瓣全程 ≤ −63 dB、与 `Δ` 无关）。见本脚本内的复核注与 `ticket15e_步长Δ说明.md`）；⑤ 固有约束：抽取后 `\|y\| > λR/(4Δ)` 会折叠目标镜像，可用幅宽随 Δ 反比缩小 |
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

### `output/show-me/` — 两叉架构的两份产物（同源同图）

同一组数据、同一套绘制函数（`tools/show_me_charts.py`）产出两份用途不同的 HTML：

| 产物 | 形态 | 用途 |
|------|------|------|
| `两叉架构_三口径对比.html` | 连续阅读的长文（§1–§10 + 附录） | 自读、审阅、追溯完整论证 |
| `两叉架构_阶段汇报.html` | 翻页发布会（12 页主汇报 + 1 页补充） | 口头汇报；版式参考 `阶段进展汇报_模板.html` |
| `阅读地图.html` | 产物索引（三条路径 + 别直接打开 + 按目的速查 + 勘误） | **入口页**：所有 HTML 的观看顺序与已知更正 |

**两叉架构_三口径对比.html（研究分析报告）**：§1 问题 → §2 机理 → §3 首次测量 → §4 反直觉诊断
→ §5 三口径公平对照 → §6 代价核算 → §7 综合讨论 → §8 自检 → §9 未解决问题 → §10 下一步 → 附录。

**两叉架构_阶段汇报.html（阶段进展汇报）**：按「问题 → 做了什么 → 结果 → 后续方向」组织：
① 问题（研究背景 + 本轮问题与本轮做了什么）② 方法·解析模型与机理 ③ 结果·分辨率实测
④ 结果·等效孔径 ⑤ 方法·三口径公平对照 ⑥ 结果·三口径数字 ⑦ 结果·覆盖收益
⑧ 结果·工作点总览与推荐 ⑨ 代价·幅宽 ⑩ 代价·旁瓣 ⑪ 结论与证据边界 ⑫ 后续方向，
附录（打印时自动隐藏）。支持 ← → 翻页 / 目录 / 连续阅读 / 打印主汇报 / 点图放大。

两份产物的核心结论（共用）：**两叉架构是下传压缩器而不是成像算法**——细图分辨率由窗长 W
决定（= 0.3635W，与 Δ 无关），等效孔径为 2λR/W，因此「比 12 m 基线好」只是大孔径打小孔径；
与等孔径／等数据量的普通子孔径相比，分辨率差最大 3.8%。它唯一真正赢的地方是用 1/16
的数据覆盖整个驻留，代价是幅宽 ±λR/(4Δ)、旁瓣与相位残差。

数据链路（可追溯至一次实跑，可用下列命令复核）：

```bash
matlab -batch "cd('D:/workspace/w频段/src'); imaging_simulation_matlab_v5"   # 仿真 + 导出 CSV
python tools/show_me_two_branch_report.py                                   # 生成连续阅读版
python tools/show_me_two_branch_deck.py                                     # 生成翻页汇报版
python tools/show_me_reading_map.py                                         # 重算产物索引与勘误
```

**`阅读地图.html` 是入口页**：列出全部 19 份本项目 HTML 产物的观看顺序（结论线 / 教学线 / 背景线）、
4 份「别直接打开」的文件（1 份别人的汇报作形态参考 + 3 份生成器模板）、按目的速查表，
以及一张**勘误表**（列出旧产物里已过时或被更正的数值）。支持状态过滤与本地已读标记。
文件大小与时间戳为**生成时实测**，课程时长从各课 `lesson-meta` 抓取 —— **新增或移动产物后重跑生成器即可自愈**。

`src/imaging_simulation_matlab_v5.m` 除产出 `output/simulation_output_matlab_v5/` 外，还会把
报告用曲线写入 `output/show-me/data/v5_psf.csv`、`v5_scan.csv`、`v5_meta.json`；
生成器从这三个文件读数据并内联渲染 SVG 图表（无 CDN、无外部依赖）。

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
| 报告 | `pandoc`（实测 **3.12.1**（Windows，ticket #12 验证）；此前 3.9.0.2 亦可） | Markdown → docx |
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
imaging_simulation_matlab_v5;   % 第 5 版（MVP）：两叉架构的三口径公平对比
```

三者用 `fileparts(mfilename('fullpath'))` 定位脚本目录，结果写入
`output/simulation_output_matlab_v3/`、`output/simulation_output_matlab_v4/`、`output/simulation_output_matlab_v5/`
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
| 载频 / 带宽 / 脉宽 | 93.6 GHz / **150 MHz** / 5 µs（LFM + 去斜） |
| 拍频采样 / 点数 | 200 MS/s / 1001 点（无模糊斜距窗 187.4 m） |
| 平台高度 / 速度 | 5000 m / 41.67 m/s |
| PRF / TDMA 时隙 | 66 kHz / 24（快照率 2750 Hz，快照 363.64 µs） |
| 阵列 | 24 发 × 24 收 → 576 等效相位中心（虚拟孔径 1.4975 m） |
| 方位合成孔径 / 快照数 | 12.0 m / 769（采样间隔 15.625 mm） |
| 数据立方体 | 576 通道 × 769 快照 × 1001 拍频采样 |
| 名义分辨率（方位向 $y$ / 跨航迹向 $x$ / 距离向 $z$） | 0.6673 m / 5.3471 m / **1.000 m**（= c/(2×150 MHz)） |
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

## 已知问题

> **2026-10 更新**：原「目录整理后待同步」的 4 处路径失效**已全部修复并实跑验证**（ticket #11）——
> 主脚本输出改为 `<项目根>/output/`；出图脚本改为**向上搜索含 `src/` 的项目根**，不再写死层级；
> 补充图脚本的 `ROOT` 上溯到 `output/`；`docs/三维成像仿真说明.md` 加了状态横幅并把路径与坐标约定对齐。
> 本节保留作历史记录。

**当前已知的文档漂移**（不影响运行）：

| 位置 | 问题 |
|------|------|
| 本 README 的 `src/` 表 | 只列到第 5 版为止；此后新增的注入层与一批一次性原型未列入（`inject_pose`、`proto_*` 等） |
| `output/仿真报告/w三维成像_仿真报告.md` | 早期报告正文，文中旧绝对路径**有意保留原样**存史 |
| `output/仿真报告/report_build/` | `preprocess.py` / `postprocess.py` / `build_docx.py` 属遗留（对应源文件已不存在） |
