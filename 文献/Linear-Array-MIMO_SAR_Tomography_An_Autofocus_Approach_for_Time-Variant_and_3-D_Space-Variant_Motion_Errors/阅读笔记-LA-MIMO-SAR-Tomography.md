---
title: "Linear-Array-MIMO SAR Tomography: An Autofocus Approach for Time-Variant and 3-D Space-Variant Motion Errors"
source: "IEEE Transactions on Geoscience and Remote Sensing (2022)"
author: Linghao Li, Zegang Ding, Yan Wang, et al.
created: 2026-09-20
tags:
  - SAR
  - MIMO
  - 三维成像
  - 自聚焦
  - 运动误差
  - LA-MIMO
---

# Linear-Array-MIMO SAR Tomography: An Autofocus Approach for Time-Variant and 3-D Space-Variant Motion Errors

> **中文标题：线阵 MIMO SAR 层析成像——面向时变与三维空变运动误差的自聚焦方法**

---

## Abstract（摘要）

### 原文

> Linear-array multiple-input–multiple-output (LA-MIMO) synthetic aperture radar (SAR) can obtain 3-D radar images by only one pass. However, it is sensitive to time-variant measurement errors of curved track and time-variant attitude angles, meaning that autofocus processing for the LA-MIMO SAR tomography is necessary. The existing autofocus methods cannot be used to estimate the time-variant and 3-D space-variant motion errors (3-D SVME) of the LA-MIMO SAR. To solve this problem, a new autofocus approach based on multiple local autofocusing and the LA-MIMO SAR time-variant motion error estimation is proposed. First, the local motion error estimation based on the fast local spectral analysis (SPECAN) 3-D imaging and the maximum contrast optimization 2-D local autofocusing is performed to estimate the local time-variant motion errors. Then, based on the linear-array motion error model, the time-variant 3-D trajectory deviations of the array center and attitude angles are estimated by the weighted least square estimation (WLSE) to solve the 3-D SVMEs. Last, the 3-D fast factorized backprojection (FFBP) is performed to obtain the well-focused 3-D image of the whole beam. The proposed approach has been applied for the tomography of a new crawler-type unmanned-ground-vehicle (UGV) LA-MIMO SAR. Both the simulation and real data experiments verify the effectiveness of the proposed approach.

### 翻译

> 线性阵列多输入多输出（LA-MIMO）合成孔径雷达（SAR）只需一次航过即可获得三维雷达图像。然而，它对弯曲航迹的时变测量误差与时变姿态角十分敏感，这意味着 LA-MIMO SAR 层析成像必须进行自聚焦处理。现有自聚焦方法无法估计 LA-MIMO SAR 的**时变且三维空变的运动误差（3-D SVME）**。为解决该问题，本文提出一种基于**多次局部自聚焦**与 **LA-MIMO SAR 时变运动误差估计**的新自聚焦方法。首先，基于**快速局部谱分析（SPECAN）三维成像**与**最大对比度优化的二维局部自聚焦**进行局部运动误差估计，得到局部时变运动误差；然后，基于**线阵运动误差模型**，用**加权最小二乘估计（WLSE）**反演阵列中心的时变三维轨迹偏差与姿态角，以解决 3-D SVME；最后执行**三维快速分解后向投影（FFBP）**，得到整个波束内聚焦良好的三维图像。所提方法已应用于一种新型履带式无人地面车辆（UGV）LA-MIMO SAR 的层析成像，仿真与实测数据实验均验证了其有效性。

### 要点提炼

- **系统优势**：LA-MIMO SAR 单次航过即可三维成像，可克服二维 SAR 的叠掩与几何畸变。
- **核心难点**：
  1. **复杂时变运动误差**——理想直线匀速模型失效，低成本 IMU 精度不足（尤其 Ku 波段）；
  2. **三维空变运动误差（3-D SVME）**——宽波束下误差沿斜距、运动、阵列三个方向均随目标位置变化，传统单通道/二维自聚焦无法感知。
- **方法主线**：局部自聚焦估局部误差 → 线阵运动误差模型 + WLSE 反演**阵列中心三维轨迹偏差 + 姿态角（yaw、roll）** → 全场景 3-D FFBP 重聚焦。
- **验证**：仿真（点目标阵列 + 已知运动误差真值）与实测（新型履带式 UGV LA-MIMO SAR，据称首套该体制系统）。

