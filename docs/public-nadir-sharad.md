# SHARAD 真实近下视二维对照

2026-11-10。先记录模型预测，再执行 `src/public_nadir_sharad.m`。数据是单天线火星轨道下视雷达，结果仅为沿轨—距离二维；不是 W 波段机载三维实验，也不涉及粗图重建细图。

## 数据与必须保留的处理事实

采用 [PDS EDR E_0168901_002_SS19_700_A](https://pds-geosciences.wustl.edu/mro/mro-m-sharad-3-edr-v1/mrosh_0001/data/edr01xxx/edr0168901/e_0168901_002_ss19_700_a.lbl)：4551 条记录，每条 3600 个 int8 电压样点，已经星上四脉冲求和及 8 bit 静态量化。标签与实际类型位均为无启用相位补偿；头内 `PHASE_COMPENSATION_STEP` 非零不代表该功能开启。输出数据量只统计收到的 EDR，不能反推被星上处理丢弃的逐脉冲样本。

[PDS EDR 规范](https://pds-geosciences.wustl.edu/mro/mro-m-sharad-3-edr-v1/mrosh_0001/document/edrsis.pdf)规定 fc=20 MHz、B=10 MHz、fs=80/3 MHz、PRI=1428 μs。本条目的接收起点为

\[
t_{0,n}=W_n/f_s+\mathrm{PRI}-11.98\,\mu\mathrm{s},
\]

其中 W_n 来自每记录的 `RECEIVE_WINDOW_OPENING_TIME`。aux 提供 Mars IAU 2000 坐标系中的位置、速度和温度。距离压缩采用最近温度的实测参考 chirp；原始压缩输出快时间间隔为 2/fs，真空距离采样约 11.24 m。脚本将频谱零填充四倍，实际显示／插值间隔为 2.811 m；零填充不提高带宽分辨率，后者仍约 15 m。参考频谱存储格式见 [CALINFO](https://pds-geosciences.wustl.edu/mro/mro-m-sharad-3-edr-v1/mrosh_0001/calib/calinfo.txt)。

## 先验几何与公式

实测轨迹高度约 306 km，中心频率波长 λ_c≈15 m。SHARAD 的 B/fc=0.5，不能只按中心频率检查书中的相位阈值；相同路程差在频带上端产生更大相位。最终窗口按 f_max=fc+B/2=25 MHz、λ_min=c/f_max≈12 m 计算：

\[
L=\sqrt{R_0\lambda_{\min}}\approx1.92\,\mathrm{km},\qquad
\rho_{a,c}\approx\frac{\lambda_c R_0}{2L}\approx1.20\,\mathrm{km}.
\]

这里 ρ_a,c 只是中心频率处的名义方位尺度；由于窗口按频带上端缩短，不能再直接把 L/2 当作中心频率分辨率。输出间隔仍取 L/4≈0.479 km；总孔径取约 3L，保持当前 12 m／4 m 方案的比例，共九个完整窗口。离散输入取理想左右端点外侧相邻记录，微小跨度差异单独报告。实际轨迹有约 −13.7 m/s 径向速度，轨道径向与局部速度法线约差 0.23°。直接把每行解释为严格行星正下方，会多出线性相位项，书中曲率上界并不控制它。

成像前对九个块逐一计算精确球面距离差，在距离 ROI 的两端和中心检查 4πf_max|R_n(q_m(r))−r|/c，并断言其最大值小于 π/2。中心载频处的相位另外保存。原按中心频率选取的窗口在 25 MHz 处会超过阈值，故不作为最终实验。

因此图像物理位置采用**局部零多普勒近下视截面**。令块中心位置为 p_m、单位速度为 e_m、径向向下单位向量为 d_m，则

\[
b_m=\frac{d_m-(d_m\cdot e_m)e_m}{\|d_m-(d_m\cdot e_m)e_m\|},
\quad q_m(r)=p_m+r b_m.
\]

这只是对输出位置的定义，不对回波逐脉冲补偿到某个目标。各行共用绝对双程时延标尺后，同距离单元直接复数平均：

\[
I_U(m,r)=\frac1{N_m}\sum_{n\in B_m}s_n(2r/c).
\]

若距离压缩采用负物理载频解析分量，s_n 的点响应相位为 +2πfcτ，球面 BP 为

\[
I_{BP}(m,r)=\frac1N\sum_n
s_n\!\left(2\|p_n-q_m(r)\|/c\right)
\exp\!\left[-j4\pi\|p_n-q_m(r)\|/\lambda\right].
\]

未聚焦与 BP 使用同一批 EDR，统一幅度归一化与色标。预测粗图中心载频方位尺度约 1.20 km，同输入 BP 名义尺度约 0.40 km；不把地形纹理宽度当点目标分辨率。实际轨道曲率造成的偏离须用精确距离复核，不能仅引用理想公式。

## 相位约定核验与实测限制

PDS CALINFO 给出正混频号，而[公开 SHARAD 处理器作者实现](https://github.com/mchristoffersen/sharad-tools/blob/master/rangeCompress/code/matlab/complex_Mult.m)使用相反的混频号。[SHARAD 科学团队在 PDS 发布的处理讲义](https://pds-geosciences.wustl.edu/workshops/SHARAD_MARSIS_Mar14/Campbell_SHARAD-PROCESSING.pdf)明确发射波形从 25 MHz 降至 15 MHz；本地实测参考 chirp 还原为基带后频率上升，因此对应负物理频率的解析分量。代码据此使用 exp(−j2π(fs−fc)t) 混频，而非按实测图好看来挑符号。

脚本先用实测参考 chirp 合成已知延时的实带通信号，验证选定解析分量、接收起点相位和 BP 符号一致，再处理实测。选取负物理载频分量后，统一时间原点需乘 exp(+j2πfc t0,n)，这属于 EDR 接收时窗坐标恢复，不是目标相位补偿。另把具有已知球面延时的点响应送入与实测共用的 BP 函数，检查真值位置及偏离位置响应。

图中的距离为真空等效斜距，不是地下实际深度；没有介电常数或地表高程真值。此样本太阳天顶角约 92°，不做电离层自聚焦、姿态增益校正或多通道三维推断；保留原始数据与处理后的复数结果供复核。实测图像和统计量以脚本产物为准。

## 实际结果：2026-11-10

已用 MATLAB R2021b／MACI64 实际运行 [public_nadir_sharad.m](../src/public_nadir_sharad.m)。最终采用 297 条 EDR，实际总孔径 5758.490 m；理想的 3L 为 5746.336 m，差异来自包含左右端点外侧相邻的记录。窗口全长 **1915.445 m**、步进 **478.861 m**，输出九条复数距离像。最高频率与距离 ROI 两端、中心的精确几何核查给出最大相位 **1.4335 rad < π/2**；中心载频处为 1.1431 rad。

按中心载频计算，粗图名义方位尺度约 **1197.2 m**，同输入 BP 约 **398.2 m**。这两个数是预测尺度，不是从实测地形测出的点目标分辨率。

![真实近下视回波：距离压缩输入、九行粗图及同输入 Full BP](../output/public-nadir-sharad/comparison.png)

右上为九行粗图；左下为直接处理同一批原始记录的 BP，采用 100 m 的显示网格并包含全部九个粗图位置；右下为这些相同位置上的 BP。三张输出共用幅度色标，左上原始距离像单独归一化。两方法都保留了相对距离约零处的连续回波界面；粗图沿轨变化较平滑，BP 显示中心附近更局部的起伏。没有散射点真值，不能由这些纹理或亮度差直接宣称已测得分辨率提升。图中的界面也不在缺少地形与介质资料时擅自标成某个地下层。

实现核查包括：实测标定 chirp 的已知延时测试，相位误差 **3.62×10⁻⁷ rad**、相对幅度误差 **1.73×10⁻⁵**；已知球面点响应经过与实测共用的 BP 函数后，真值位置为最大响应，归一化峰值 **0.99138**，外侧核查点最大幅度 **0.07497**。这些测试说明算子与声明模型一致，不能代替实测电离层、姿态及硬件标定验证。窗口相位及幅度诊断见[诊断图](../output/public-nadir-sharad/diagnostics.png)。

| 成本项 | 九行粗图 | 同九行网格 BP |
|---|---:|---:|
| 同一距离 ROI 的 complex double 载荷 | 92,304 B | 3,046,032 B 原始距离像 |
| 相对复数输入载荷 | **1/33，约 3.03%** | 100% |
| 距离压缩 | 0.0504 s | 0.0504 s |
| 绝对距离坐标统一 | 9.3191 s | 在 BP 路径取样中处理 |
| 滑窗求和／BP 累加 | 0.0320 s | 0.6609 s |
| 本次处理合计 | **9.4016 s** | **0.7113 s** |

粗图前缀和包含 195,505 次复加／减和 5,769 次平均尺度运算；同网格 BP 有 1,713,393 次距离插值／载波相位累加。原始 EDR 的 int8 电压载荷是 1,069,200 B，与上述 complex double 距离像是不同表示，不能混作压缩分母。

**当前 MATLAB 实现的粗图并未比同网格 BP 更快。** 开销主要在先把每条距离像插值到共同绝对距离坐标；本轮不为追求加速另加优化路线。数据缩减与运行加速分别报告。单次时间受主机状态影响，不能当作稳定基准。供观察的额外密集 BP 共耗 2.5696 s，未用它代替同网格 BP 的时间。

全部读数见 [metrics.json](../output/public-nadir-sharad/metrics.json)、[costs.csv](../output/public-nadir-sharad/costs.csv)、[quality.csv](../output/public-nadir-sharad/quality.csv)和[运行日志](../output/public-nadir-sharad/run.log)。源码 SHA-256：`e0668d61b7b9c9b96f6a9174b08f42a3a4a13a56bf29c65b6b30aff4f3f40973`。这是公开原始回波上的近下视二维验证；机载下视多通道三维数据仍缺，不能由本结果补足该证据。

## 复现

仓库根目录执行 `python3 tools/fetch_public_nadir.py`，按 `tools/sharad-sample.json` 获取并校验九个必要文件；随后执行 `cd src && matlab -batch "public_nadir_sharad"`。结果在 `output/public-nadir-sharad/`，复数缓存为外置卷 `results/public-nadir-sharad/results.mat`。`run.log` 保存实际 MATLAB 版本、平台、脚本 SHA256 与完成标记。

成本分开记录：EDR 的 int8 电压字节数；相同距离 ROI、相同 complex double 表示下的输入和九行输出载荷；距离压缩、绝对时延坐标恢复、滑窗求和与 BP 累加耗时。同网格 BP 耗时是最终计算中九个对应列的实测累加，不把额外 100 m 显示网格的总时长冒充同网格成本。解码、预测、相位验证、绘图和存盘不计入算法处理时间；未优化的 MATLAB 单次时间只描述这次实现。
