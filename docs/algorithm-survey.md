# 五十年雷达成像算法：思想盘点与可迁移性

这是对 2016 年以来雷达成像算法的系统检索。目的不是综述，而是回答一个问题：**我们的方法（沿航迹滑窗求和 + 地面白化匹配滤波）能从别人那里拿走什么。**

检索用 OpenAlex，30 组查询覆盖自聚焦、分块/金字塔、稀疏贝叶斯、学习展开、近场三维、解析变换六个技术家族，共 342 篇候选；按与本文的相关性、年份和引用筛选，清洗掉光学波前传感等无关条目后取 50 篇，其中 47 篇取得摘要。**注意：以下判断基于摘要，未逐篇精读全文。** 凡涉及具体实现细节的，需回到原文核对。

## 一、六个家族的核心思想

### A. 自聚焦：相位误差估计（11 篇）

核心思想是**用图像质量指标反推相位误差**。PGA 取强散射点的相位梯度；最小熵/最大锐度以代价函数极小化估计误差；近年把两者组合（稀疏辅助最小熵），或把误差建模为几何参数（分解几何自聚焦 MFGA），或用 PCA 提取空间变化误差的主分量。

与我们最相关的两点：

- **`Knowledge-Aided 2-D Autofocus`（2019, TGRS）** 从傅里叶变换角度重新解释 FBP，导出残余二维相位误差的先验结构，然后在**降维参数子空间**里估计。这是"用几何先验压缩待估参数"的思路，计算量降一个量级。
- **`RB-PCA`（2026, JSTARS）** 指出高分辨率下误差沿距离和方位都变化，全域补偿不够；用距离块 PCA 加自适应多特征向量加权相位梯度，**不依赖固定参数化运动模型**。

### B. 分块与金字塔：结构复用（11 篇）

这是与我们结构最像的一类。**FFBP（快速分解后向投影）把孔径逐级二分为子孔径、逐级融合子图像**，把 BP 的复杂度从 O(N²) 降到近 O(N log N)。关键认识：FFBP 与我们的滑窗求和做的是同一件事的不同侧面——**都是沿航迹维做分解，但目标不同**。他们分解是为了更快算完，我们分解是为了更少存储。

三篇值得吸收：

- **`Cartesian Factorized BP`（2018, GRSL）** 揭示了一个重要接口：CFBP 的子孔径图像与距离压缩相位历史之间存在**近似的傅里叶变换关系**。这句话的意义是——有了这个关系，PGA 才能嵌进分块框架。**这正是我们要做自聚焦时的前提条件。**
- **`Autofocus CFBP`（2018）** 与上一条同一团队，进一步把相位误差估计直接放在分块结构内部做。
- **`重叠加权子孔径 + PGA`（2020）** 指出 FFBP 的极坐标子图像与最终笛卡尔图像**都不适合直接做 PGA**，因为缺少清晰的图像域—相位历史域傅里叶对应；解决办法是用重叠子孔径框架恢复这个对应。**这一条直接约束我们的设计：如果将来在地面重建后做自聚焦，需要先确认滑窗求和后的数据是否仍保有这种傅里叶对应。**

### C. 稀疏与贝叶斯：先验换采样（9 篇）

核心思想是**用场景稀疏性把欠定问题变成可解**：压缩感知用 L1 正则，贝叶斯用分层先验，ADMM/ISTA 求解，字典学习换基。

与本方法的关系是**反面参照**。本仓库已归档的「仅粗图反演」正是这类方法的一个特例（Tikhonov 正则、161 未知数、秩 9），失败原因是**零空间里由正则化任意挑选**。稀疏方法之所以能工作，是因为它引入了额外的场景先验并做了迭代一致性约束，而不是只做一次线性反演。

**结论：这条路我们不走，但要理解它为什么不适用于我们**——我们不假设场景稀疏，也不做迭代。

### D. 学习与网络展开：把迭代打开成层（6 篇）

核心思想是**把 ISTA/ADMM 的迭代展开成固定层数的网络**（unrolling/unfolding），用训练数据学步长、阈值和正则参数。`Deep Learning Meets SAR`（2021, 466 引）系统指出这类方法的 pitfalls。

与我们的关系：**该方法依赖"迭代求解"这个前提，而我们是单次匹配滤波**。展开网络在这个框架里没有对应物。**不吸收**，但要注意它的评估教训——该综述强调必须与经典方法在同任务条件下对比，这与我们做 BAQ 对比的理由一致。

### E. 近场三维：几何与近似（7 篇）

与我们几何最接近的一类，核心思想是**用坐标变换或相位近似避开逐体素精确计算**。