---

## 图表

### 图 1. LA-MIMO 雷达示意图

![Fig.1](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/93527b046a375331154ff5c03855c1e60ca010215dc54bc06e986c0dd435c9bd.jpg)

> **图 1.** LA-MIMO 雷达示意图。

**解释**：多个发射/接收通道沿**同一条直线**排布（16 发 16 收），通过等效相位中心合成约 **1.2 m 长、256 通道**的虚拟线阵；阵列方向与运动方向垂直。该长线阵提供了跨航迹方向的孔径，是 LA-MIMO SAR 能单次航过获得三维分辨率的硬件基础。

---

### 图 2. UGV LA-MIMO SAR 层析成像示例

![Fig.2](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/38ef7e63f80e40929bbed16329acbaa8bf2092d5eee68e3f28b58bf7f924693b.jpg)

> **图 2.** LA-MIMO SAR 层析成像示例：UGV LA-MIMO SAR。

**解释**：雷达搭载于无人地面车辆（UGV），阵列方向垂直于运动方向。平台沿航迹运动形成**运动维（合成孔径）**，线阵形成**阵列维**，二者共同构成二维孔径，因此一次航过即可三维成像，可克服二维 SAR 的叠掩与几何畸变。

---

### 图 3. ARCS 中的 LA-MIMO SAR 几何

![Fig.3](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/e6e6958c8e05874bc9ffa65ca75177c43ebfff49a5cd35e70922fb2800b1a148.jpg)

> **图 3.** ARCS（阵列旋转坐标系）中的 LA-MIMO SAR 几何。

**解释**：ARCS 用于描述阵列的**时变姿态**：$\alpha$ 为偏航角（yaw）、$\beta$ 为俯仰角（pitch）、$\gamma$ 为横滚角（roll）。从 ARCS 到 ABCS 的姿态变换顺序为 roll → yaw → pitch，变换矩阵 $\mathbf H$ 随慢时间 $t_s$ 变化。由式 (7)–(9) 可知 pitch 不影响斜距历史，故运动参数实际上只需 5 个。

---

### 图 4. AMCS 中的 LA-MIMO SAR 几何

![Fig.4](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/04b816725183743e73aa333a7c13f523ea0154e4bb9ced9af878a57477548ac9.jpg)

> **图 4.** AMCS（阵列运动坐标系）中的 LA-MIMO SAR 几何。

**解释**：AMCS = ARCS + 阵列中心平移，用于描述阵列的平动。图中对比**理想直线轨迹**与**真实弯曲轨迹**，并定义场景点目标 $P_0$、斜距历史与准极坐标网格 QPCG $(r,\cos\vartheta_s,\cos\vartheta_m)$。AMCS 与照射场景有固定几何关系，因此三维成像可在 AMCS 中完成。

---

### 表 I. ABCS 中所有通道及等效相位中心的位置坐标

> 16 发 / 16 收，等效 256 个通道；等效基线约 1.2 m。

| 通道类型 | 序号 | 位置 [cm] | 位置间隔 [cm] |
| --- | --- | --- | --- |
| 发射通道 | 1–8 | -62.01, -61.08, -60.15, …, -55.50 | 0.93 |
| 发射通道 | 9–16 | 55.50, 56.43, 57.36, …, 62.01 | 0.93 |
| 接收通道 | 1–16 | -55.50, -48.10, -40.70, …, 55.50 | 7.40 |
| 等效中心 | 1–256 | -58.75, -58.29, -57.82, …, 58.75 | 0.93 |

### 表 II. UGV LA-MIMO SAR 仿真参数

| 参数 | 数值 | 单位 |
| --- | --- | --- |
| 波段 | Ku | – |
| 带宽 | 1 | GHz |
| 发射/接收通道数 | 16/16 | – |
| MIMO 阵列长度 | 1.2 | m |
| 波束宽度 | 60 | deg |
| 航迹长度 | 4 | m |
| 运动时间 | 10 | s |
| 斜距 | 60–280 | m |

---

### 图 5. 相位误差与三维空变性

