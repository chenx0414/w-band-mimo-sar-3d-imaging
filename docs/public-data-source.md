# 公开相干原始数据与重建记录

本仓库实际下载并处理电子科技大学作者发布的 **3DRIED — Multiple_Targets (6)**。它是近场二维机械扫描的复数 FMCW ADC 数据，包含深度信息；不是二维 SAR 图像、点云或渲染结果。代码入口为 [public_sar_3d.m](../src/public_sar_3d.m)，运行证据及论文图在 [output/public-data](../output/public-data/)。

## 第一方出处与取得方式

- 数据论文：S. Wei et al., *3DRIED: A High-Resolution 3-D Millimeter-Wave Radar Dataset Dedicated to Imaging and Evaluation*, Remote Sensing **13**, 3366 (2021)，[DOI: 10.3390/rs13173366](https://doi.org/10.3390/rs13173366)。
- [作者仓库](https://github.com/zzzc1n/3DRIED)链接到[作者公开 Google Drive 子集](https://drive.google.com/drive/folders/1uAGWl5MaZvJ4tQD80L7e2vEhXynUmUpq)。
- [本次场景原始 MAT](https://drive.google.com/file/d/1qt5Y5xUGdbtxSxYyu7-eczoOSD9KuOQc/view)大小 **714,245,776 bytes**，SHA-256：`53ddd14c11ab7303a64f00d95c0eff02eccc22129bf68f296dd9a557423ae138`。
- [作者预处理脚本](https://drive.google.com/file/d/1Bhx74RHr252Kgshr-JVeVnbpm7qMyfMi/view)大小 2,253 bytes，SHA-256：`600c71e7c20b2159e0449aa7c4f5642f99c9d484ec40cb652f1e6a5cdbd66da2`。本仓库按其公开坐标及扫描校正规则重新实现预处理。
- 默认外置位置：`/Volumes/wangsr/w-band-sar-study/datasets/3dried/multiple_targets_6/output_rawdata.mat`。

下载命令（只有 Python 标准库依赖）：

```sh
python3 tools/fetch_public_sar.py
cd src
matlab -batch "public_sar_3d"
```

工具对文件大小、MAT 文件头、SHA-256 以及出处生成外置 `manifest.json`。同目录的 optical.jpg 与 author_3d.jpg 是作者的场景照片和重建参考，未作为重建输入；仓库的论文图由自己的 MATLAB 运行生成。原始数据不进入 Git。

作者仓库要求引用原论文，当前未附独立数据许可证。本仓库保留来源及校验信息，不重新分发原始数据；论文的开放获取许可不能自动解释为原始数据的独立许可。

## 实际文件核验

MATLAB 已读出 `adcRawData.data` 为 **1 × 82,413 cell**，每个元素为 **1 × 4 × 256 single complex**；维度分别对应单 chirp、4 接收通道与快时间。这里选择接收通道 1，以单收发通道的等效单站几何重建，未混用未经校准的通道。

| 参数 | 数值及来源 |
|---|---|
| 起始频率 | MAT 的 `rfParams.startFreq = 77 GHz` |
| FMCW 斜率 | MAT 的 `freqSlope = 70.294998168945312 MHz/µs` |
| ADC 采样率 | MAT 的 `sampleRate = 5 Msps` |
| 快时间点数 | 256；`f[n] = 77 GHz + slope × n / Fs` |
| ADC 时间窗对应带宽 | 3.59910390625 GHz；`slope × 256 / Fs` |
| 名义距离分辨率 | `c/(2B) = 0.0416482 m`（使用精确光速）；MAT 字段的 0.0416770 m 使用近似光速，实际窗函数会展宽主瓣 |
| 孔径 | 407 × 200，采样步距 1 mm × 2 mm，边到边 0.406 m × 0.398 m |
| 蛇形扫描 | 交替反转水平扫描序；每行前应用作者的 `floor(row/200 × 43)` 累积点偏移 |
| 使用回波 | 81,400 条 × 256 复数样点；其余采集帧不用于本场景规整孔径 |

作者预处理脚本把 78.8 GHz 记为中心频率；本实现沿用该中心频率约定，以 MAT 的 **77 GHz 起频**构造样点频率。文件未提供 ADC startTime，因此这一首样点 RF 频率采用显式模型假设。ADC 启动延迟会改变有效 RF 首频，其定义见 [TI SWRA553](https://www.ti.com/lit/pdf/SWRA553)，不能直接当作传播距离偏置。采样带宽也采用实际 ADC 时间窗，不能直接用论文给出的整段 77–81 GHz 替代。原文表格的孔径轴命名与脚本不同，这里统一用 x、y 表示两个扫描方向，z 表示离孔径法向距离。

## 三维算子与验证

采用独立实现的三维距离徙动算法：先将每个频率的二维孔径数据作空间 FFT，再由球面色散关系 `kz² = (4πf/c)² − kx² − ky²` 作 Stolt 插值，沿 kz 变换出深度，最后做横向逆变换。正拍频 IQ 对应 `exp(+i 4π f R/c)`；深度使用 FFT 并恢复非零 $k_z$ 起点的复相位，横向使用 IFFT。保留复数体数据及物理坐标，投影图、深度剖面、三维阈值体素图均从同一个体生成。

脚本还独立生成同一孔径上的球面单点回波，通过完全相同的重建函数，检查 x、y、z 的符号、定位和尺度。已知点位为 `(24, −34, 577) mm`，允许误差分别为 `(2, 3, 5) mm`。点定位检查是算法实现验证，不能替代实物真值误差测量。体素间隔也不能解释为分辨率。

独立球面路径 BP 在同一横向位置重建深度切片，与 RMA 的最强响应深度比较；该检查直接处理原始 IQ，不依赖 Stolt 插值。原论文表 2 给出目标距离 55–60 cm，因此同时展示 0.50–0.70 m 区域和完整 0.35–1.30 m 体。完整体包含目标、背景及可能的多径响应；本次没有根据参考图施加统一距离平移。

最新运行参数、单点误差、BP 深度核验、实测体峰值、运行时间及原始数据和脚本哈希，以 [metrics.json](../output/public-data/metrics.json) 为准；完整复数体保存在外置 `results/public-data/multiple_targets_6_volume.mat`。本数据能检查实际宽带相干三维聚焦，但近场机械扫描不能直接替代机载长距离 MIMO SAR 子孔径数据压缩的性能验证。

脚本还在上述同一份回波上生成 Raw、Ref-K1、Ref-K4、Bank-K4 四组压缩系数，并使用同一 RMA 重建。系数文件保存为外置 `results/public-data/compressed_<配置>.mat`，文件路径、实际系数比例和耗时记录于 `metrics.json` 的 `compression` 字段；比较表见 [compression_metrics.csv](../output/public-data/compression_metrics.csv)。处理定义、边界处理及实验结论统一见[核心稿第 7.4 节](paper.md#74-实测回波的压缩与三维重建)。

## 其他公开源核查

[AFRL GOTCHA 官方说明](https://www.sdms.afrl.af.mil/index.php?collection=gotcha)确实包含八个仰角的相位历史，适合多 pass 三维成像，但其[公开下载入口](https://www.sdms.afrl.af.mil/index.php?collection=registration)要求注册账号，本次没有取得它。Michigan 作者的 [FMCW-SAR-3D-FFT 仓库](https://github.com/AdityaMuppala/FMCW-SAR-3D-FFT)公开链接在本次访问时返回 404。本次成果以实际取得并可读取的 3DRIED 为准。