- **`Two-Stage Near-Field 3D`（2026, TAP）** 两阶段：先用等效相位中心把 MIMO 化成 SISO，用距离徙动算法快速出粗图；再 ADMM 精化。**粗到精、快慢分离的结构与我们"机上粗图 + 地面精细重建"是同一哲学。**
- **`Extended Phase Shift Migration`（2020, 48 引）** 相位平移迁移，把三维 MIMO-SAR 成像放进波数域处理。
- **`Efficient 3D Near-Field MIMO-SAR`（2022, 86 引）** 面向不规则扫描几何的效率算法。

**可吸收点**：等效相位中心（MIMO→SISO）是一个**我们尚未使用的近似**。我们的地面重建对 576 个收发对逐个精确计算双基地路径，若采用等效相位中心可让计算量减半以上，代价是双基地相位误差——正好是下一步引入误差时要量化的对象。

### F. 解析变换：假设换速度（6 篇）

核心思想是**在波数域做近似**：omega-K 用 Stolt 插值、chirp scaling 用尺度变换、polar format 用极坐标重采样，把逐点计算变成 FFT。

- **`CS-based Omega-K`（2025, GRLS）** 把 omega-K 算子写成线性系统，用矩阵向量乘加稀疏约束。
- **`Modified Omega-K`（2025）** 分三阶段：粗徙动校正、距离块插值补偿剩余耦合、方位聚焦函数。

**可吸收点**：这些方法都建立在"平移不变"假设上，而我们的是近下视大斜视双基地，平移不变不成立——这正是本仓库文档里说"远场 SAR 可用 Chirp-Z 或 PFA 近似成 FFT，但近下视、大斜视角、双基地，这些近似都会失效"的原因。**这条路对我们封闭，除非放弃精确几何。**

## 二、排序：最值得吸收的四条

| 优先级 | 思想 | 来源 | 对我们的接口 |
|---|---|---|---|
| 1 | **降维参数子空间的自聚焦** | Knowledge-Aided 2-D Autofocus (2019) | 我们的相位误差有解析结构（几何已知），参数可按几何参数降维，不必逐像素估 |
| 2 | **分块框架内的傅里叶对应恢复** | CFBP + 重叠子孔径 (2018/2020) | 决定"能否在我们的滑窗数据上做 PGA"的先决条件，需先验证 |
| 3 | **等效相位中心 MIMO→SISO** | Two-Stage Near-Field 3D (2026) | 地面重建计算减半，代价是双基地相位误差，正好是误差阶段的第一个测量对象 |
| 4 | **块级 PCA 提取空间变化误差** | RB-PCA (2026) | 误差沿距离与方位都变化时，用主分量而非固定模型描述 |

## 三、明确不吸收的三条

| 不吸收 | 原因 |
|---|---|
| 稀疏/压缩感知/L1 迭代 | 本仓库归档实验已证明：不加场景先验的线性反演有 152 维零空间。稀疏能工作靠的是先验加迭代一致性，与我们的单次线性匹配滤波不兼容 |
| 网络展开（unrolling） | 前提是迭代求解，我们无迭代 |
| omega-K / chirp scaling / PFA | 依赖平移不变，近下视大斜视双基地不成立 |

## 四、一个需要先回答的技术问题

第 2 条优先级的可行性取决于一件事：**滑窗求和后的数据，是否仍保有"图像域—相位历史域"的近似傅里叶对应？**

我们的滑窗求和是沿航迹做 4 m 矩形窗平均，相当于对相位历史做低通加抽取。低通会破坏高频细节，但傅里叶对应是**相位结构**的性质，不是带宽的性质。这一点需要验证——如果成立，自聚焦可以直接复用 PGA 类算法；如果不成立，就得像 2020 那篇一样设计重叠框架来恢复它。

**这是引入误差之前必须先做的验证**，因为它决定误差补偿的算法框架。

## 五、检索局限

- 判断基于摘要，未逐篇精读。第 1、2 优先级的两篇（Knowledge-Aided Autofocus 2019、CFBP 2018）需读全文确认适用条件。
- 六组查询偏向经典成像算法，未覆盖：多普勒域处理、波数域以外的变换、以及非相干/强度域方法。
- 未检索中文文献与专著（本仓库 `references/` 只有一份技术方案）。
- 「近 10 年」由 OpenAlex 的 `from_publication_date:2016-01-01` 保证，但个别条目的年份元数据可能有误。

## 附录：本文筛选的 50 篇

年份分布 2017–2026，其中 2025–2026 占 22 篇。按家族排列，括号内为年份与引用数。


### 自聚焦