![Fig.5 (a)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/9450557e75217a9e5da3024bcea48b29dfc36e272d74db8e1a394b2ddfb18b16.jpg)
![Fig.5](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/3c4cb685f3ea63568bdc40b74766cd00f7636267f514a42042661c1dcbbb43b6.jpg)
![Fig.5](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/50d7d80eb7f7d9669eed5a43417a0986d60ffd8188f75f0d6b309ea9075b46cb.jpg)
![Fig.5](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/5b77cc3b544105d79956d44a4195230a4f64f4c606d3d20d7e7d8ce6202d75e4.jpg)
![Fig.5](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/7345b35a0802b790f4a29650e609f5037c79bcf43ae69cc8861fef502847c50f.jpg)
![Fig.5](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/b7034db1df07338ee51fc990ed823300a2d980f0ec6c079b353cfddac2f3301f.jpg)
![Fig.5](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/6e342c60a3d19b0b3cae08227d28cd413e4bbbc058976aa8a9a1c962a5406778.jpg)
![Fig.5](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/4b07df6c8c9533dfc742716cb6cfd6ea6c7b7589bf15f48f77fd4dfe1e9eb118.jpg)

> **图 5.** 点 $P_A$ 的相位误差，分别由 (a) $x(n_s)$、(b) $\Delta y_c(n_s)$、(c) $\Delta z_c(n_s)$、(d) $\alpha(n_s)$、(e) $\gamma(n_s)$ 引起；以及 (f) $P_A$ 与 $P_B$、(g) $P_A$ 与 $P_C$、(h) $P_A$ 与 $P_D$ 的相位误差差。

**解释**：五个运动参数（阵列中心 $x_c,y_c,z_c$ + yaw $\alpha$ + roll $\gamma$，pitch $\beta$ 不影响斜距）**都会引入相位误差**，而且误差同时沿**运动维 $n_s$**和**阵列维 $n_m$**变化。(f)–(h) 分别对应沿运动方向、阵列方向、斜距方向的相位误差差，直接证明相位误差具有**三维空变性（3-D SVME）**——这正是传统"空间不变相位误差"自聚焦失效的根本原因。

---

### 图 6. 仿真/分析中加入的运动参数真值

![Fig.6 (a)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/d75e818c688c470ca9099eadbe349b797f7f954a6ef6715c92eb5a0150f7f479.jpg)
![Fig.6 (b)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/047a0374e183b51fb3a9f9248753ea25c5e378a4ec0a726842ee28dd73ca83a1.jpg)

> **图 6.** 分析与仿真中加入的时变运动参数真值。(a) 阵列中心的三维轨迹偏差；(b) 阵列的偏航角与横滚角。

**解释**：这是整个仿真的**运动真值（motion ground truth）**。未知轨迹偏差由随机时变三维加速度积分生成，yaw/roll 按图中曲线设置；与图 12 的场景真值一起构成仿真实验的"标准答案"。

---

### 图 7. 所提方法流程图

![Fig.7](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/4d0ae109bacd501345104fd814d943817c4a1710f140285a2182964edfe5e353.jpg)

> **图 7.** 本文方法的流程图。

**解释**：整体流程 = 子孔径 3-D FFBP 粗聚焦 → 选取高 SCR 局部区域 → 局部 SPECAN 三维成像 → 时相关估计局部位置 + 二维最大对比度优化估计局部相位误差 → 解缠得到局部斜距误差 → WLSE 反演五参数运动 → 更新 APC 后重新 3-D FFBP。**关键不在优化器，而在于最终反演的是可重新计算所有 APC 传播距离的物理运动参数。**

---

### 图 8. 三维快速分解后向投影（3-D FFBP）流程

![Fig.8](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/3507096d8c93c36e7d5df91b9842ae30eb4d17cf7b0e642843f32068d05c79fd.jpg)

> **图 8.** 三维快速分解后向投影流程。

**解释**：3-D FFBP 是 3-D BP 的加速算法，适合宽波束与复杂轨迹。它用低分辨率的局部 QPCG 与子孔径 BP 完成子孔径成像，再通过三维重采样逐级融合，得到全分辨率三维图像。局部 QPCG 的三个维度为 $r_{\mathrm{sub}}$（到子孔径中心的斜距）、$\cos\vartheta_m$、$\cos\vartheta_s$，第 $k$ 级网格间距按 Nyquist 条件设置。相比 3-D BP 可大幅降低计算量。

