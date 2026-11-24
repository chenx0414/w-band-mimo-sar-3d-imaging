# 相似方法与创新性评估

目的：给滑窗求和 + 地面重建这条链路定位，判断哪些思想已被他人做过、哪些还空着，并吸收可用的做法。检索时间为 2026-11，主要用 OpenAlex，辅以 Semantic Scholar、GitHub 与本仓库已有引用。

检索词覆盖 `unfocused SAR`、`presumming`、`subaperture compression`、`on-board SAR data reduction`、`MIMO-SAR 3D near-field`、`sparse SAR imaging`、`raw data compression`，并限定 2020 年之后。

## 一、四条相邻路线

本方法可拆成三个动作：沿航迹求和降维、保留各通道各频点相位、地面做白化匹配滤波。相邻工作各自只做其中一部分。

### 路线 A：原始回波量化压缩（保留全部位置）

现场标准是块自适应量化 BAQ 与其动态后继 FDBAQ，三十余年未变。近年工作把评估方法而非量化器本身作为改进点。

- Chrabot 2026, *Task-Based Evaluation of Raw Radar Data Compression*, [arXiv:2608.17269](https://arxiv.org/abs/2608.17269)。以 CFAR 检测保留率与虚警预算两项判据评估，指出 PSNR/SSIM/SQNR 都不能代表数据是否还能用。在 Sentinel-1 上，任何配置都无法在低于已交付 5.22 bit/复样点时维持效用。
- Khatri 2026, *Learned Compression of SAR Phase-History Data*, [arXiv:2609.35848](https://arxiv.org/abs/2609.35848)。在 GOTCHA 上测试卷积自编码器，结论是**在每一个位率都输给 8 位 BAQ**；还输给 16×16 分块 KLT。附带发现：定标裁剪范围本身决定检测性能（8 位 BAQ 在调优裁剪下保 69% F1，±3σ 裁剪只有 17%）。
- *Coding-Based Data Compression for Multichannel SAR*, IEEE GRSL 2024, [doi:10.1109/lgrs.2024.3510433](https://doi.org/10.1109/lgrs.2024.3510433)。多通道 SAR 的编码式压缩，与本文最接近的地方是同样处理多通道相关结构。

**与本方法的差别**：这些方法全部保留 N 个位置，只降位深。本方法丢掉 84/88 的位置。两者的位率—分辨率前沿已经在本仓库测过，见下节。

### 路线 B：沿航迹降维（本方法的动作）

- **Sub-aperture / SPECAN 类**：把孔径切块分别成像。`Sub-aperture Motion-Adaptive Reconstruction`（TGRS 2024，[doi:10.1109/tgrs.2024.3504265](https://doi.org/10.1109/tgrs.2024.3504265)）用子孔径处理运动误差，不是压缩。
- **快速分解后向投影（FFBP）**：`Spiral SAR Imaging with Fast Factorized Back-Projection`（Sensors 2021，[doi:10.3390/s21155099](https://doi.org/10.3390/s21155099)）做的是同一件事的另一面——用多级子孔径把 BP 的 O(N²) 降到接近 O(N log N)，但目的是算得快，不是存得少。
- **`presumming` 一词的现状**：在 OpenAlex 检索 2018 年后含该词的文献，前 10 条全部是自然语言处理领域的文本摘要（PodSumm、TWEETSUMM 等）。雷达意义上的 presumming 没有形成活跃的术语群。

**判断**：把「沿航迹求和」当作**数据压缩手段**而不是成像加速手段，这个角度在近年文献里没有找到对应工作。相近的是子孔径处理，但目标函数不同——他们求算力，本方法求存储与下行。

### 路线 C：近场三维 MIMO-SAR 成像

这条路线几何与本项目最接近，但基本不做压缩。

- `Efficient 3-D Near-Field MIMO-SAR Imaging for Irregular Scanning Geometries`（IEEE Access 2022，86 引，[doi:10.1109/access.2022.3145370](https://doi.org/10.1109/access.2022.3145370)）
- `Efficient 3-D Near-Field MIMO-SAR Imaging Based on Scanning MIMO Array`（JSTARS 2023，31 引，[doi:10.1109/jstars.2023.3331182](https://doi.org/10.1109/jstars.2023.3331182)）
- 开源实现：`meminyanik/3D-MIMO-SAR_Imaging`（MATLAB，83 星）与 `xcn700418/SAR_imaging`（近场三维 MIMO-SAR，27 星）。前者含 `convertMultistaticToMonostatic.m`、`reconstructSARimageFFT_3D.m`、`calibrateDataFunction.m`，结构与本仓库的单站近似和定标环节可对照。

**可吸收**：这些工作的多基地转单站近似、阵列定标流程、FFT 域三维重构，本仓库目前用精确双基地路径与 BP/匹配滤波，未做单站近似。若将来要上板，单站近似能省一个维度。

### 路线 D：稀疏与在线重构

- `Online Sparse SAR Imaging`（2026，[arXiv:2603.08582](https://arxiv.org/abs/2603.08582)）。Online FISTA 逐次更新存储矩阵，不存全部回波，用稀疏编码增量重建。**动机与本方法完全一致：省内存、省存储、支持机上处理。**
- `Near-Field 3D Sparse SAR Direct Imaging with Irregular Samples`（Remote Sens 2022，24 引，[doi:10.3390/rs14246321](https://doi.org/10.3390/rs14246321)）
- `Super-Resolution for MIMO Array SAR 3-D Imaging Based on Compressive Sensing`（JSTARS 2020，48 引，[doi:10.1109/jstars.2020.3000760](https://doi.org/10.1109/jstars.2020.3000760)）

**与本方法的差别**：稀疏方法依赖场景稀疏先验与迭代求解，本方法是单次线性匹配滤波，无先验、无迭代、无零空间。这条差别是本仓库已归档的「仅粗图反演」失败的原因，也是本方法选择不迭代的理由。

## 二、创新性判断

| 要素 | 是否已有相近工作 |
|---|---|
| 原始回波降位深压缩 | 充分研究，BAQ/FDBAQ 为现场标准，近年转向任务评估与学习压缩 |
| 子孔径分解加速成像 | 充分研究（FFBP、SPECAN） |
| 近场三维 MIMO-SAR 成像 | 充分研究，且有开源实现 |
| 稀疏/在线低内存重构 | 已有，依赖稀疏先验 |
| **沿航迹求和作为压缩手段，并按存储预算给出率失真前沿** | **未找到对应工作** |
| **保留各通道各频点相位、地面白化匹配滤波（含重叠窗噪声协方差）** | 未找到完全对应的表述；最接近的是多通道编码压缩，但它不做位置维降维 |
| **机上逐窗实时预览 + 地面精细重建的双产品设计** | 未找到对应工作 |

**结论**：方法的新意不在任何单一技巧，而在组合与目标函数——**用位置维降维换取存储与算力，同时保住通道与频率维的完整相位，并把机上预览与地面重建做成两档独立产品**。这个组合在检索范围内没有先例。

需要注意的相反证据：`presumming` 作为雷达术语在近年文献中不活跃，可能意味着它被视作过于基础的技巧而未发表，也可能意味着它确实少有人走。仅凭检索无法区分这两者，因此**不宜声称"首次提出"**，宜声称"在检索范围内未见相同组合"。

## 三、可直接吸收的三点

1. **任务导向的评估口径**（Chrabot 2026）。本仓库目前用点对谷深、单点宽度一类代理指标。该文的主张是代理指标与实际用途可以脱节，并提出双判据（保留率下界 + 虚警预算）。本仓库的 `present_rate` 与 `count_strong_peaks` 已经是同一思路的雏形，可以正式化为双判据。

2. **定标裁剪范围决定结论**（Khatri 2026）。同一个 8 位 BAQ 在调优裁剪下保 69% F1，在 ±3σ 下只有 17%。本仓库的整数存档有 `counts_per_unit=1024` 与 14 位上限，等价于一个固定裁剪。**引入误差时应把量化标定作为独立变量测试，而不是当作常数。**

3. **多基地转单站**（3D-MIMO-SAR 开源实现）。若后续要降板级算力，这是现成的近似路径，代价是双基地相位误差，需要在引入误差阶段一并量化。

## 四、与本仓库已有 SOTA 对比的关系

本仓库已实测 Lloyd-Max BAQ 与本方法的位率—分辨率前沿（见 `docs/air-ground.md` 与 `output/along-baq/pareto.png`）：BAQ 在 ≥1.0 bit/复样点时分辨率更优（0.50 m 对 0.895 m），本方法在 0.761~1.0 bit 区间内是唯一可行选择，并把地面重建项数降低 925 倍。

**这与本节检索结论一致**：BAQ 属于路线 A，它的目标是最小化量化失真、保留位置；本方法属于路线 B，目标是降维。两者不在同一目标函数上竞争，前沿上的分段优势是结构性的，不是实现差异。

## 五、待核实

以下条目未能取得全文，结论仅据摘要与元数据，不宜据此下判断：

- `Coding-Based Data Compression for Multichannel SAR`（GRSL 2024）——最接近的相邻工作，需读全文确认它是否也做位置维降维。
- `Sub-aperture Motion-Adaptive Reconstruction`（TGRS 2024）——需确认其子孔径是否带存储缩减。
- `Low-Cost, High-Resolution, Drone-Borne SAR Imaging`（TGRS 2021，84 引）——摘要指向低成本无人机平台，可能与机上实时性直接相关，但开放版本仅拿到 HTML 落地页。

## 六、下一步（引入误差）的接口

本笔记的三条吸收点都指向同一件事：现有结论建立在无噪、无定标误差、精确双基地的假设上。引入误差时建议按下列顺序，每一步都能与本节找到的文献直接对照：

1. 量化标定（`counts_per_unit`、位数上限）——对照 Khatri 2026 的裁剪实验
2. 通道间幅度与相位不一致——对照路线 C 的定标流程
3. 多基地转单站近似误差——对照 3D-MIMO-SAR 开源实现
4. 平台运动误差——对照子孔径运动补偿文献
5. 热噪声与量化噪声的合成——对照 Chrabot 2026 的双判据评估
