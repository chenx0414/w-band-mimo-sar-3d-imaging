# W 波段机载稀疏 MIMO-SAR 简化算法 · Resources

工作区根目录是 `docs/teach/`（`/teach` 在项目根运行，但为避免污染仓库根而落在 `docs/` 下；
下次从 `docs/teach/` 运行 `/teach`）。

## Knowledge

- [NASA/JPL, _Single-Chip FPGA Azimuth Pre-Filter for SAR_ (NTRS 20110014901)](https://ntrs.nasa.gov/citations/20110014901)
  **机上方位预滤波（AzPF）降数据量的工程标准做法**，正是主任「少求和 + 分叉」的同一思路；
  强调抽取前必须是低通/抗混叠滤波，不是裸求和。用于：两叉架构的工程依据、抗混叠论证。
- [NASA ESTO, _Single-chip FPGA Implementation of the SAR Azimuth Pre-filter for On-board Data Reduction_ (2002)](https://esto.nasa.gov/conferences/estc-2002/Papers/PS2P3(Gudim).pdf)
  同一方法的早期实现与数据量收益。用于：数据压缩比的工程量级参照。
- [DLR, _On-Board Doppler Filtering for Data Volume Reduction_ (IRS 2014)](https://elib.dlr.de/89557/1/villano_et_al_IRS2014.pdf)
  多普勒域机上滤波降数据量。用于：滤波器设计与方位模糊约束。
- [书节选：_雷达成像技术_ §1.2.2 合成孔径技术](./../2026-10-09组会/MinerU_markdown_雷达成像技术_1.2.2 合成孔径技术.md)
  **本项目判据的一手来源**。给出「波前为平面波 → 直接相加」的非聚焦方法，以及
  `L_e = √(Rλ)`、`ρ_a = ½√(Rλ)`、单程路差 λ/8 ↔ 双程相位 π/2。用于：非聚焦孔径的判据与分辨率。
- [书节选：_合成孔径雷达成像——算法与实现_ §4.7.2 合成孔径](./../2026-10-09组会/MinerU_markdown_合成孔径雷达成像-4.7.2 合成孔径.md)
  从信号处理角度定义合成孔径 `L_s`、波束宽度 `0.886λ/L_a`、压缩比。用于：合成孔径长度与分辨率的口径统一。
- [首选文献：Li, Ding, Wang et al., _Linear-Array-MIMO SAR Tomography_, IEEE TGRS 2022](./../../文献/W-band_MIMO_3D_imaging_TGRS2022.pdf)
  项目 AMCS 坐标约定的来源；给出「残余相位误差 < π/4 可忽略」这条文献级判据与 W 波段 λ/16 = 0.200 mm 的锚。
- [M. A. Richards, _Phase Centers and Virtual Elements_ (PDF)](http://radarsp.weebly.com/uploads/2/1/4/7/21471216/phase_centers_and_virtual_elements.pdf)
  教学笔记，说明「虚拟阵元 / 等效相位中心」只在相位的一阶项上成立。用于：VPC 近似的物理含义。
- [Shao, Hu, Ji et al., "Phase Error Correction in Sparse Linear MIMO Radar Based on the Equivalent Phase Center Principle", _Remote Sensing_ 16(19):3685, 2024](https://www.mdpi.com/2072-4292/16/19/3685)
  稀疏阵下 EPC（等效相位中心）原理产生不可忽略的相位误差及其校正。用于：VPC 残差必须被显式补偿/界定的证据。
- [Wang, Zhu, Xu, Su, "Analysis of Displaced Phase Center Error in MIMO Radar", 2010](https://exa.ai/library/publication/l9057qkd11b)
  解析描述等效相位中心误差，并给出按收发阵元间距分档的校正式。用于：VPC 残差 ~ (Δx)²/(4R) 的解析依据。
- [Brown, Blanford, "Near range breakdown of the phase centre approximation", 2023](https://exa.ai/library/publication/vt990mwfcbj)
  合成孔径声呐中相位中心近似在近距离失效。用于：VPC 判据随 R 变小而恶化的同类证据（跨领域）。

## Wisdom (Communities)

- 项目内部：导师组会（每周）。用于：判据口径（π/8、π/4、π/2）的最终确认与「能不能做下去」的裁决。
- [IEEE GRSS](https://www.grss-ieee.org/) / [IGARSS](https://www.igarss.org/)：SAR / MIMO-SAR 领域会议。
  用于：把推导与已发表方法对照，判断「首创」主张是否站得住。

## 本项目自产的定量依据（不是外部文献，但可复核）

- **`src/design_antialias_azimuth.m`** —— 机上抗混叠窗型 × 窗长的定量设计表（矩形/Hann/Hamming/Blackman）。
  填补了下面 Gaps 里的第 3 条；结论：旁瓣 −40 dB 需要 Δ ≤ ~0.25 m。
- **`src/imaging_simulation_matlab_v5.m` + `output/show-me/data/v5_*.csv`** —— 三口径对照的实测数据源。
- **`output/仿真报告/simulation_report/仿真报告.html` + `w三维成像_仿真报告.md` + `docs/三维成像仿真说明.md`**
  —— 旧版（10 m/641 点 → 12 m/769 点）设计的**变更记录与理由**，是 `d_y = 15.625 mm` 这一常量的唯一书面出处。
  教学时用于回答「这个数从哪来」。**注意这些是历史文档，其中的报告结论不代表 V5 口径。**
- **本机 Python 独立 BP**（课程 0004 的表）—— 与 MATLAB 独立复算，用于分辨「物理 vs 实现伪影」。
  结论：报告里的 −3.9% 是 ω-k 输出网格插值伪影，不是物理。

## Gaps

- 没有找到把「机上粗处理 + 地面细处理」两级链路作为主对象的公开文献；这可能是本项目真正的空白区，
  需在 `/research` 里专门查证（导师说「没人干过」，但要自己核实）。
  已找到的最近亲是机上方位预滤波（AzPF，见上）——它做的是数据压缩，不强调两级分辨率分工。
  **本轮新增判断**：两叉 = AzPF 的同一思路（压缩器），但**尚未做文献核对与数值对照**，属推测。
- `合成孔径雷达成像——算法与实现` 的 P101（PDF P116）原文尚未提取到工作区，只有 §4.7.2 节选。
- ~~抗混叠滤波器设计的定量参考尚未收入~~ → 已由本项目自产（见上）。
- **二维（距离 × 方位）ω-k / Stolt 插值能否放宽幅宽 λR/(4Δ)** —— 目前只有一维方位处理的结论，
  二维是推测，需要新模型。（本轮列出的最高代价后续方向）

## 待核对的旧文档表述（低优先，不影响结论）

- **「15.625 mm 比 Nyquist 细 18%」** —— 出处 `output/仿真报告/w三维成像_仿真报告.md:126`。
  **本轮核对：这句的方向词可疑，未能复现。** 按三种常见口径算：

  | Nyquist 口径 | 要求 d<sub>y</sub> ≤ | 15.625 mm 相对它 |
  |---|---|---|
  | 多普勒（快照率 2750 Hz，即 `v_a/f_snap`） | 15.1515 mm | **粗 3.1%** |
  | 波束多普勒带宽 `2v_a/D_az = 3103.6 Hz` | 13.426 mm | **粗 16.4%** |
  | 视场无模糊 `λR/L_illum` | 30.26 mm | **细 94%** |

  最接近的是第 2 行：**量级与 18% 吻合，但方向词（「细」vs「粗」）反了**。
  判断：属旧报告里的一句低风险表述，**不影响任何结论**（它只是个论据语气上的自我表扬），
  但若日后要引用这句，应先核对当时的计算口径。**本轮未改动旧文件**（它们已登记为历史文档）。
- 旧报告中仍写作 800 MHz / 160 MHz 等旧带宽口径 —— 已由用户裁定统一为 **150 MHz**，
  修改只反映在 V5 与 newer 产物中；旧文件保留原样以免伪造历史。