---

### 图 9 / 图 10 / 图 11. 局部处理环节

![Fig.9](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/8eef4c353fd094eb1291fda49230c3cdb3cd51ae539c1ad9faeff7ff161f5a14.jpg)

> **图 9.** 局部区域选取示意图。

**解释**：先在粗图像上选高功率距离单元，再沿运动维与通道维做二维滑窗计算 SCR，逐个选出高 SCR 局部区域（并设保护单元使其尽量分散）。这是"从图像中选观测区域"的规则。

![Fig.10](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/34c24cc70e8eca8cbe91e3082230d09ea873960ebeb928dbebced295b0a68df2.jpg)

> **图 10.** 局部位置估计示例。

**解释**：局部图像严重散焦时，直接取最大幅度像素或最大 SCR 像素都会产生大定位误差；**时相关法**即使图像散焦也能更准确地估计局部区域位置，从而避免后续运动参数估计被放大。

![Fig.11 (a)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/b978974c47ceb1d71f57a41a216874b032da2f2a86a589895f439e19126c2247.jpg)
![Fig.11 (b)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/45c3c610bb2a12791fad9518707aced885053900f845b02ec73ad3b0cf67f7d4.jpg)

> **图 11.** 第 II-C 节点 $P_C$ 的相位误差：(a) 解缠前；(b) 解缠后。

**解释**：最大对比度优化得到的是**缠绕相位**，必须解缠才能换算局部斜距误差（$\Delta \hat R = -\frac{\lambda}{2\pi}\Delta\hat\varphi$）。由于等效阵元位置足够密且阵列运动具有惯性，相位梯度不会剧烈跳变，可用相邻共轭相乘的相位梯度累积完成解缠。

---

### 图 12. 仿真点目标阵列坐标（仿真场景真值）

![Fig.12](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/90397547edf9639555afd3303c4093120e1fcc38314bda0522d1171f20e14919.jpg)

> **图 12.** 仿真中设置的点目标阵列坐标分布。

**解释（核心）**：

- 这里的 **array 指点目标的"阵列"，即仿真场景中一组位置已知的理想点目标（角反射器），不是前面的 MIMO 天线阵列**。
- 每个点都有确定的 AMCS 坐标，并可按式 (11) 换算到 QPCG $(r,\cos\vartheta_s,\cos\vartheta_m)$，是仿真实验的**场景真值（ground truth）**。
- 刻意摆成**覆盖不同三维位置的点阵**，是为了检验自聚焦方法是否在整个场景都能聚焦，而非只在某参考点附近有效——直接针对图 5 揭示的**三维空变**问题。
- 图中标出的 **A、B、C** 是随后 **图 15** 单独展示三维响应的代表点。
- 与图 6（运动真值）共同构成仿真"标准答案"：图 12 = 目标在哪里，图 6 = 雷达怎么错误地运动。
- 后续图 13 / 14 处理的是**同一组含图 6 误差的数据**，比较对象分别为：无自聚焦、三维最小熵自聚焦、基于二维成像的 TDE、本文方法。

---

### 图 13. 四种方法的 3-D FFBP 成像结果（沿斜距方向累积）

![Fig.13 (a)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/f330eb710ccd6b91473b0598772bda3b1bd29db349d22218d2ff0f406c42426d.jpg)
![Fig.13 (b)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/9d736d722b70476a14f570a1b60217edb9748bf175e466b0b2b56f1c9036362d.jpg)
![Fig.13 (c)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/65aca57012f4cadcba0d2f0aa7707fc6cee8e7454851e1905abeaa4a6a3e7424.jpg)
![Fig.13 (d)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/36653e87b4662653f60b9c208cb9aaeb10a0c603c9d4da7a526e2966d492709b.jpg)

> **图 13.** 仿真数据 3-D FFBP 成像结果沿斜距方向观察并累积得到的灰度图（按归一化幅度着色），处理方法分别为：(a) 理想轨迹；(b) 三维最小熵自聚焦；(c) 基于二维成像的 TDE；(d) 本文提出的自聚焦方法。

**解释（核心）**：