- An Autofocus Cartesian Factorized Backprojection Algorithm for Spotlight Synthetic Aperture Radar Imaging. 2018. <https://doi.org/10.1109/lgrs.2018.2829483>
- Knowledge-Aided 2-D Autofocus for Spotlight SAR Filtered Backprojection Imagery. 2019. <https://doi.org/10.1109/tgrs.2019.2924221>
- High-Precision Spotlight SAR Imaging with Joint Modified Fast Factorized Backprojection and Autofocus. 2020. <https://doi.org/10.1155/2020/2495050>
- A Modified Factorized Geometrical Autofocus Method for Wide Angle SAR. 2020. <https://doi.org/10.1109/jstars.2020.3045477>
- Motion Compensation/Autofocus in Airborne Synthetic Aperture Radar: A Review. 2021. <https://doi.org/10.1109/mgrs.2021.3113982>
- Improved Phase Gradient Autofocus Method for Multi-Baseline Circular Synthetic Aperture Radar Three-Dimensional Imaging. 2024. <https://doi.org/10.3390/rs16224242>
- Comparison of Synthetic Aperture Radar Autofocus Techniques-Phase Gradient vs Subaperture. 2024.
- A Sparsity-Assisted Minimum-Entropy Autofocus Algorithm for SAR Moving Target Imaging. 2026. <https://doi.org/10.3390/rs18030529>
- An Efficient Image Distortion Correction Technique for Synthetic Aperture Radar Phase Gradient Autofocus. 2026. <https://doi.org/10.3390/rs18081216>
- AN APPROACH TO MULTI-DIMENSIONAL AUTOFOCUS FOR REPEAT PASS VOLUMETRIC SYNTHETIC APERTURE RADAR IMAGING. 2026.
- An Efficient PCA-Based Autofocus Algorithm for Residual Space-Variant Motion Error Compensation in High-Resolution THz-SAR. 2026. <https://doi.org/10.1109/jstars.2026.3743139>

### 分块/金字塔

- IMAGE FORMATION USING FAST FACTORIZED BACKPROJECTION BASED ON SUB-APERTURE AND SUB-IMAGE FOR GENERAL BISTATIC FORWARD-LOOKING SAR WITH ARBITRARY MOTION. 2017. <https://doi.org/10.2528/pierb17011702>
- Cartesian Factorized Backprojection Algorithm for High-Resolution Spotlight SAR Imaging. 2017. <https://doi.org/10.1109/jsen.2017.2780164>
- Fast Factorized Backprojection Algorithm for One-Stationary Bistatic Spotlight Circular SAR Image Formation. 2017. <https://doi.org/10.1109/jstars.2016.2639580>
- Fast Factorized Backprojection Imaging Algorithm Integrated With Motion Trajectory Estimation for Bistatic Forward-Looking SAR. 2019. <https://doi.org/10.1109/jstars.2019.2945118>
- Geosynchronous Spaceborne–Airborne Multichannel Bistatic SAR Imaging Using Weighted Fast Factorized Backprojection Method. 2019. <https://doi.org/10.1109/lgrs.2019.2902036>
- A Modified Cartesian Factorized Backprojection Algorithm Integrating with Non-Start-Stop Model for High Resolution SAR Imaging. 2020. <https://doi.org/10.3390/rs12223807>
- MIMO-SAR: A Hierarchical High-Resolution Imaging Algorithm for mmWave FMCW Radar in Autonomous Driving. 2021. <https://doi.org/10.1109/tvt.2021.3092355>
- Fast Factorized Backprojection Algorithm in Orthogonal Elliptical Coordinate System for Ocean Scenes Imaging Using Geosynchronous Spaceborne–Airborne VHF UWB Bistatic SAR. 2023. <https://doi.org/10.3390/rs15082215>
- An Efficient Two-Stage Near-Field 3-D Imaging Algorithm for Massive MIMO Radar With Range Migration and ADMM. 2026. <https://doi.org/10.1109/tap.2026.3652466>
- Nonuniform Grid Fast Factorized Backprojection for Multimode SAR Processing. 2026. <https://doi.org/10.1109/tgrs.2026.3737237>
- A SUBAPERTURE IMAGING ALGORITHM FOR VHF BAND SAR MOUNTED ON A UAV. 2026. <https://doi.org/10.18469/ikt.2025.23.4.10>

### 稀疏/贝叶斯

