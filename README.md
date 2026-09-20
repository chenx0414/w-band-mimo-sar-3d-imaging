# README.md

## 项目简介

本文件夹存放"W 频段机载毫米波测绘雷达"项目的相关资料与仿真程序。体制为
**下视稀疏 MIMO-SAR 三维成像**，采用"三维分维处理、再合成"思路：距离压缩
（拍频维）→ 跨航迹压缩（576 虚拟通道）→ 方位压缩（SAR 快照维）。

## 目录结构

```
w波段\
├─ README.md                      本说明
├─ docs\                          项目文档与原始资料
├─ imaging_simulation_matlab.m    三维成像仿真主脚本（MATLAB）
├─ sim2_mimo_20and15mm_test.m     方案 §7.1.3 布阵设计的阵列仿真
├─ w三维成像_仿真报告.md          仿真报告正文（Markdown，含公式逐行推导）
└─ simulation_report\             仿真报告成品（HTML）与出图脚本
```

### docs\ — 文档与资料

```
docs\毫米波线阵三维成像雷达详细方案设计（公开）.docx   项目总体设计方案
docs\毫米波线阵三维成像雷达详细方案设计（公开）.pdf    同上，PDF 版
docs\MinerU_markdown_毫米波线阵三维成像雷达详细方案设计（公开）_*.md
                                                     方案设计的 MinerU 提取稿
docs\W波段_作用距离20260107（公开）.xlsx             项目设计参数
docs\MinerU_markdown_W波段_作用距离20260107（公开）_*.md
                                                     设计参数的 MinerU 提取稿
docs\三维成像仿真说明.md                             仿真的运行方法、模型说明与工程化取舍
```

### simulation_report\ — 仿真报告

```
simulation_report\仿真报告.html      仿真报告（单文件、图件内嵌），含参数分类、
                                     算法选择依据、结果分析、保真度评估与已知局限
simulation_report\公式逐行详解.html  分维处理版仿真公式的逐行详解（ELI5）
simulation_report\make_report_figs.m 报告出图与数值汇总脚本（不修改主脚本）
simulation_report\figs\              报告用图件（运行 make_report_figs.m 生成）
simulation_report\report_numbers.txt 报告引用的数值汇总（运行后生成）
```

## 运行仿真

主脚本 `imaging_simulation_matlab.m` 坐标约定：`x` 为方位向（沿航迹，SAR 孔径）、
`y` 为距离向（跨航迹，MIMO 阵元方向）、`h` 为高度向。

```matlab
cd('D:\workspace\00-LearnDFT\w波段');
imaging_simulation_matlab;
```

脚本直接打开 5 组 Figure 窗口，不导出 PNG：

1. 三维观测几何；
2. MIMO 阵列布阵与 TDMA 时序；
3. MIMO-SAR 三维融合点云（-10 dB 阈值，按高度着色，点大小随幅度）；
4. 三个维度分别的剖面；
5. 三维点扩展函数。

数值结果写入 `simulation_output_matlab`：

- `三维分维处理结果.mat`：三维体数据 `cube`、各维坐标轴、目标真值与定位误差等；
- `仿真参数摘要.txt`：波形、去斜、时序、分辨率与定位误差等参数摘要。

> 目录中若存在 `01_*.png`~`10_*.png` 等图件与 `MIMO成像结果.mat` 等文件，为早期
> 版本遗留产物，当前脚本不再生成，可忽略或删除。早期的 Python 版仿真脚本
> （`imaging_simulation.py`）及其依赖文件 `requirements-imaging.txt` 已不再维护，
> 现以 MATLAB 版为准。

### 生成报告图件与数值

```matlab
cd('D:\workspace\00-LearnDFT\w波段\simulation_report');
make_report_figs;
```

该脚本调用一次主仿真，将 5 张图件导出到 `simulation_report\figs`，并把报告正文
引用的数值写入 `simulation_report\report_numbers.txt`。

## 关键参数（详见 `simulation_output_matlab\仿真参数摘要.txt`）

| 项目 | 取值 |
|------|------|
| 载频 / 带宽 / 脉宽 | 93.6 GHz / 800 MHz / 5 µs（LFM + 去斜） |
| 拍频采样 / 点数 | 200 MS/s / 1001 点（无模糊斜距窗 187.4 m） |
| 平台高度 / 速度 | 5000 m / 41.67 m/s |
| PRF / TDMA 时隙 | 66 kHz / 24（快照率 2750 Hz，快照 363.64 µs） |
| 阵列 | 24 发 × 24 收 → 576 等效相位中心（虚拟孔径 1.4975 m） |
| 方位合成孔径 / 快照数 | 12.0 m / 769（采样间隔 15.625 mm） |
| 数据立方体 | 576 通道 × 769 快照 × 1001 拍频采样 |
| 名义分辨率（方位/距离/高度） | 0.6673 m / 5.3471 m / 0.1874 m |
| 实测 -3 dB 宽度 | 0.95 m / 7.60 m / 0.267 m（Hann 加权，展宽 ≈1.42） |