- 把三维图像沿**斜距维压掉**，是为了突出比较方法主要散焦的**阵列维（array/MIMO）与运动维（velocity/SAR）**；"聚焦好"意味着能量集中成紧凑点，"散焦"则被拖成长条或大片扩散。
- **(a) 理想轨迹**：假设平台严格走理想直线（不做自聚焦），但数据中已含图 6 的时变误差，距离不匹配产生相位误差，因此严重散焦。这是**基准（baseline）**，不是自聚焦方法。
- **(b) 三维最小熵自聚焦**：只估计**空间不变的二维相位误差**，等价于假设整个场景共用一套误差；但图 5 已证明误差是三维空变的，因此仍严重失焦——说明传统自聚焦不充分。
- **(c) 基于二维成像的 TDE**：试图估计真实轨迹偏差再重新成像，但假设**所有散射点位于二维平面**、且**不能估计姿态角**。而本文仿真是三维场景且含 yaw/roll；长线阵下只估阵列中心轨迹、不估姿态，各阵元真实 APC 仍不准，模型存在明显失配。
- **(d) 本文方法**：同时估计**阵列中心时变三维轨迹偏差 + 姿态角**，据此重算所有 APC 与传播距离，再 3-D FFBP，因此能实现全局聚焦。
- 注意：图 13 已把斜距维累积掉，只能证明阵列维/运动维聚焦良好，**尚不能单独证明三维定位正确**——因此还需要图 14、图 15。

---

### 图 14. 三维成像结果的点云对比

![Fig.14 (a)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/eacee4f60ba6a07a7ea7d4154ee732df7fc347683ce920cd10e11d5e3cf9c830.jpg)
![Fig.14 (b)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/1539042c62e719779ffde95e19d794f669f6ed04b769a3733f96a80bda12c62b.jpg)
![Fig.14 (c)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/ebfa3cc07ee6a6880af6d49dc63e91e0c7a0efa2045a98cf6a75ab3c2a3ff45e.jpg)
![Fig.14 (d)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/de787b37107a76b81591d60cc10e520a550687ee568a9114829d2822b3b1bc0b.jpg)

> **图 14.** 仿真三维成像结果的点云图，分别由 (a) 理想轨迹、(b) 三维最小熵自聚焦、(c) 基于二维成像的 TDE、(d) 本文提出的自聚焦方法处理。

**解释（核心）**：

- 点云由**固定幅度阈值检测（fixed amplitude threshold detection）**得到：对完整三维图像矩阵取固定幅度门限，只保留高于门限的强散射三维像素。
- 与图 13 相比，图 14 **保留了完整三维定位信息**，因此既能看到"是否聚焦"，也能看到"是否聚焦到了正确位置"（可与图 12 的真值坐标直接比对）。
- 失焦会让同一真实目标的能量扩散到许多三维像素上，点云变得**更厚、更散、更大**——点云扩散本身就是失焦的直接表现。
- **(a)** 完全不动误差校正 → 点云明显扩散；**(b)** 只补偿空间不变二维相位误差 → 参考区以外的点仍散焦；**(c)** TDE 不估姿态角，阵元真实 APC 不准 → 点云位置偏差仍在；**(d)** 本文方法反演出轨迹 + 姿态后重算每个目标的斜距历史，点云**聚焦良好且位置更准确**。
- 三维点目标分布在不同位置、误差传递矩阵 $\psi$ 各不相同，因此图 14 真正验证的是**三维空变误差（3-D SVME）是否被正确处理**，而不只是"图像更清晰"。
- 逻辑链：图 12（真值场景）→ 加图 6（运动真值）形成散焦数据 → 四种方法处理 → 图 13（二维观察）/ 图 14（三维观察）→ 图 15（单点细节）/ 图 16（运动参数残差）。

---

### 图 15 / 图 16. 后续验证（单点响应与运动参数残差）

![Fig.15 (a)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/4ad1eb506a6b9e76dc4643329081a1a72f4ee7e9a63e258a7bd3c5c13be9f858.jpg)
![Fig.15 (b)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/bd453d16830857d63b5cd1d96c87ef852277f121ab2b3a063ea0f3568aba4d3f.jpg)
![Fig.15 (c)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/9d8b2486cd29b281d917350484a14c4273a57add74132f52ddb585415e6af8c0.jpg)
![Fig.15 (d)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/8367473629fb1cda48fd552fb46d8817e6dccc313bff7b0350a59c79226f55b1.jpg)