- Compressed Sensing for THz FMCW Radar 3D Imaging. 2021. <https://doi.org/10.1155/2021/5576782>
- Near-Field 3D Sparse SAR Direct Imaging with Irregular Samples. 2022. <https://doi.org/10.3390/rs14246321>
- Sparse Synthetic Aperture Radar Imaging From Compressed Sensing and Machine Learning: Theories, applications, and trends. 2022. <https://doi.org/10.1109/mgrs.2022.3218801>
- Efficient MMW Image Reconstruction Algorithm Based on ADMM Framework for Near-Field MIMO-SAR. 2023. <https://doi.org/10.1109/tmtt.2023.3297262>
- Spectral-Prior-Guided Swin TransUnet for Sparse-Aperture FMCW MIMO-SAR Imaging. 2026. <https://doi.org/10.3390/rs18142350>
- Bayesian Learning-Based Moving Target Detection and Imaging for HRWS SAR. 2026. <https://doi.org/10.1109/jstars.2026.3753375>
- A Deep Unfolding Network for Sparse SAR Imaging From Uniformly Downsampled Range-Domain Data. 2026. <https://doi.org/10.1109/tgrs.2026.3714782>
- An Improved Structured-Dictionary-Learning-Based Sparse SAR Imaging Algorithm. 2026. <https://doi.org/10.3390/rs18193377>
- SOKT-AIDED SPARSE SAR IMAGING OF GROUND MANEUVERING TARGETS VIA SOMP REFINEMENT AND K-SVD DICTIONARY LEARNING. 2026. <https://doi.org/10.62441/actainnovations.vi.3368>

### 学习/展开

- Coherent Multistatic MIMO Radar Networks Based on Repeater Tags. 2019. <https://doi.org/10.1109/tmtt.2019.2916796>
- Deep Learning Meets SAR: Concepts, models, pitfalls, and perspectives. 2021. <https://doi.org/10.1109/mgrs.2020.3046356>
- SAR Super-Resolution Imaging and Recognition Integrated Network Based on Deep Learning Framework. 2025. <https://doi.org/10.1109/jstars.2025.3586107>
- Integrated Self-Contained Trajectory Estimation and Multistatic SAR Imaging in a Non-Static Uncoupled Bistatic Radar Network. 2025. <https://doi.org/10.1109/jmw.2025.3554050>
- Adaptively regularized SAR imaging network with efficient unfolding. 2026. <https://doi.org/10.1007/s11432-025-5024-2>
- Unrolled Low-Rank Tensor Completion for SAR-Guided Cloud Removal in Multispectral Images. 2026. <https://doi.org/10.1109/jstars.2026.3723469>

### 近场三维

- Sparsity-based three-dimensional image reconstruction for near-field MIMO radarimaging. 2019. <https://doi.org/10.3906/elk-1902-85>
- Study of the Extended Phase Shift Migration for Three-Dimensional MIMO-SAR Imaging in Terahertz Band. 2020. <https://doi.org/10.1109/access.2020.2965189>
- Efficient 3-D Near-Field MIMO-SAR Imaging for Irregular Scanning Geometries. 2022. <https://doi.org/10.1109/access.2022.3145370>
- An Efficient MMW 3-D Imaging Algorithm for Near-Field MIMO-SAR With Nonuniform Transmitting Array. 2022. <https://doi.org/10.1109/lawp.2022.3189417>
- Efficient physics-based learned reconstruction methods for real-time 3D near-field MIMO radar imaging. 2023. <https://doi.org/10.1016/j.dsp.2023.104274>
- Efficient 3-D Near-Field MIMO-SAR Imaging Based on Scanning MIMO Array. 2023. <https://doi.org/10.1109/jstars.2023.3331182>
- A Fast Near-Field 3-D SAR Imaging Technique With Nonuniform MIMO Linear Array. 2025. <https://doi.org/10.1109/taes.2025.3603502>

### 解析变换

- A Modified Range Model and Extended Omega-K Algorithm for High-Speed-High-Squint SAR With Curved Trajectory. 2023. <https://doi.org/10.1109/tgrs.2023.3255518>
- Compressive Sensing-Based Omega-K Algorithm for SAR Focusing. 2025. <https://doi.org/10.1109/lgrs.2025.3529850>
- Enhanced SAR Image Formation via a Modified Omega-K Algorithm. 2025. <https://doi.org/10.1109/access.2025.3611350>
- Fractional OAM Vortex SAR Imaging Based on Chirp Scaling Algorithm. 2025. <https://doi.org/10.1029/2024rs008112>
- LPI Spotlight SAR Imaging with Composite Modulation and PRF Agility Based on Polar Format Algorithm. 2025. <https://doi.org/10.1007/s11760-025-04204-6>
- Chirp scaling algorithm for enhanced SAR data processing using FPGA. 2025. <https://doi.org/10.26634/jcs.14.1.21606>