> **图 15.** 仿真成像中图 12 所标点 A–C 的三维响应，分别由 (a) 理想轨迹、(b) 三维最小熵自聚焦、(c) 基于二维成像的 TDE、(d) 本文提出的自聚焦方法处理。

**解释**：图 12 中 A、B、C 三个典型点的**局部细节放大**，检查三个维度上的主瓣/旁瓣是否集中。本文方法聚焦质量最好，进一步说明其对 3-D SVME 的适用性。

![Fig.16 (a)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/e39df5600bb571f848c4142b3ae3c383d823a2ca0a6b7348d40249b2d2b8e79e.jpg)
![Fig.16 (b)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/06e0743774005d7a455cce53b3d8f5f1b6b8678f9aca1635954575584337a742.jpg)
![Fig.16 (c)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/d2f8871c6a934ae75077cc57005fa286fa4d7e275e13f3713076801fd215de09.jpg)
![Fig.16 (d)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/00054bebaa4096d835c4a9258cd4fb9fdd16c6d28525bfaedfd2b8df84d8d206.jpg)
![Fig.16 (e)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/20fdc7f9b68279a1cfd531aab8b71345270d473d6a1dc306dd0f173edba32f76.jpg)
![Fig.16 (f)](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/21f8b043f4dbcceb48fc13ca49c03c2c608fc808edb93e5f08285ba7fcbee9c8.jpg)

> **图 16.** 仿真中运动误差估计结果。(a)(d) 基于二维成像的 TDE 得到的三维轨迹误差估计结果与估计误差；(b)(e) 本文方法得到的阵列中心三维轨迹误差估计结果与估计误差；(c)(f) 本文方法得到的阵列姿态角估计结果与估计误差。

**解释**：直接对比估计值与真实运动参数（图 6）。TDE 的轨迹估计残差过大，无法聚焦；本文方法对轨迹与姿态角的**残余估计误差小**，其引起的残余相位误差 **小于 π/4 rad**，可忽略，从运动参数层面解释了图 13、14 的聚焦结果。

---

### 图 17. 实测所用 LA-MIMO 雷达

![Fig.17](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/3e7504f32413fe8978a733953df29c28dd96d987078b4a44ee48dbe0c25cb156.jpg)

> **图 17.** 实验中使用的 LA-MIMO 雷达。

**解释**：Ku 波段 LA-MIMO 雷达，16 发 16 收，发射/接收**调频连续波（FMCW）**，工作在**时分复用**模式：同一时刻仅一个发射通道发射、全部接收通道同时接收，并在不同时段切换发射通道。

---

### 图 18. UGV LA-MIMO SAR 层析成像实验几何

![Fig.18](https://cdn-mineru.openxlab.org.cn/result/2026-09-20/26ffdf66-b891-4f90-b1a6-3e5ad9352bcf/96e0b4d8d5e68f486a63ceed1de5773de750d1e531fc40cac260f6ff84381fc1.jpg)

> **图 18.** UGV LA-MIMO SAR 层析成像实验几何。

**解释**：雷达**垂直安装**在履带式 UGV 上、沿地面运动；观测场景为北京理工大学中心教学楼西侧（红框区域）。点云坐标转换到 $O-X_{cv}Y_vU$ 系：$U$ 为天向、$Y_v$ 为速度方向、$X_{cv}$ 为跨速度方向。实测系统无 IMU/INS，波束/带宽约 800 MHz（原文写作 beamwidth）、航迹长约 3.3 m；由于传动结构简单、人工控制与地面起伏，轨迹弯曲且姿态时变。通道间幅相误差（CAPE）已用文献 [31] 方法校准，平均速度由 map drift 法 [32] 估计，但未知复杂轨迹误差与姿态角仍导致自聚焦前的三维图像明显散焦。

---

## 一句话主线

> 宽波束 LA-MIMO SAR 的运动误差是**时变 + 三维空变**的；只估空间不变相位、或只估阵列中心轨迹而不估姿态角，都不足以聚焦整个场景。本文用**局部自聚焦 + WLSE 反演阵列中心三维轨迹偏差与 yaw/roll**，重算全部 APC 后再 3-D FFBP，从而同时改善**聚焦质量**与**三维定位精度**。
