---
creation date: 2026-09-15
aliases:
tags:
---

> **文档状态**：这是**早期学习笔记**（分维处理版的草稿）。正式报告已由
> `W 波段机载稀疏 MIMO-SAR 三维成像仿真报告.md` 取代。文中的 `D:\workspace\00-LearnDFT\w波段`
> 绝对路径属于**更早的项目根，不在本仓库内**（已核 git 全历史）；为存历史，路径保留原样。
> 坐标与术语以仓库根 `GLOSSARY.md` 为准。

前置知识:
后置知识:
xzc：
三维：
24 发 24 收：24x24=576
576 个等效相位中心 = 576 个虚拟通道 = 576 个回波

|     项      |     值     |           说明            |
| :--------: | :-------: | :---------------------: |
| 脉冲重复频率 PRF |  66 kHz   | PRI = 1/PRF = 15.152 µs |
|    发射脉宽    |   5 µs    |        占空比 33.3%        |
|  接收（守听）窗口  | ≈10.15 µs |      发射结束后关发射、开接收       |
 TDMA（时分）：分为 24 个时隙，24 个发射通道轮流发射，每个时隙一个发射通道，接收端是 24 路并行接收，所以每个发射时隙能同时拿到 24 个接收通道的数据，24 个时隙拼出 24×24 = 576 个等效相位中心。一次时隙就是 PRI = 1/PRF = 15.152 µs，所以需要 24 个时隙才能采集一次完整数据（576 个等效相位中心），所以，方位向采样率为 PRF/24 = 2750 Hz，所以一次完整采样所需时间为 $\frac{1}{2750}  \text{s} \approx 363.64\ \mu\text{s}$ ，因为飞机在运动（期间已经飞过了 15.15 mm），所以这一次完整采集的数据中不止在距离向，还在方位向；所以这 576 个回波分布在"24 个沿航迹位置 × 24 个跨航迹通道"
如果忽略沿航迹（24 个采样点的间隔 14.52 mm），把 576 个回波当成跨航迹共位，横向角只偏差 0.068 rad (3.9°) ，偏差 ≤0.10 m，即分辨单元（5.347 m）的 1.9%
[[MIMO 测角原理]] 

| 步骤                      | 依据                                                                                                                                                                         | 结果                                                                |
| ----------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------- |
| ① 采样间隔 $\Delta x$       | 抽样定理：方位采样率 $\ge 2V/D \rightarrow \Delta x \le D/2 = 18.37\ \text{mm}$（$D = \lambda/\theta_{\text{az}} = 36.7\ \text{mm}$，$\theta_{\text{az}} = 5^\circ$）                   | 继承原设计的 $15.625\ \text{mm}$（$=1/64\ \text{m}$，比 Nyquist 细 18%，留余量） |
| ② 孔径长度 $L_{\text{sar}}$ | 分辨率指标：实测 $-3\ \text{dB} \le 1\ \text{m}$；因 Hann 加权展宽 ~1.41 倍，需 $\rho_{\text{nom}} \le 0.70\ \text{m} \rightarrow L \ge \lambda H/(2\times0.70) \approx 11.4\ \text{m}$（临界） | 取 $12.0\ \text{m}$（留 6% 裕量）                                       |
| ③ 采样点数 $N_{\text{s}}$   | 由①②相除                                                                                                                                                                      | $N_{\text{s}} = L/\Delta x + 1 = 12/0.015625 + 1 = 769$ ✅         |
在 方位向 SAR 内，忽略 14.52 mm 的沿航迹铺开的代价是 0.02% 的幅度损失，定位与分辨率完全没有影响
一次快照就是 576 个通道，我们先定采样间隔为 15.625 mm，合成孔径长为 12 m ，则采样点数为 769 个
拍频，在 PRI = 1/PRF = 15.152 µs 的发射脉宽 5 µs 内采样 1001 个点（ $1001 = f_s × T_p+1 = 1000+1$ ）
- 采样率 $f_s$ = $200 MS/s$ 
-  发射脉宽 $T_p$ = $5 μ s$ 
采集的数据为三维数据 576 x 769 x 1001 

|                 |            |                                        |                       |
| --------------- | ---------- | -------------------------------------- | --------------------- |
| 带宽 $B$          | 800M       |                                        |                       |
| 照射环带 $\Delta R$ | 93.6 m     |                                        |                       |
| 照射环带拍频          | 99.9 MHz   | $\Delta f_b =\frac{2B}{c T_p}\Delta R$ |                       |
| 需要的最小采样率 $f_s$  | 199.8 MS/s |                                        | $f_s$ 需要大于 2 倍的照射环带拍频 |
| 无模糊窗 $W$        | 187.4 m    | $W =  c_of_s/(2K_r)$                   | 由采样率决定                |
方位向 SAR 成像使用 [[RD 算法]]，仿真使用平面波（非球面波），所以不需要进行 RCMC 
# w 三维成像

## 一、设计要求 → 参数选型

### 1.1 任务书硬指标（方案 §5.3）
| 序号  |      指标      |        要求值        |                             方案符合性结论                             |
| :-: | :----------: | :---------------: | :-------------------------------------------------------------: |
|  1  | **高程方向分辨率**  |    **优于 1 m**     |                   §9.1.1：160 MHz → 0.9375 m ✓                   |
|  2  |  **方位向分辨率**  |    **优于 1 m**     | §9.1.2：配置 $\Delta t = 0.2198\ \text{s}$（v=38.9 m/s）→ 0.9375 m ✓ |
|  3  | **测绘带宽（下视）** | **1.2 ~ 1.92 km** |         §9.1.3：俯仰波束 22°、下视角 0°、H=5000 m → **1.94 km** ✓         |

### 1.2 分系统指标
**天线分系统指标（表 6-9）**

| 指标                          | 要求值           |
| :-------------------------- | :------------ |
| 频率范围                        | 93 ~ 95 GHz   |
| 中心频率                        | 94 GHz        |
| 工作带宽                        | 2 GHz         |
| 收发天线增益                      | ≥ 23.0327 dBi |
| 水平波束宽度 $\theta_{\text{az}}$ | ≥ 5°（沿航迹）     |
| 垂直波束宽度 $\theta_{\text{el}}$ | ≤ 22°（俯仰/跨航迹） |

### 1.3 设计链总览（指标 → 参数）
```
高程向 < 1 m ──► 调频带宽 B ──► 调频斜率 K_r = B/T_p ──► 距离门 c₀/(2B)
方位向 < 1 m ──► 合成孔径 L_sar ──► 采样间隔 Δx（抽样定理）──► 采样点数 N_s
幅宽 1.2~1.92 km ──► 俯仰波束 22° ──► 照射环带 ΔR_swath ──► 最大拍频 ──► 采样率 f_s
跨航迹分辨率(6.6672 m) ──► 虚拟孔径 L_v ──► 布阵（栅瓣判据 d < λ/(2sinθ_max)）
方位采样率 2V/D ──► 系统 PRF = 24 × 2V/D ──► TDMA 时隙 → 快照率/快照时长
```


**对应代码：参数装配后的自检断言（时序自洽 / 采样率奈奎斯特 / 距离窗覆盖）**

```matlab
assert(numel(y_rx) == 24 && numel(y_tx) == 24, '收发阵元必须各为 24 个。');
assert(numel(unique(round(y_pc(:), 9))) == numel(y_pc), '等效相位中心出现重合，等效阵列不成立。');
assert(abs(f_snap - f_prf/N_slot) < eps, '方位快照率与 TDMA 时隙数不自洽。');
assert(f_s >= f_s_min, '去斜采样率不满足照射环带的奈奎斯特条件。');
assert(dR_win > 2*dR_swath, '无模糊斜距窗必须覆盖照射环带（含裕量）。');
assert(max(0-dR_t3) < -min(dR_gate) && max(0-dR_t3) > 0, '目标超出保留的距离门范围。');
```

### 1.4 高度向：分辨率 → 带宽
由 $\rho_h = \dfrac{c_0}{2B}$ 反解带宽：

$$B = \frac{c_0}{2\rho_h} = \frac{3\times 10^8}{2\times 1} = 150\ \text{MHz}\ (\rho_h = 1\ \text{m}),\qquad 160\ \text{MHz}\ (\rho_h = 0.9375\ \text{m})$$

| 口径        |     带宽      |   $\rho_h$   | 出处                  |
| :-------- | :---------: | :----------: | :------------------ |
| 通道带宽      |   800 MHz   |   0.1874 m   | 方案射频链路（93.2–94 GHz） |
| §9.1.1 论证 |   160 MHz   |   0.9375 m   | 表 8-1               |
| **本仿真采用** | **800 MHz** | **0.1874 m** | 与硬件一致，指标大幅富余        |


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
B_h      = 800e6;                              % LFM 调频带宽 (Hz)，决定高度分辨率 c_0/(2*B_h)
T_p      = 5e-6;                               % 发射脉宽 (s)
K_r      = B_h/T_p;                            % 调频斜率 (Hz/s)
rho_h    = c_0/(2*B_h);                        % 高度向理论分辨率 (m)
```

### 1.5 方位向：分辨率 → 孔径 → 点数
**第一步：由指标反推孔径**

$$\rho_a = \frac{\lambda H_p}{2L_{\text{sar}}}\quad\Longrightarrow\quad L_{\text{sar}} = \frac{\lambda H_p}{2\rho_a}$$

含 Hann 加权展宽 1.44 倍，实测 $-3\ \text{dB}=1.44\rho_a \le 1\ \text{m}$ 要求 $\rho_a \le 0.70\ \text{m}$：

$$L_{\text{sar}} \ge \frac{3.2029\times10^{-3}\times 5000}{2\times 0.70} \approx 11.4\ \text{m（临界）}\quad\Longrightarrow\quad \text{取 } 12.0\ \text{m}$$

**第二步：由抽样定理定采样间隔**

$$\text{PRF}_{az} \ge \frac{2V}{D},\qquad D = \frac{\lambda}{\theta_{\text{az}}} = \frac{3.2029\ \text{mm}}{5^\circ} = 36.7\ \text{mm}\ \Longrightarrow\ \Delta x \le \frac{D}{2} = 18.37\ \text{mm}$$

取 **15.625 mm**（$=1/64$ m，比 Nyquist 细 18%），与原始设计（10 m/641 点）保持同一时间密度。

**第三步：点数由两者相除**

$$N_s = \frac{L_{\text{sar}}}{\Delta x} + 1 = \frac{12.0}{0.015625}+1 = \mathbf{769}$$

| 阶段       | $L_{\text{sar}}$ |  $\Delta x$   |  $N_s$  | 名义 $\rho_a$  |  实测 $-3$ dB  | 结论        |
| :------- | :--------------: | :-----------: | :-----: | :----------: | :----------: | :-------- |
| 临界值      |      11.4 m      |   15.638 mm   |   730   |   0.702 m    |   1.000 m    | ✗ 压线      |
| **本次落地** |    **12.0 m**    | **15.625 mm** | **769** | **0.6673 m** | **0.9500 m** | ✅ 留 6% 裕量 |

> **💡 三个量只有两个自由度：** $\Delta x$ 受抽样定理约束、$L$ 受分辨率约束，$N_s$ 是被决定的（$N_s = L/\Delta x + 1$）。12.0 m 恰为 15.625 mm 的整数倍（$768\times0.015625=12$），所以点数与间隔都整齐。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
L_sar    = 12.0;                               % 方位向合成孔径长度 (m)
N_s      = 769;                                % 方位快照数 = L_sar/15.625mm + 1
lambda_c = c_0/f_c;                            % 中心波长 (m)
k_c      = 2*pi/lambda_c;                      % 中心波数 (rad/m)
x_a    = linspace(-L_sar/2, L_sar/2, N_s).';   % 方位快照质心位置 (m)，N_s x1
```

### 1.6 跨航迹：虚拟孔径与布阵
**需求侧：** 方案表 6-5 给出 0° 俯仰方向（两程阵列方向图定义）分辨率 **6.6672 m**。

**实现侧：** 24 发（表 6-4）+ 24 收（表 6-3，间隔 60 mm）→ 576 个等效相位中心，虚拟孔径

$$L_v = \max(y_v) - \min(y_v) = \mathbf{1.4975\ m}\quad\Longrightarrow\quad \rho_y = \frac{\lambda H_p}{2L_v} = \mathbf{5.3471\ m}$$

**布阵的采样要求（不是 λ/2，而是"栅瓣不能落进照射带"）：**

$$d < \frac{\lambda}{2\sin\theta_{\max}} = \frac{3.2029\ \text{mm}}{2\sin 11^\circ} = \mathbf{8.39\ mm}$$

| 虚拟阵元间隔 | 第一栅瓣位置 $q=\lambda/(2d)$ | 对应地面 $x$ | 是否在照射带（±972 m）内 |
|:--:|:--:|:--:|:--:|
| 2.5 mm | 0.641 | ±3203 m | 带外 ✓ |
| 5.0 mm | 0.320 | ±1601 m | 带外 ✓ |
| **7.5 mm** | **0.214** | **±1068 m** | **带外 ✓（余量 10%）** |

> **💡 MIMO 的真正价值：** 若按 $\lambda/2=1.6\ \text{mm}$ 填满 1.4975 m 孔径需要 **936 个阵元**；MIMO 只用 **48 个物理阵元**（24 发 + 24 收）就合成 576 个虚拟通道，**阵元数省 19.5 倍**，代价是靠不规则布阵 + 加窗把栅瓣压到 −61 dB（表 6-5）。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
d_rx     = 0.060;                              % 接收阵元间距，沿距离向 (m)
y_rx = (0:23).'*d_rx;                          % 接收阵元距离向位置 (m)，24x1
y_tx = [-0.115 -0.100 -0.085 -0.070 ...
        -0.050 -0.035 -0.020 -0.005 ...
         0.015  0.030  0.045  0.060 ...
         1.325  1.340  1.355  1.370 ...
         1.390  1.405  1.420  1.435 ...
         1.455  1.470  1.485  1.500].';        % 发射阵元距离向位置 (m)，24x1
y_pc = (y_tx + y_rx.')/2;                     % 等效相位中心 (m)，24x24：第 k 行 = 第 k 个时隙（发射阵元），第 j 列 = 接收阵元
y_v  = y_pc(:);                                % 展开为 576x1 虚拟通道位置 (m)，c = k + (j-1)*24
L_v  = max(y_v) - min(y_v);                    % 虚拟孔径长度 (m)
```

### 1.7 时序：PRF / TDMA / 快照率
| 步骤                   | 公式                                                                  | 结果                      |
| :------------------- | :------------------------------------------------------------------ | :---------------------- |
| ① 方位采样需求             | $2V/D$                                                              | 2270 Hz（即按 $D/2$ 采样）    |
| ② 系统 PRF（TDMA 24 时隙） | $24 \times 2270$                                                    | 54.5 kHz → **取 66 kHz** |
| ③ 方位快照率              | $f_{\text{snap}} = \text{PRF}/24$                                   | **2750 Hz**             |
| ④ 快照时长               | $T_{\text{snap}} = 24\times\text{PRI}$                              | **363.64 µs**           |
| ⑤ 快照期间平台前进           | $v_a T_{\text{snap}}$                                               | **15.15 mm**            |
| ⑥ 时隙间隔/快照内跨度         | $\Delta x_{\text{slot}} = v_a\text{PRI}$；$23\Delta x_{\text{slot}}$ | **0.631 mm / 14.52 mm** |
| ⑦ 收发时序               | 发射 $T_p=5\ \mu s$ + 接收 $\text{PRI}-T_p = 10.15\ \mu s$              | 占空比 33.3%               |

> **⚠️ 66 kHz 的发射遮蔽问题：** 5000 m 双程时延 33.35 µs ≈ 2.2 个 PRI，回波会落在某个 PRI 的**发射段**（接收静默）。用 66 kHz 时可用观测窗只剩约 3.05 µs（应 5 µs）→ 等效距离分辨率退化到 ~1.64 m。**可行的 PRF 区间**为 ≤26 kHz、35.3–52.1 kHz、70.6–78.2 kHz 等；66 kHz 落在禁区，建议与设计方核对（54.4 kHz 是方案表中 22°/5° 列给出的值）。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
v_a      = 41.6666667;                         % 平台沿方位向速度 (m/s) (150 km/h)
f_prf    = 66e3;                               % 硬件脉冲重复频率 (Hz)
PRI      = 1/f_prf;                            % 脉冲重复周期 (s)
N_slot   = 24;                                 % TDMA 时隙数 = 发射通道数
T_snap   = N_slot*PRI;                         % 一个完整快照时长 (s)
f_snap   = 1/T_snap;                           % 方位快照率 (Hz) = PRF/N_slot
dx_slot  = v_a*PRI;                            % 快照内相邻时隙的沿航迹间隔 (m)
delta_slot = ((0:N_slot-1).' - (N_slot-1)/2)*dx_slot;   % 快照内各时隙相对质心的沿航迹偏移 (m)
```

### 1.8 波形与采样率 $f_s$ 的推导
**第一步：照射环带的斜距跨度**（俯仰波束在地面切出的环带）

$$\Delta R_{\text{swath}} = \sqrt{H_p^2 + (H_p\tan\tfrac{\theta_{\text{el}}}{2})^2} - H_p = \sqrt{5000^2+972^2}-5000 = \mathbf{93.6\ m}$$

> 下视几何的红利：地面环带宽 1944 m，但**斜距只变化 93.6 m**。

**第二步：环带边缘的最大拍频**

$$f_{b,\max} = K_r\cdot\frac{2\Delta R_{\text{swath}}}{c_0} = 1.6\times10^{14}\times\frac{2\times 93.6}{3\times10^8} = \mathbf{99.89\ MHz}$$

**第三步：奈奎斯特 → 采样率下限**

$$f_s \ge 2 f_{b,\max} = \mathbf{199.78\ MS/s}\quad\Longrightarrow\quad \text{取 } \mathbf{f_s = 200\ MS/s}\ (\text{余量 }0.1\%)$$

**第四步：无模糊窗与距离门**

$$W = \frac{c_0 f_s}{2K_r} = \mathbf{187.4\ m}\ (= 2.00\times \Delta R_{\text{swath}}),\qquad \Delta R_{\text{bin}} = \frac{W}{N_b} = \frac{c_0}{2B_h} = \mathbf{0.1872\ m}$$

**第五步：拍频采样点数**

$$N_b = f_s T_p + 1 = 200\times10^6 \times 5\times10^{-6} + 1 = \mathbf{1001}$$

**灵敏度检查（波束一变宽就失效）：**

| 俯仰波束 | $\Delta R_{\text{swath}}$ | $f_{b,\max}$ | $f_s$ 下限 | 200 MS/s 够吗 |
|:--:|:--:|:--:|:--:|:--:|
| 14° | 37.5 m | 40.1 MHz | 80.2 MS/s | ✓ |
| 20° | 77.1 m | 82.3 MHz | 164.7 MS/s | ✓ |
| **22°（本设计）** | **93.6 m** | **99.9 MHz** | **199.8 MS/s** | **✓（压线）** |
| 25° | 121.4 m | 129.6 MHz | 259.2 MS/s | ✗ |
| 30° | 176.4 m | 188.3 MHz | 376.5 MS/s | ✗ |


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
theta_el = 22;                                 % 俯仰波束宽度 (deg)，决定下视照射环带
dR_swath = sqrt(H_p^2 + (H_p*tand(theta_el/2))^2) - H_p;      % 环带斜距跨度 (m)
f_b_max  = K_r*2*dR_swath/c_0;                 % 环带最大拍频 (Hz)
f_s_min  = 2*f_b_max;                          % 去斜采样率下限 (Hz)，f_s >= f_s_min
f_s      = 200e6;                              % 取硬件设计值 200 MS/s（满足 f_s >= f_s_min，见下方断言）
N_b      = round(f_s*T_p) + 1;                 % 拍频采样点数 (N_b-1 = f_s*T_p)
R_ref    = H_p;                                % 去斜参考斜距 (m)，取平台正下方
assert(f_s >= f_s_min, '去斜采样率不满足照射环带的奈奎斯特条件。');
assert(dR_win > 2*dR_swath, '无模糊斜距窗必须覆盖照射环带（含裕量）。');
```

### 1.9 五个数字的来源汇总
| 数字 | 维度 | 由什么决定 | 公式 |
|:--:|:--|:--|:--|
| **576** | 跨航迹/通道 | 物理阵元数（24×24） | $N_{tx}\times N_{rx}$ |
| **769** | 方位 | 分辨率指标 + 抽样定理 | $L_{\text{sar}}/\Delta x + 1$ |
| **1001** | 拍频/距离 | 采样率 × 脉宽 | $f_sT_p+1$ |
| **48** | 距离门 | 场景斜距跨度 | $\lceil \Delta R_{\text{scene}}/\Delta R_{\text{bin}}\rceil$ + 裕量 |
| **121 / 133** | 成像栅格 | 显示选择（覆盖范围 ÷ 步长） | $L/\Delta + 1$（非物理量） |

---


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
tgt_3 = [-3.5 -15.0 1.0 1.00; ...
          2.5  -5.0 3.0 0.85; ...
         -1.5   7.0 5.0 0.90; ...
          3.5  17.0 7.0 0.75];                 % 三维目标
R_t3 = sqrt((H_p-tgt_3(:,3)).^2 + tgt_3(:,1).^2 + tgt_3(:,2).^2);   % 各目标斜距 (m)，4x1
u_t3 = tgt_3(:,1)./R_t3;                       % 各目标方位向方向余弦
v_t3 = tgt_3(:,2)./R_t3;                       % 各目标距离向方向余弦
dR_t3 = R_t3 - R_ref;                          % 各目标相对参考斜距 (m)，4x1
x_3 = linspace(-6, 6, 121);                    % 方位向 (m)
y_3 = linspace(-22, 22, 133);                  % 距离向 (m)
G   = 48;                                      % 保留的距离门数
dR_gate = -8.4 + (0:G-1)*dR_bin;               % 距离门相对参考斜距 (m)，覆盖 -8.4 ~ +0.4 m
h_gate  = -dR_gate;                            % 距离门对应的名义高度 (m)（场景中心近似）
```

## 二、回波模型：从发射 chirp 到三维相位分解

> **对应代码核心公式：**
> $$s(m,c,t) = \sum_{t} A_t \cdot e^{-j2k_c(x_m+\delta_k)u_t} \cdot e^{-j2k_c y_{\text{pc}}(c) v_t} \cdot e^{-j2k_{\text{eq}}(t) \Delta R_t}$$

### 2.1 符号定义
在推导前，先锁定各物理量与索引的含义：

| **符号**                               | **含义**                                         | **本仿真取值**                                                                 |
| ------------------------------------ | ---------------------------------------------- | ------------------------------------------------------------------------- |
| $m$                                  | 方位快照索引                                         | $1 \dots 769$                                                             |
| $x_m$                                | 第 $m$ 个方位快照质心的沿航迹位置                            | $-6 \dots +6\text{ m}$ ($769$ 个)                                          |
| $\delta_k$                           | 快照内第 $k$ 个时隙相对质心的沿航迹偏移                         | $\pm 7.26\text{ mm}$ (跨度 $14.52\text{ mm}$)                               |
| $y_{\text{tx}}(k), y_{\text{rx}}(j)$ | 发射阵元 $k$ 与接收阵元 $j$ 的跨航迹位置                      | $0 \dots 1.38\text{ m}$                                                   |
| $c = (k,j)$                          | 虚拟通道编号                                         | $576 = 24 \times 24$                                                      |
| $y_{\text{pc}}(c)$                   | 等效相位中心 $\frac{y_{\text{tx}}+y_{\text{rx}}}{2}$ | $576$ 个                                                                   |
| $R_t$                                | 目标的**单程**斜距                                    | $\sqrt{(H_p-h)^2 + x^2 + y^2}$                                            |
| $u_t, v_t$                           | 方位 / 跨航迹方向余弦                                   | $u_t = \frac{x_t}{R_t}, v_t = \frac{y_t}{R_t}$                            |
| $R_{\text{ref}}, \Delta R_t$         | 去斜参考斜距、相对参考斜距                                  | $R_{\text{ref}} = 5000\text{ m}$；$\Delta R_t = R_t - R_{\text{ref}}$      |
| $\tau, \tau_{\text{ref}}$            | 回波时延、参考时延                                      | $\tau = \frac{2R}{c_0}$；$\tau_{\text{ref}} = \frac{2R_{\text{ref}}}{c_0}$ |
| $t$                                  | **快时间**（脉冲内时间，$0 \dots T_p$）                   | $1001$ 个采样点                                                               |
| $k_c, k_{\text{eq}}(t)$              | 载波波数、去斜等价波数                                    | $k_c = 1961.8\text{ rad/m}$；$k_{\text{eq}} \in [0, 16.76]\text{ rad/m}$   |
> **一句话记住三个索引：**
> - `m` 管**方位**（飞机飞到哪了）
> - `c` 管**跨航迹**（用哪对收发阵元）
> - `t` 管**高度/距离**（脉冲内什么时刻）

### 2.2 七步公式推导过程
#### 第 ① 步：发射信号 —— 一个音调匀速升高的 Chirp
发射的线性调频信号（LFM）表达为：
$$s_{\text{tx}}(t) = \exp \left[ j2\pi \left( f_c t + \frac{1}{2}K_r t^2 \right) \right], \quad 0 \le t \le T_p$$
- **瞬时频率：** $f(t) = \frac{1}{2\pi}\frac{d\phi}{dt} = f_c + K_r t$（从 $f_c - \frac{B}{2}$ 升到 $f_c + \frac{B}{2}$）
#### 第 ② 步：回波信号 —— 延迟 $\tau$ 与衰减 $A$
经过双程传播后的接收回波为：
$$s_{\text{rx}}(t) = A \cdot s_{\text{tx}}(t - \tau), \quad \tau = \frac{R_{\text{tx}} + R_{\text{rx}}}{c_0}$$
- **直觉解释：** 延迟 $\tau$ 即信号传播的总路程除以光速（发出去 $R_{\text{tx}}$，回来 $R_{\text{rx}}$）。
#### 第 ③ 步：去斜 (Dechirp) —— 混频得到差频信号（关键步）
利用延迟到场景中心的参考 Chirp $s_{\text{ref}}(t) = s_{\text{tx}}(t - \tau_{\text{ref}})$ 对回波进行共轭相乘（混频）：
$$s_b(t) = s_{\text{rx}}(t) \cdot s_{\text{ref}}^*(t)$$
展开相位项并整理，得到：
$$s_b(t) = A \cdot \exp \left[ j2\pi \left( -f_c \Delta\tau - K_r t \Delta\tau + \frac{1}{2}K_r (\tau^2 - \tau_{\text{ref}}^2) \right) \right]$$
其中 $\Delta\tau = \tau - \tau_{\text{ref}}$。代入单站等效的双程关系 $\Delta\tau = \frac{2\Delta R}{c_0}$，上式各项的物理意义如下：
1. ** $-2\pi f_c \Delta\tau \to -2k_c \Delta R$ **：载波双程相位差（常数项，在本仿真中省略）。
2. ** $-2\pi K_r t \Delta\tau \to -2k_{\text{eq}}(t) \Delta R$ **：**拍频相位**，其中 $k_{\text{eq}}(t) \equiv \frac{2\pi K_r t}{c_0}$。拍频频率 $f_b = K_r \Delta\tau = \frac{2K_r \Delta R}{c_0}$ 正比于距离差 $\Delta R$。
3. ** $+\pi K_r (\tau^2 - \tau_{\text{ref}}^2)$ **：残余视频相位（RVP），假设已通过前级补偿处理。
> **结论：** 去斜后的拍频项化简为：
> $$\exp\left(-j2k_{\text{eq}}(t)\Delta R\right)$$
#### 第 ④ 步：跨航迹方向展开 —— 引入 $y_{\text{pc}}$ 与 $v_t$
接收/发射阵元沿 $y$ 方向偏移 $y_{\text{off}}$ 时，目标在 $y_t$。对斜距做泰勒展开：
$$R(y_{\text{off}}) = \sqrt{(H_p-h)^2 + x^2 + (y_{\text{off}}-y_t)^2} \approx R_t - y_{\text{off}} \left(\frac{y_t}{R_t}\right) + \frac{y_{\text{off}}^2}{2R_t}$$
对“1 发 + 1 收”路程相加：
$$R_{\text{tx}} + R_{\text{rx}} \approx 2R_t - (y_{\text{tx}} + y_{\text{rx}})v_t + \frac{y_{\text{tx}}^2 + y_{\text{rx}}^2}{2R_t}$$
定义**等效相位中心 (APC)** $y_{\text{pc}} = \frac{y_{\text{tx}} + y_{\text{rx}}}{2}$ 以及收发间距 $\Delta = y_{\text{tx}} - y_{\text{rx}}$，代入后得：
$$R_{\text{tx}} + R_{\text{rx}} \approx 2R_t - 2y_{\text{pc}}v_t + \frac{y_{\text{pc}}^2}{R_t} + \frac{\Delta^2}{4R_t}$$
其中线性项 $-2y_{\text{pc}}v_t$ 代入载波相位，即得到跨航迹相位因子：
$$\exp\left(-j2k_c y_{\text{pc}} v_t\right)$$
#### 第 ⑤ 步：沿航迹方向展开 —— 引入 $(x_m + \delta_k)$ 与 $u_t$
飞机飞到 $x_p$ 时，目标的单程斜距为：
$$R(x_p) = \sqrt{(H_p-h)^2 + (x_p-x_t)^2 + y_t^2} \approx R_t - x_p u_t + \frac{x_p^2}{2R_t}$$
代入 $x_p = x_m + \delta_k$（快照质心 + 时隙偏移），线性项代入载波相位，即得到方位相位因子：
$$\exp\left(-j2k_c(x_m + \delta_k)u_t\right)$$
_(注：二次平方项 $\frac{x_p^2}{2R_t}$ 对应方位调频率，在合成孔径处理中作为公共项统一补偿)_
#### 第 ⑥ 步：双基地 $\to$ 单基地等效
忽略第 ④ 步中的高阶残余项 $\frac{\Delta^2}{4R_t}$：
$$R_{\text{tx}} + R_{\text{rx}} \approx 2 R(y_{\text{pc}})$$
- **物理意义：** “1 发 + 1 收”等效于“位于 $y_{\text{pc}}$ 处自发自收的单站阵元”。
- **结果：** $24 \text{ 发射} \times 24 \text{ 接收} \Longrightarrow \mathbf{576 \text{ 个虚拟单站阵元}}$（虚拟孔径到达 $1.4975\text{ m}$）。
#### 第 ⑦ 步：三维合并 —— 导出最终表达式
将第 ③ 步（距离/拍频项）、第 ④ 步（跨航迹项）、第 ⑤ 步（方位项）的相位因子相乘，并对场景内所有点目标 $t$ 求和，即得到代码中所使用的回波模型：
$$\mathbf{s(m,c,t) = \sum_{t} A_t \cdot e^{-j2k_c(x_m+\delta_k)u_t} \cdot e^{-j2k_c y_{\text{pc}}(c) v_t} \cdot e^{-j2k_{\text{eq}}(t) \Delta R_t}}$$

### 2.3 回波分解：三个因子各管一维
回波模型中针对单目标的解构如下：
$$s(m,c,t) = A_t \cdot \underbrace{e^{-j2k_c(x_m+\delta_k)u_t}}_{\text{① 方位因子 (m)}} \cdot \underbrace{e^{-j2k_c y_{\text{pc}}(c)v_t}}_{\text{② 跨航迹因子 (c)}} \cdot \underbrace{e^{-j2k_{\text{eq}}(t)\Delta R_t}}_{\text{③ 距离拍频因子 (t)}}$$
- **核心直觉：** 复数的相位角度里同时编码了三个空间坐标。因为三个因子相互独立（可分），要提取距离/高度信息，只需**专门针对第 ③ 个因子（沿采样点 $t$ 轴）做匹配滤波**，其余两个因子原封不动保留。

#### 🔍 三个相位因子对照表

|**因子**|**物理含义**|**变化维度**|**对应解算步骤**|
|---|---|---|---|
| $e^{-j2k_c(x_m+\delta_k)u_t}$ |方位相位史（斜率 $\propto u$）|方位快照 $m$ (与时隙 $k$)|**③ 方位压缩**|
| $e^{-j2k_c y_{\text{pc}}(c) v_t}$ |跨航迹阵列相位（斜率 $\propto v$）|虚拟通道 $c$ |**② 跨航迹压缩**|
| $e^{-j2k_{\text{eq}}(t) \Delta R_t}$ |距离拍频（频率 $\propto \Delta R$）|快时间采样点 $t$ |**① 距离压缩**|


**对应代码：三个因子在装配时的位置（③ 距离拍频在 `psi`，① 方位 + ② 跨航迹在 `ph_mc`）**

```matlab
    psi = range_resp(dR_gate - dR_t3(t_idx), k_eq, w_t);           % 1 x G 距离响应
    ph_mc = reshape(exp(-1i*2*k_c*x_a*u_t3(t_idx))*exp(-1i*2*k_c*delta_slot.'*u_t3(t_idx)), N_s, N_slot, 1) ...
          .* reshape(exp(-1i*2*k_c*y_pc*v_t3(t_idx)), 1, N_slot, 24);   % 769 x 24 x 24
```

### 2.4 近似与物理代价量化表
推导过程中每一次使用 $\approx$ 所付出的物理代价及在本仿真中的处理方式：

|**近似动作**|**数学/物理操作**|**本仿真中的量化代价**|**仿真中的处理**|
|---|---|---|---|
|**Stop-and-Go 假设**|认为单脉冲内平台静止| $5\mu\text{s} \times 41.67\text{ m/s} = 0.21\text{ mm} \implies \Delta\phi \le 0.001\text{ rad}$ |忽略不计|
|**远场/平面波展开**|仅保留横向位移的线性项|方位二次项 $14.12\text{ rad}$（公共）；跨航迹二次项 $\le 0.1\text{ mm}$ |公共二次项视为已补偿|
|**双基地 $\to$ 单基地**|丢弃 $\frac{\Delta^2}{4R_t}$ 项| $\le 0.113\text{ mm} \implies \mathbf{\le 0.44\text{ rad } (25^\circ)}$；满足 $\frac{\lambda}{8}$ 判据|未建模（属结构化可标定项）|
|**三维可分性近似**|三个相位因子直接相乘|跨阵列斜距变化 $\le 6.3\text{ mm} \implies \Delta\phi \le 0.21\text{ rad}$ |远小于 $\frac{\pi}{2}$，近似严格成立|
|**距离徙动忽略**|忽略跨孔径的斜距弯曲| $\text{RCM} = \frac{L^2}{8R} = 3.6\text{ mm} \ll \text{距离门 } 0.187\text{ m}$ |无需进行 RCMC 校正|
|**忽略 RVP**|忽略 $\pi K_r (\tau^2 - \tau_{\text{ref}}^2)$ |对 $\Delta R = -3\text{ m}$ 约 $\mathbf{671\text{ rad}}$ |假设前级已作标准 RVP 补偿|
|**省略目标公共载频相位**|忽略 $-2k_c \Delta R$ 中的常数项|影响不同目标间绝对相位|省略（使各目标归一化同相）|

### 2.5 为什么该模型允许“分维处理”（可分性）
由于三个因子分别只依赖于三个互不重叠的索引变量：
- $m, k \implies$ 方位维度
- $c \implies$ 跨航迹维度
- $t \implies$ 距离/拍频维度
使得三重求和在数学上完全可拆解为三次独立的匹配滤波：
$$\sum_{m} \sum_{c} \sum_{t} \Big[ \dots \Big] = \left( \sum_{m} \dots \right) \left( \sum_{c} \dots \right) \left( \sum_{t} \dots \right)$$
这也是算法中可以按照 **① 距离压缩 $\to$ ② 跨航迹压缩 $\to$ ③ 方位压缩** 顺次解算的三维处理合法性依据。

## 三、跨航迹 / 距离向（$y$ 轴）：MIMO 阵列

> **这一维的所有指标都出自四个字：阵列测角。** 相位差 → 方向余弦 → 横向距离。下面把该维用到的每个式子都推一遍。

> 3.1~3.5 给指标公式推导，3.6~3.8 给该维的压缩算法（DBF）。

### 3.1 起点：阵元间的相位差 → 方向余弦
单站（或等效单站）阵元位于 $y_{\text{off}}$，目标在 $y_t$，斜距满足

$$R(y_{\text{off}})^2 = R_t^2 + y_{\text{off}}^2 - 2y_{\text{off}}y_t \;\Longrightarrow\; R(y_{\text{off}}) \approx R_t - y_{\text{off}}\,v_t + \frac{y_{\text{off}}^2}{2R_t},\qquad v_t = \frac{y_t}{R_t}$$

双程相位 $\varphi = -2k_cR$，只保留线性项：

$$\boxed{\;\Delta\varphi = 2k_c\,d\,v_t = \frac{4\pi d}{\lambda}v_t\;}\qquad\Longrightarrow\qquad v_t = \frac{\Delta\varphi\,\lambda}{4\pi d}$$

| 阵元间距 $d$ | $v=10^{-3}$ 的相位差 | 无模糊方向余弦 $\lambda/(2d)$ | 对应地面 |
|:--:|:--:|:--:|:--:|
| 2.5 mm | 0.0098 rad | 0.641 | ±3203 m |
| 5.0 mm | 0.0196 rad | 0.320 | ±1601 m |
| 7.5 mm | 0.0294 rad | 0.214 | ±1068 m |

### 3.2 阵列方向图与角度分辨率
对 $N_{ch}$ 个虚拟阵元做加窗匹配滤波（等价 DFT）：

$$I(\Delta v) = \frac{\sum_c w_c\,e^{+j2k_c\,y_v(c)\,\Delta v}}{\sum_c w_c}$$

连续化（均匀、未加窗、孔径 $L_v$）：

$$I(\Delta v) = \frac{1}{L_v}\int_{-L_v/2}^{L_v/2} e^{j2k_c y\,\Delta v}\,dy = \operatorname{sinc}\!\Big(\frac{2L_v\Delta v}{\lambda}\Big)$$

**三个"宽度"要分清（口径不同，能差 2 倍）：**

| 定义 | 公式 | 数值（$L_v=1.4975$ m） |
|:--|:--|--:|
| 单程阵列方向图半宽（峰值→第一零点） | $\Delta v = \lambda/L_v$ | 2.139×10⁻³ rad（0.1226°） |
| **匹配滤波（双程）分辨率（本仿真）** | $\Delta v = \lambda/(2L_v)$ | **1.069×10⁻³ rad（0.0613°）** |
| 未加窗 $-3$ dB 宽 | $0.886\,\lambda/(2L_v)$ | 9.475×10⁻⁴ rad（0.0543°） |
| Hann 加窗 $-3$ dB 宽 | $1.438\,\lambda/(2L_v)$ | 1.538×10⁻³ rad（0.0881°） |

> **为什么会有因子 2：** 单程阵列方向图的相位是 $2\pi p\,u/\lambda$；而成像中每个虚拟阵元的相位是**双程** $4\pi p\,v/\lambda$（去程 + 回程），所以匹配滤波的第一零点在 $\lambda/(2L_v)$，比单程方向图窄一半。

### 3.3 物理分辨率 $\rho_y$：角度 → 地距
小角下横向位移与方向余弦一一对应，$y = R\,v$，取 $R\approx H_p$：

$$\boxed{\;\rho_y = \frac{\lambda H_p}{2L_v} = \frac{3.2029\times10^{-3}\times5000}{2\times1.4975} = 5.3471\ \text{m}\;}$$

| 口径 | 值 |
|:--|--:|
| 名义 $\lambda H_p/(2L_v)$ | 5.3471 m |
| 未加窗 $-3$ dB | 4.7375 m |
| Hann 加窗 $-3$ dB | 7.6907 m |
| **实测 $-3$ dB** | **7.6000 m**（$=1.421\rho_y$） |

**反向核对方案指标：** 方案表 6-5 的 0° 俯仰分辨率 $6.6672$ m 用的是**两程阵列方向图**（含单元方向图）的测角定义：

$$D_x = 2H_p\tan\frac{\theta_{3\text{dB}}}{2},\qquad \theta_{3\text{dB}} = 0.0764^\circ \Longrightarrow D_x = 6.6672\ \text{m}$$

它等效于"有效两程孔径"约 2.40 m，而本模型的虚拟孔径是 1.4975 m（匹配滤波 PSF 定义）→ **两者定义不同，不能直接比大小**，报告里须注明口径。

### 3.4 虚拟孔径 $L_v$ 由布阵表算出
$$y_{pc}(k,j) = \frac{y_{tx}(k)+y_{rx}(j)}{2},\qquad L_v = \max_c y_v(c) - \min_c y_v(c)$$

- $y_{rx}$：0 ~ 1.38 m（间隔 60 mm，表 6-3）；
- $y_{tx}$：−0.115 ~ 1.500 m（表 6-4，两组各 12 个）；
- 结果 $y_v \in [-0.0575,\ 1.44]$ m → $L_v = 1.4975$ m（方案"阵列长度 1.615 m"指的是发射阵元跨度，同量级）。

### 3.5 阵列采样：无模糊角范围与栅瓣判据
阵元间隔 $d$ 使阵列方向图在方向余弦上以 $\lambda/(2d)$ 为周期重复（双程相位 $2k_cdv$ 每增加 $2\pi$ 回到原值）：

$$\Delta v_{\text{amb}} = \frac{\lambda}{2d}$$

要求第一栅瓣落在照射角范围之外：

$$\boxed{\;d < \frac{\lambda}{2\sin\theta_{\max}}\;}\qquad \theta_{\max}=11^\circ \Rightarrow d<8.39\ \text{mm}\ \checkmark\ (\text{实际 }7.5\ \text{mm})$$

| 间隔 | 栅瓣 $q=\lambda/(2d)$ | 地面位置 | 是否在照射带（±972 m）内 |
|:--:|:--:|:--:|:--:|
| 2.5 mm | 0.641 | ±3203 m | 带外 ✓ |
| 5.0 mm | 0.320 | ±1601 m | 带外 ✓ |
| 7.5 mm | 0.214 | ±1068 m | 带外 ✓（余量 10%） |

> **稀疏阵的代价与收益：** 若按整个可见区（$|v|\le1$）无栅瓣，需要 $d\le\lambda/2 = 1.60$ mm → 1.4975 m 孔径要 **936 个阵元**；MIMO 只用 **48 个物理阵元**（24 发 + 24 收）合成 576 个虚拟通道，**阵元数省 19.5 倍**，代价是必须用不规则布阵 + 加窗把栅瓣压到 −61 dB（表 6-5）。

### 3.6 跨航迹压缩（一）：构建导向矩阵与栅格
> **一句话总结：** 跨航迹压缩的实质是**对 576 个 MIMO 虚拟通道沿阵列维做数字波束形成（DBF / 匹配滤波）**，把信号从“虚拟通道域”映射到“跨航迹角度/位置 ($y$) 域”。
为了在跨航迹维度（$y$ 轴）测角与定位，首先将地面的离散候选位置 $y$ 转化为**方向余弦 $v$ **，并构造相对应的阵列相位模板：
$$v_{\text{grid}} = \frac{y_3}{R_{\text{ref}}}, \quad y_3 \in [-22, 22]\text{ m}$$
对于离散的 576 个虚拟阵元位置 $y_v$，导向矩阵 $A_y$（尺寸为 $576 \times 133$）定义为：
$$\mathbf{A_y(c, i) = e^{-j2k_c \cdot y_v(c) \cdot v_i}}$$
- **维度与参数：**
    - $y_3$：设置 $133$ 个成像栅格，跨度 $\pm 22\text{ m}$，采样步长为 $\Delta y = 0.3333\text{ m}$。
    - **采样率过采样：** 跨航迹名义分辨率为 $\rho_y = 5.3471\text{ m}$，栅格步长 $0.3333\text{ m}$ 约为分辨率的 $\mathbf{1/16}$（极高的过采样率，确保后级读准峰值与点扩展函数 PSF 形状）。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
v_grid = y_3/R_ref;                                                  % 跨航迹方向余弦栅格
A_y = exp(-1i*2*k_c*y_v*v_grid);                                     % 576 x 133 导向矩阵
```

### 3.7 跨航迹压缩（二）：波束形成与相干增益
在完成距离压缩的基础上，先对虚拟通道维度施加 **Hann 窗 $w_y$ ** 抑制阵列旁瓣，随后通过导向矩阵的共轭转置 $A_y^\text{H}$ 进行相干叠加：
$$\mathbf{I_y(y, m, g) = \frac{\sum_{c=1}^{N_{\text{ch}}} w_y(c) \cdot R(c, m, g) \cdot e^{+j2k_c \cdot y_v(c) \cdot v(y)}}{\sum_{c=1}^{N_{\text{ch}}} w_y(c)}}$$
#### 物理过程与关键细节：
1. **匹配相位对齐：** 数据中的相位为 $e^{-j \phi}$，使用共轭转置 $A_y^\text{H}$ 相当于乘上 $e^{+j \phi}$，将特定方向 $v$ 上的相位校正为 $e^0 = 1$。
2. **同相相干增益：**
    - **猜对方向（目标所在位置）：** 576 个通道完全同相相加，获得巨大的相干叠加增益：
        $$\text{Gain}_y = 10 \log_{10}(576) \approx \mathbf{27.6\text{ dB}}$$
    - **猜错方向：** 相位随机散开，相互抵消，输出趋近于 0。
3. **归一化：** 模值除以 $\sum w_y$，确保匹配对齐时的目标峰值增益保持为 1（0 dB）。
> **⚠️ 注意：加窗必须按“空间位置”而不是“通道序号”**
> 
> 必须使用 $w_y = 0.5 - 0.5\cos\left(\frac{2\pi(y_v - \min y_v)}{\max y_v - \min y_v}\right)$，若按通道序号直接加窗，由于 MIMO 虚拟阵元位置交错，会导致窗与实际物理空间错配，旁瓣水平将从 $-31\text{ dB}$ 剧烈恶化至 $-6\text{ dB}$。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
w_y    = 0.5 - 0.5*cos(2*pi*(y_v-min(y_v))/(max(y_v)-min(y_v)));   % 跨航迹按位置加 Hann 窗，576x1
R_cube = R_cube .* w_y;                                              % 按位置加窗
I_y = reshape(A_y'*reshape(R_cube, N_ch, []), numel(y_3), N_s, G)/sum(w_y);
```

### 3.8 跨航迹压缩（三）：数据立方体维度演进
经过跨航迹压缩后，数据立方体的第一维从“阵列通道”被投影压缩至“跨航迹空间坐标 $y$”：
- **处理前：** `576 (通道) × 769 (快照) × 48 (距离门)`
- **处理后：** `133 (y 栅格) × 769 (快照) × 48 (距离门)`
保留第 2 维（方位 $m$）和第 3 维（距离门 $g$）的相位信息，继续供第 ③ 步方位压缩处理。

### 3.9 双基地 → 单基地的残差（等效相位中心法的代价）
$$R_{tx}+R_{rx} = 2R(y_{pc}) + \frac{\Delta^2}{4R_t},\qquad \Delta = y_{tx}-y_{rx}$$

判据 $\Delta R < \lambda/8 = 0.40$ mm：本布阵 $\Delta\le1.5$ m → 残差 $\le0.113$ mm → 相位 $\le0.44$ rad（**25°**），满足判据（余量 3.5 倍）但**未建模**，属于结构化的可标定误差。

### 3.10 跨航迹维指标汇总
| 指标 | 公式 | 值 |
|:--|:--|--:|
| 虚拟通道数 | $N_{tx}N_{rx}$ | 576 |
| 虚拟孔径 | $\max y_v-\min y_v$ | 1.4975 m |
| 虚拟阵元间隔 | 由布阵决定 | 2.5 / 5 / 7.5 mm |
| 栅瓣判据 | $\lambda/(2\sin\theta_{\max})$ | 8.39 mm ✓ |
| 角度分辨率（匹配滤波） | $\lambda/(2L_v)$ | 1.069×10⁻³ rad（0.0613°） |
| **物理分辨率** | $\lambda H_p/(2L_v)$ | **5.3471 m**（实测加窗 7.6000 m） |
| 相干增益 | $10\log_{10}576$ | 27.60 dB |
| 双基地残差 | $\Delta^2/(4R_t)$ | ≤0.113 mm（≤25°） |

---

## 四、方位向 / 沿航迹（$x$ 轴）：SAR

> **这一维的核心是"用时间换孔径"**：飞机飞行把单个阵元变成一个长合成孔径。

> 4.1~4.6 给指标公式推导，4.7~4.10 给 RD 方位压缩算法与处理链全景。

### 4.1 起点：平台运动 → 相位史（线性项 + 二次项）
$$R(x_p) = \sqrt{(H_p-h)^2+(x_p-x_t)^2+y_t^2} = \sqrt{R_t^2-2x_px_t+x_p^2} \approx R_t - x_pu_t + \frac{x_p^2}{2R_t}$$

| 项 | 相位贡献 | 大小 | 处理方式 |
|:--|:--|:--:|:--|
| 线性项 $-x_pu_t$ | $-2k_cx_pu_t$ | 斜率 2.747 rad/m（$x_t=3.5$ m） | **测角（保留）** |
| 二次项 $x_p^2/(2R_t)$ | $k_cx_p^2/R_t$ | **14.12 rad = 2.25 圈**（$x_p=6$ m） | **必须补偿（公共项）** |

**二次项对应的方位调频率**（对慢时间求二阶导）：

$$K_a = \frac{2v^2}{\lambda R} = \frac{2\times41.67^2}{3.2029\times10^{-3}\times5000} = \mathbf{216.8\ Hz/s}$$

**方位多普勒带宽：**

$$B_a = K_aT_d = \frac{2vL_{\text{sar}}}{\lambda H_p} = \mathbf{62.4\ Hz}\qquad(T_d = L_{\text{sar}}/v = 0.288\ \text{s})$$

自检：$B_aT_d = 17.98 \approx L_{\text{sar}}/\rho_a = 12/0.6673 = 18$ ✓（独立分辨单元数）

### 4.2 方位方向图与分辨率
$$I(\Delta u) = \frac{1}{L_{\text{sar}}}\int_{-L_{\text{sar}}/2}^{L_{\text{sar}}/2} e^{j2k_cx\Delta u}dx = \operatorname{sinc}\!\Big(\frac{2L_{\text{sar}}\Delta u}{\lambda}\Big)\;\Longrightarrow\;\Delta u = \frac{\lambda}{2L_{\text{sar}}}$$

$$\boxed{\;\rho_a = \frac{\lambda H_p}{2L_{\text{sar}}} = \frac{3.2029\times10^{-3}\times5000}{2\times12} = 0.6673\ \text{m}\;}$$

| 口径 | 公式 | 值 |
|:--|:--|--:|
| 名义 | $\lambda H_p/(2L_{\text{sar}})$ | 0.6673 m |
| 未加窗 $-3$ dB | $0.886\rho_a$ | 0.5912 m |
| Hann 加窗 $-3$ dB | $1.438\rho_a$ | 0.9597 m |
| **实测 $-3$ dB** | — | **0.9500 m** |

> **由指标反推孔径：** 实测 $\le1$ m 要求 $\rho_a\le0.70$ m → $L_{\text{sar}}\ge\lambda H_p/(2\times0.70) = 11.4$ m（临界，实测恰 1.000 m）→ 取 **12.0 m** 留 6% 裕量。

### 4.3 极限分辨率 $\rho = D/2$（与距离无关）
若按整个方位波束驻留时间积累，$L_{\text{sar}} = R\theta_{\text{az}}$，而 $\theta_{\text{az}} = \lambda/D$：

$$\rho_a^{\min} = \frac{\lambda R}{2R\theta_{\text{az}}} = \frac{\lambda}{2\theta_{\text{az}}} = \boxed{\frac{D}{2}},\qquad D = \frac{\lambda}{\theta_{\text{az}}} = \frac{3.2029\ \text{mm}}{5^\circ} = 36.7\ \text{mm}\Rightarrow 18.4\ \text{mm}$$

**物理含义：** 合成孔径长度随距离自动增长（$L_{\text{sar}}\propto R$），所以极限分辨率只由天线方位尺寸 $D$ 决定、**与距离无关**。本仿真为控制数据量只取 12 m 局部孔径，因此用与距离有关的形式 $\lambda H_p/(2L_{\text{sar}})$。

### 4.4 方位采样：$2V/D$ 与 $\Delta x \le D/2$
横向偏移引起的**双程多普勒**：

$$f_D = \frac{2v\,u}{\lambda},\qquad |u| \le \sin\frac{\theta_{\text{az}}}{2}\approx\frac{\theta_{\text{az}}}{2}\approx\frac{\lambda}{2D}$$

单边最大多普勒与奈奎斯特要求：

$$f_{D,\max} = \frac{v\theta_{\text{az}}}{\lambda} = \frac{v}{D} = \frac{41.67}{0.0367} = 1135\ \text{Hz}$$

$$\boxed{\;\text{PRF}_{az}\ \ge\ 2f_{D,\max} = \frac{2V}{D} = 2270\ \text{Hz}\;\Longleftrightarrow\;\Delta x \le \frac{D}{2} = 18.37\ \text{mm}\;}$$

本仿真取 $\Delta x = 15.625$ mm（$=1/64$ m，比要求细 18%，留余量）。

### 4.5 孔径长度、驻留时间与采样点数
$$L_{\text{sar}} = v\,T_d,\qquad N_s = \frac{L_{\text{sar}}}{\Delta x}+1 = \frac{12}{0.015625}+1 = 769$$

| 方案 §9.1.2 表 8-2 | 本仿真 |
|:--|:--|
| v = 38.9 m/s、$\Delta t=0.2198$ s → $L=8.55$ m → $\rho_a=0.9375$ m | $L=12$ m、$T_d=0.288$ s → 名义 0.6673 m / 实测 0.9500 m |

### 4.6 无模糊方位窗
慢时间采样间隔 $\Delta x$ 使角谱以 $\lambda H_p/(2\Delta x)$ 为周期：

$$\text{模糊周期} = \frac{\lambda H_p}{2\Delta x} = \pm512\ \text{m}\;\Longrightarrow\;\text{可用无模糊范围}\ \pm256\ \text{m}$$

而 5° 波束地面足迹为 $\pm H_p\tan2.5^\circ = \pm218$ m → 落在无模糊范围内 ✓（余量 17%）。

### 4.7 方位压缩（一）：构建方位导向矩阵
> **一句话总结：** 方位压缩的实质是**沿 769 个方位快照/时隙维（$m, k$）做距离-多普勒（RD）匹配滤波**，把信号从“合成孔径/快照域”映射到“方位角度/位置 ($x$) 域”，从而完成三维数据立方体的全部聚焦。

方位向包含了平台沿航迹运动的合成孔径历史。将地面的离散候选方位位置 $x$ 转换为**方向余弦 $u$**：
$$u_{\text{grid}} = \frac{x_3}{R_{\text{ref}}}, \quad x_3 \in [-6, 6]\text{ m}$$
对于 769 个快照位置 $x_m$（时隙偏移 $\delta_k$ 已经含在回波数据里，见 二·2.2 第 ⑤ 步推导），方位导向矩阵 $A_x$（尺寸为 $769 \times 121$）定义为：
$$\mathbf{A_x(m, i) = e^{-j2k_c \, x_m \, u_i}}$$
- **维度与参数：**
    - $x_3$：设置 $121$ 个成像栅格，跨度 $\pm 6\text{ m}$（= 合成孔径半长 $L_{\text{sar}}/2$），采样步长为 $\Delta x = 0.1\text{ m}$。
    - **过采样率：** 方位向名义分辨率 $\rho_x = 0.6673\text{ m}$，栅格步长 $0.1\text{ m} \approx \rho_x/6.7$（过采样 6.7 倍），足以读准峰值位置与 PSF 形状。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
u_grid = x_3/R_ref;                                % 方位方向余弦栅格
A_x = exp(-1i*2*k_c*x_a*u_grid);                   % 769 x 121 导向矩阵
```

### 4.8 方位压缩（二）：RD 相干压缩与增益
在完成前两维（距离维、跨航迹维）压缩的基础上，沿方位快照维 $m$ 施加 **Hann 窗 $w_x$** 抑制多普勒旁瓣，随后利用导向矩阵的共轭转置 $A_x^\text{H}$ 进行全孔径相干积分：
$$\mathbf{I(y, x, g) = \frac{\sum_{m=1}^{N_{\text{snap}}} w_x(m) \cdot I_y(y, m, g) \cdot e^{+j2k_c \, x_m \, u(x)}}{\sum_{m=1}^{N_{\text{snap}}} w_x(m)}}$$
#### 物理过程与增益分析：
1. **多普勒相位校正：** 数据中累积的相位历史为 $e^{-j \phi_m}$，匹配滤波乘上 $e^{+j \phi_m}$ 后将全合成孔径长度内的所有快照信号对齐至同相位。
2. **相干叠加增益：**
    - **聚焦位置（目标真实方位）：** 769 个快照同相叠加，获得巨大的合成孔径相干增益：
        $$\text{Gain}_x = 10 \log_{10}(769) \approx \mathbf{28.86\text{ dB}}$$
    - **失配位置：** 呈现为典型的 Sinc 状多普勒主瓣与加窗后的低旁瓣。
3. **归一化处理：** 模值除以 $\sum w_x$，使各维度相干相加后的总响应峰值保持归一化 0 dB（1.0）。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
I_y = I_y .* w_x.';                              % 方位加窗（1x769 隐式扩展）
cube = reshape(A_x'*reshape(permute(I_y, [2 1 3]), N_s, []), numel(x_3), numel(y_3), G)/sum(w_x);   % 三维复图像
cube = flip(cube, 3);                            % 使高度轴递增
h_gate = flip(h_gate);
db_3 = db_norm(cube, -50);                       % 归一化 dB 体数据
```

### 4.9 距离徙动（RCM）：为什么不需要 RCMC
$$\text{RCM} = \frac{L_{\text{sar}}^2}{8R} = \frac{12^2}{8\times5000} = \mathbf{3.6\ mm} \ll \text{距离门 } 0.187\ \text{m}$$

平面波模型下方位二次相位已补偿 → 多普勒频率恒定 → RCMC 是空操作（这也是可以用 RD 算法直接成像的原因）。

### 4.10 方位压缩（三）：最终立方体与处理链全景
经过方位压缩后，数据立方体完成了最后的维度投影，直接生成可用于三维目标检测与成像的最终结果：
- **处理前：** `133 (y 栅格) × 769 (快照) × 48 (距离门)`
- **最终结果：** `121 (x 栅格) × 133 (y 栅格) × 48 (距离门)`
此时，每个网格单元 $(y, x, g)$ 的模值 $\vert{}I(y, x, g)\vert{}$ 即代表该空间三维坐标处的**散射强度（RCS 响应）**。

#### 三维压缩处理链路全景

| **处理步骤**    | **作用维度**              | **矩阵/运算**                       | **物理意义**        | **输出维度**                       |
| ----------- | --------------------- | ------------------------------- | --------------- | ------------------------------ |
| **① 距离压缩**  | 快时间/拍频轴 ($t$: $1001$) | $\text{FFT}_t$ / $\Psi(\delta)$ | 提取高度/斜距切片       | $576 \times 769 \times 48$     |
| **② 跨航迹压缩** | 虚拟通道轴 ($c$: $576$)    | DBF ($A_y^\text{H}$)            | 横向阵列波束形成 ($y$)  | $133 \times 769 \times 48$     |
| **③ 方位压缩**  | 方位快照轴 ($m$: $769$)    | RD 滤波 ($A_x^\text{H}$)          | 合成孔径多普勒聚焦 ($x$) | **$121 \times 133 \times 48$** |


**对应代码：从三维体数据到点云（阈值筛选 + 按幅度定尺寸）**

```matlab
lvl_pc  = -10;                              % 点云幅度阈值 (dB)
mask_pc = db_3 >= lvl_pc;                   % 高于阈值的体素掩膜，121x133x48
[X3, Y3, H3] = ndgrid(x_3, y_3, h_gate);    % 三维体网格
x_pt    = X3(mask_pc);                      % 点云方位向位置 (m)
y_pt    = Y3(mask_pc);                      % 点云距离向位置 (m)
h_pt    = H3(mask_pc);                      % 点云高度 (m)
a_pt    = db_3(mask_pc);                    % 点云归一化幅度 (dB)
sz_pt   = 8 + 16*(a_pt-lvl_pc)/(-lvl_pc);   % 点面积随幅度线性增大 (pt^2)
```

### 4.11 方位维指标汇总
| 指标 | 公式 | 值 |
|:--|:--|--:|
| 合成孔径长度 | $L_{\text{sar}} = vT_d$ | 12.0 m（临界 11.4 m） |
| 采样间隔要求 | $\le D/2$ | 18.37 mm → 取 15.625 mm |
| 快照数 | $L_{\text{sar}}/\Delta x+1$ | 769 |
| 角度分辨率 | $\lambda/(2L_{\text{sar}})$ | 1.335×10⁻⁴ rad（0.00765°） |
| **物理分辨率** | $\lambda H_p/(2L_{\text{sar}})$ | **0.6673 m**（实测加窗 0.9500 m） |
| 极限分辨率 | $D/2$ | 18.4 mm（与距离无关） |
| 方位调频率 | $2v^2/(\lambda R)$ | 216.8 Hz/s |
| 多普勒带宽 | $K_aT_d$ | 62.4 Hz（独立单元 18 个） |
| 无模糊方位窗 | $\lambda H_p/(2\Delta x)$ 的半周期 | ±256 m（足迹 ±218 m ✓） |
| 距离徙动 | $L^2/(8R)$ | 3.6 mm（无需 RCMC） |
| 相干增益 | $10\log_{10}769$ | 28.86 dB |

---

## 五、高度向（$h$ 轴）：距离压缩

> **这一维完全靠带宽。** 雷达唯一能测的几何量是时延；下视几何把时延（斜距）近似 1:1 映射成高度。

> 5.1~5.7、5.10~5.13 给指标公式，5.3/5.8/5.9 给距离压缩算法。

### 5.1 起点：高度 → 斜距（1:1 映射）
$$R = \sqrt{(H_p-h)^2+x^2+y^2} \approx H_p - h + \frac{x^2+y^2}{2(H_p-h)}$$

$$\frac{\partial R}{\partial h} = -\frac{H_p-h}{R} \approx -0.9992\;\Longrightarrow\;\Delta R = R-R_{\text{ref}} \approx -h + \frac{x^2+y^2}{2R}$$

横向位移对斜距的影响只是二阶小量（@y=25 m 时仅 0.0625 m），所以 **"距离门 ≈ 高度切片"**。

### 5.2 分辨率 $\rho_h = c_0/(2B_h)$：三个等价视角
**视角 A（时延—带宽对偶）：** 带宽 $B$ 的信号匹配滤波后的时间分辨率为 $1/B$，双程时延换算成长度：

$$\Delta R = \frac{c_0}{2}\cdot\frac{1}{B}$$

**视角 B（矩形谱的傅里叶对偶）：**

$$I(\Delta R) = \int_{-B/2}^{B/2} e^{-j\frac{4\pi f'\Delta R}{c_0}}df' = B\cdot\operatorname{sinc}\!\Big(\frac{2B\Delta R}{c_0}\Big)\;\Longrightarrow\;\Delta R = \frac{c_0}{2B}$$

**视角 C（离散拍频的 Dirichlet 核）：**

$$\sum_n e^{+j2k_{\text{eq},n}\Delta R}\ \text{第一零点}\;:\; N_b\cdot\frac{2\Delta f\Delta R}{c_0}=1\;\Longrightarrow\;\Delta R = \frac{c_0}{2N_b\Delta f} = \frac{c_0}{2B}$$

$$\boxed{\;\rho_h = \frac{c_0}{2B_h} = \frac{3\times10^8}{2\times800\times10^6} = 0.1874\ \text{m}\;}$$

−3 dB 宽：未加窗 $0.886\rho_h = 0.1660$ m（实测 0.1650 m ✓）；Hann 加窗 $1.438\rho_h = 0.2695$ m（实测 0.2670 m）。

### 5.3 距离压缩（一）：匹配滤波与距离响应 $\Psi(\delta)$
> **一句话总结：** 距离压缩的实质是**沿快时间/拍频轴（1001 个采样点）做匹配滤波（等价 FFT）**，把信号从“频率/时间域”映射到“距离门（高度切片）域”。

对去斜拍频信号沿 $t$ 轴做匹配滤波（加窗积分），定义**距离响应函数**：
$$\Psi(\delta) = \frac{\sum_{n=0}^{N_b-1} w_{t,n} \cdot e^{+j 2 k_{\text{eq},n} \cdot \delta}}{\sum_{n=0}^{N_b-1} w_{t,n}}$$
其中：
- $\delta = \Delta R_{\text{gate}} - \Delta R_{\text{target}}$ 为“猜测的距离门”与“目标真实距离”之差。
- $k_{\text{eq},n} = \frac{2\pi K_r t_n}{c_0}$ 为第 $n$ 个采样点的等价波数。
- $w_{t,n}$ 为拍频轴上的加窗系数（如 Hann 窗）。
#### 物理过程解读：
1. **当 $\delta = 0$（猜对距离）**：指数项变为 $e^{j0} = 1$，所有采样点同相相加，输出达到最大值 $\Psi(0) = 1$（峰值）。
2. **当 $\delta \neq 0$（猜错距离）**：相位随 $n$ 快速旋转，加窗相干叠加后互相抵消，输出衰减。
3. **输出形状**：$\Psi(\delta)$ 的模值呈现为带旁瓣的 Sinc 状曲线，其第一零点位于 $\delta = \pm \frac{c_0}{2B_h} = \pm 0.1874\text{ m}$。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
function psi = range_resp(delta, k_eq, w_t)
%RANGE_RESP 去斜距离压缩的归一化解析响应（加窗 Dirichlet 核）：
%   psi(dR) = sum_n w_t(n)*exp(+1i*2*k_eq_n*dR)/sum(w_t)
% delta 为任意相对斜距行矢量，k_eq 为等价波数偏移列矢量，w_t 为拍频维窗。
    psi = reshape(w_t.'*exp(1i*2*k_eq*delta(:).')/sum(w_t), size(delta));
end
```

### 5.4 去斜拍频：距离 → 音高
$$f_b = K_r\frac{2\Delta R}{c_0}\;\Longrightarrow\;f_b(1\ \text{m}) = 1.6\times10^{14}\times\frac{2}{3\times10^8} = \mathbf{1.067\ MHz}$$

与距离门的关系（$\Delta R_{\text{bin}} = c_0/(2B) = 0.187$ m）：

$$1\ \text{m 高度}\;\leftrightarrow\;1.067\ \text{MHz}\;\leftrightarrow\;5\ \mu s\ \text{内转}\ 5.34\ \text{圈}\;\leftrightarrow\;5.34\ \text{个距离门}$$

### 5.5 采样率下限（由照射环带决定）
$$\Delta R_{\text{swath}} = \sqrt{H_p^2+\Big(H_p\tan\frac{\theta_{\text{el}}}{2}\Big)^2}-H_p = 93.6\ \text{m}$$

$$f_s \ge 2f_{b,\max} = 2K_r\frac{2\Delta R_{\text{swath}}}{c_0} = \mathbf{199.78\ MS/s}\;\Longrightarrow\;\text{取 }200\ \text{MS/s（余量 }0.1\%\text{）}$$

### 5.6 无模糊窗与距离门（互相独立）
$$W = \frac{c_0f_s}{2K_r} = 187.4\ \text{m}\ (\text{由 }f_s\text{ 决定}),\qquad \Delta R_{\text{bin}} = \frac{W}{N_b} = \frac{c_0}{2B} = 0.1872\ \text{m}\ (\text{由 }B\text{ 决定})$$


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
dR_win = c_0*f_s/(2*K_r);                      % 去斜无模糊斜距窗 (m)：由 f_s 换算得到（W = c0*f_s/(2*K_r)）
dR_bin = dR_win/N_b;                           % 距离门间隔 (m)（= FFT bin）
```

### 5.7 拍频点数
$$N_b = f_sT_p+1 = 200\times10^6\times5\times10^{-6}+1 = 1001$$

### 5.8 距离压缩（二）：写入数据立方体与 48 个距离门
经过距离压缩后，快时间轴 $t$ 被映射为离散的距离门索引 $g$。写入立方体公式为：
$$\mathbf{R(c,m,g) = \sum_{t} A_t \cdot \Psi(\Delta R_g - \Delta R_t) \cdot e^{-j2k_c(x_m+\delta_k)u_t} \cdot e^{-j2k_c y_{\text{pc}}(c)v_t}}$$
- **维度变化：**
    - 处理前：`576(通道) × 769(快照) × 1001(拍频采样点)`
    - 处理后：`576(通道) × 769(快照) × 48(距离门)`
- **距离门的选取理由：**
    - 场景斜距总跨度为 $8.05\text{ m}$（对应场景高度及水平范围覆盖）。
    - 单个距离门间隔 $\Delta R_{\text{bin}} = 0.1872\text{ m}$。
    - 所需最小门数 $= 8.05 / 0.1872 \approx 43$。向上取整并预留边缘裕量后，确定保留 ** $G = 48$ 个距离门**（覆盖 $8.99\text{ m}$ 斜距范围）。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
G   = 48;                                      % 保留的距离门数
dR_gate = -8.4 + (0:G-1)*dR_bin;               % 距离门相对参考斜距 (m)，覆盖 -8.4 ~ +0.4 m
h_gate  = -dR_gate;                            % 距离门对应的名义高度 (m)（场景中心近似）
N_ch = numel(y_v);
R_cube = complex(zeros(N_ch, N_s, G));          % 距离压缩后的立方体：576 x 769 x G
for t_idx = 1:size(tgt_3,1)
    psi = range_resp(dR_gate - dR_t3(t_idx), k_eq, w_t);           % 1 x G 距离响应
    ph_mc = reshape(exp(-1i*2*k_c*x_a*u_t3(t_idx))*exp(-1i*2*k_c*delta_slot.'*u_t3(t_idx)), N_s, N_slot, 1) ...
          .* reshape(exp(-1i*2*k_c*y_pc*v_t3(t_idx)), 1, N_slot, 24);   % 769 x 24 x 24
    ph_mc = reshape(ph_mc, N_s, N_ch).';                            % 576 x 769
    for g = 1:G
        R_cube(:,:,g) = R_cube(:,:,g) + tgt_3(t_idx,4)*psi(g)*ph_mc;
    end
end
```

### 5.9 距离压缩（三）：解析响应与真实 FFT 的等价性
在仿真实现中，可以直接使用上述解析响应函数 $\Psi(\delta)$ 填入数据（快 20 倍），其与对原始 Chirp 信号做真实 FFT 彻底等价。
#### 数学等价关系：
$$\text{FFT}_n \left\{ w_{t,n} \cdot s_n \right\} \equiv \Psi(\delta) \text{ 在各离散 FFT bin 上的采样值}$$
Plaintext
```
【验证结果】
利用 assert 比较真实 FFT 路线与解析响应路线：
相对误差 err_range < 1e-8（实测机器精度级别：~2e-14），证明解析写入数学上严格成立。
```
> **⚠️ 注意：FFT 轴的折叠与符号**
> 
> 去斜后的相位项为 $e^{-j2k_{\text{eq}}\Delta R}$，负号代表**距离越近，拍频越高**。
> 
> 因此 FFT 得到的第 $q$ 个 bin 对应的不是 $+q \cdot \Delta R$，而是 $-q \cdot \Delta R$。超出一半无模糊窗 $\pm W/2$ 的部分需通过 `mod` 取余操作折回到数组尾部（负频率折叠）。


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
s_chk = exp(-1i*2*k_c*(x_a(1)+delta_slot(1))*u_t3(2))*exp(-1i*2*k_c*y_pc(1)*v_t3(2)) ...
      * exp(-1i*2*k_eq*dR_t3(2));                       % 1001 x 1 拍频信号（目标 2）
S_chk = fft(s_chk .* w_t)/sum(w_t);                     % 加窗 FFT（距离压缩）
dR_bin_ax = -(0:N_b-1).'*dR_bin;                        % FFT bin 对应的相对斜距（去斜相位为 -1i*2*k_eq*dR，故 bin 轴取负）
dR_bin_ax(dR_bin_ax < -dR_win/2) = dR_bin_ax(dR_bin_ax < -dR_win/2) + dR_win;  % 折叠到 ±W/2
ph_chk = exp(-1i*2*k_c*((x_a(1)+delta_slot(1))*u_t3(2) + y_pc(1)*v_t3(2)));   % 该通道的方位/跨航迹常相位
err_range = max(abs(S_chk - ph_chk*range_resp(dR_bin_ax - dR_t3(2), k_eq, w_t)))/max(abs(S_chk));
assert(err_range < 1e-8, '距离压缩的解析响应与 FFT 不一致。');
fprintf('  FFT 与解析距离响应最大相对偏差 %.2e（等价性验证通过）\n', err_range);
```

### 5.10 残余视频相位（RVP）
$$\varphi_{\text{RVP}} = \pi K_r(\tau^2-\tau_{\text{ref}}^2) = \frac{4\pi K_r\Delta R\,(R+R_{\text{ref}})}{c_0^2} \approx 671\ \text{rad}\quad(\Delta R=-3\ \text{m})$$

必须在前级按标准流程补偿，否则距离像完全散焦。

### 5.11 脉冲压缩增益
$$G_h = 10\log_{10}(B_hT_p) = 10\log_{10}(800\times10^6\times5\times10^{-6}) = 10\log_{10}4000 = \mathbf{36.02\ dB}$$

### 5.12 为什么高度不能靠孔径测（对照）
| 手段 | 能否测高 | 原因 |
|:--|:--:|:--|
| 单频（$B\to0$） | ✗ | 1 m 高差 → 相位 $4\pi/\lambda = 3923$ rad = 624 圈，完全模糊 |
| 垂直孔径测角 | ✗ | $\dfrac{\partial v}{\partial h} = \dfrac{y(H_p-h)}{R^3}$，正下方为 0；且需 $L = \lambda H_p/(2\rho) = 8$ m 垂直阵（现有跨航迹阵仅 1.6 m） |
| **带宽测时延** | ✅ | 1 m 高差 = 5.34 个距离门，FFT 直接读出 |

### 5.13 高度维指标汇总
| 指标 | 公式 | 值 |
|:--|:--|--:|
| 调频带宽 | $B_h$ | 800 MHz |
| 调频斜率 | $B_h/T_p$ | 1.6×10¹⁴ Hz/s |
| **分辨率** | $c_0/(2B_h)$ | **0.1874 m** |
| 未加窗 / Hann $-3$ dB | $0.886\rho_h$ / $1.438\rho_h$ | 0.1660 / 0.2695 m（实测 0.1650 / 0.2670） |
| 拍频 | $K_r\,2\Delta R/c_0$ | 1.067 MHz 每米 |
| 采样率下限 | $2K_r\,2\Delta R_{\text{swath}}/c_0$ | 199.78 MS/s → 取 200 |
| 无模糊窗 | $c_0f_s/(2K_r)$ | 187.4 m |
| 拍频点数 | $f_sT_p+1$ | 1001 |
| 脉冲压缩增益 | $10\log_{10}(B_hT_p)$ | 36.02 dB |
| 高度无模糊 | 场景 8 m vs 窗 187.4 m | ✓ 远不模糊 |

---

## 六、跨维度公共结论（口径 / 增益 / 数据 / 幅宽）

> 单维公式的完整推导见 **三（跨航迹 MIMO）、四（方位 SAR）、五（高度距离压缩）**；本章只保留三个维度共享的口径与系统级结论，避免与前面各章重复。

### 6.1 三个分辨率的"宽度口径"（0.886 与 1.438）

| 量 | 定义 | 方位 | 跨航迹 | 高度 |
|:--|:--|--:|--:|--:|
| 名义 $\rho$ | 第一零点（矩形孔径 / 矩形谱） | 0.6673 m | 5.3471 m | 0.1874 m |
| 未加窗 $-3$ dB | $0.886\rho$ | 0.5912 | 4.7375 | 0.1660 |
| Hann 加窗 $-3$ dB | $1.438\rho$ | 0.9597 | 7.6907 | 0.2695 |
| **实测 $-3$ dB** | 全链路 | **0.9500** | **7.6000** | **0.2670** |
| 实测 / 名义 | — | 1.424 | 1.421 | 1.425 |

- **0.886 的来历：** 矩形谱的响应是 sinc，半功率点满足 $\operatorname{sinc}(x)=0.707 \Rightarrow x\approx0.4429$，主瓣全宽 $2\times0.4429 = 0.886$ 倍第一零点间距。
- **1.438 的来历：** Hann 窗的 $-3$ dB 主瓣宽 = 1.44 个 DFT bin，而 1 bin $=\rho$。
- **加窗的收益与代价：** 峰值旁瓣 PSL 从 $-13.3$ dB 压到 $-31.5$ dB；代价是主瓣宽 1.44 倍。
- **强自检：** 三个维度实测/名义都 ≈1.42（理论 1.44，差 0.9% 来自测量栅格量化）→ 说明三条处理链的加权方式与归一化完全一致。

### 6.2 三级相干增益与数据漏斗

| 维度 | 相干点数 | 增益 |
|:--|:--:|--:|
| 距离（脉冲压缩） | $B_hT_p = 4000$ | 36.02 dB |
| 跨航迹（DBF） | $N_{ch} = 576$ | 27.60 dB |
| 方位（孔径积累） | $N_s = 769$ | 28.86 dB |
| **合计** | | **≈ 92.5 dB** |

（未计 Hann 窗的有效增益损失，约每维 0.67 倍 → 实际约 90 dB）

**数据漏斗与码流：**

| 阶段 | 规模 | 数据量 |
|:--|:--|--:|
| 原始立方体 | $576\times769\times1001 = 4.43\times10^8$ 复采样 | 7.09 GB |
| ① 距离压缩后保留 48 门 | $576\times769\times48 = 2.13\times10^7$ | 340 MB |
| ② 跨航迹压缩后 | $133\times769\times48 = 4.91\times10^6$ | 79 MB |
| ③ 方位压缩后（最终体数据） | $121\times133\times48 = 7.7\times10^5$ | 12 MB |
| 原始码流 | $24\ \text{通道}\times200\ \text{MS/s}\times1\ \text{Byte}$ | **4.8 GB/s** |

### 6.3 测绘带宽与作用距离

**测绘带宽（下视）：**

$$W_g = H_p\Big[\tan\big(\theta+\tfrac{\theta_{0.5}}{2}\big)-\tan\big(\theta-\tfrac{\theta_{0.5}}{2}\big)\Big] = 5000\big[\tan11^\circ-\tan(-11^\circ)\big] = \mathbf{1944\ m}$$

（$\theta = 0^\circ$、$\theta_{0.5} = 22^\circ$、$H_p = 5000$ m；指标要求 1.2 ~ 1.92 km ✓）

**作用距离（标准雷达方程，平均功率形式）：**

$$R_{\max} = \left[\frac{P_{av}\,G_tG_r\lambda^2\sigma_0\rho_rT_d}{(4\pi)^3kTF\,L\cdot\text{SNR}_{\min}}\right]^{1/4}$$

方案作用距离表中，93.6 GHz / 22° 俯仰 / 5° 方位配置给出最大作用距离 **9.13 km**（斜距需求约 5.1 km ✓）。

### 6.4 三个维度一页速查

| 维度 | 孔径 / 带宽来源 | 分辨率公式 | 名义值 | 采样要求 | 相干增益 |
|:--|:--|:--|--:|:--|--:|
| 方位 $x$ | 平台运动合成孔径 $L_{\text{sar}}=12$ m | $\lambda H_p/(2L_{\text{sar}})$ | 0.6673 m | $\Delta x\le D/2=18.37$ mm（取 15.625） | 28.86 dB |
| 跨航迹 $y$ | 24×24 虚拟阵 $L_v=1.4975$ m | $\lambda H_p/(2L_v)$ | 5.3471 m | $d<8.39$ mm（实际 2.5/5/7.5） | 27.60 dB |
| 高度 $h$ | 调频带宽 $B_h=800$ MHz | $c_0/(2B_h)$ | 0.1874 m | $f_s\ge199.78$ MS/s（取 200） | 36.02 dB |

---

## 七、性能参数计算汇总（可直接核对）

### 7.1 分辨率与主瓣宽度

| 量 | 公式 | 名义 | 未加窗 $-3$ dB | 加窗 $-3$ dB | 实测 |
|:--|:--|--:|--:|--:|--:|
| 方位 $x$ | $\lambda H_p/(2L_{\text{sar}})$ | 0.6673 m | 0.591 | 0.960 | **0.9500 m** |
| 跨航迹 $y$ | $\lambda H_p/(2L_v)$ | 5.3471 m | 4.738 | 7.691 | **7.6000 m** |
| 高度 $h$ | $c_0/(2B)$ | 0.1874 m | 0.166 | 0.270 | **0.2670 m** |


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
psf_x = apt_corr(x_a, -d_x/R_ref, 2*k_c, w_x); % 方位向点扩展函数
psf_y = apt_corr(y_v, -d_y/R_ref, 2*k_c, w_y); % 距离向点扩展函数
psf_h = range_resp(d_h, k_eq, w_t);            % 高度（斜距）点扩展函数（与处理链一致，含 Hann 窗）
psf_h0 = range_resp(d_h, k_eq, ones(N_b,1));   % 未加窗高度响应，用于核对 sinc 解析理论值
assert(abs(wid_h0/(0.886*rho_h) - 1) < 0.05, '高度向 -3 dB 宽度与 sinc 理论不符（未加窗）。');
assert(wid_h/rho_h > 1.3 && wid_h/rho_h < 1.6, '高度向加窗后 -3 dB 宽度偏离预期。');
assert(wid_x > 1.2*rho_x_nom && wid_x < 1.8*rho_x_nom, '方位向 -3 dB 宽度偏离名义分辨率过远。');
assert(wid_y > 1.2*rho_y_nom && wid_y < 1.8*rho_y_nom, '距离向 -3 dB 宽度偏离名义分辨率过远。');

function out = apt_corr(p_ap, dq, factor, window)
%APT_CORR 加窗孔径的归一化复相关 sum_m w_m*exp(1i*factor*p_ap_m*dq)/sum(w)。
    out = reshape(window.'*exp(1i*factor*p_ap*dq(:).')/sum(window), size(dq));
end

function w = width_3db(db, delta)
%WIDTH_3DB 取 -3 dB 以上采样（主瓣）的跨度作为主瓣宽度，网格需关于峰值对称。
    d = delta(db(:) >= -3);
    w = d(end) - d(1);
end
```

### 7.2 采样与时序

| 量 | 公式 | 值 |
|:--|:--|--:|
| 拍频采样率 | $\ge 2K_r\cdot 2\Delta R_{\text{swath}}/c_0$ | **200 MS/s**（下限 199.78） |
| 拍频点数 | $f_sT_p+1$ | **1001** |
| 系统 PRF | $24\times 2V/D$ | **66 kHz** |
| 方位快照率 | PRF/24 | **2750 Hz** |
| 快照时长 | $24/\text{PRF}$ | **363.64 µs** |
| 方位采样间隔 | 取 $1/64$ m | **15.625 mm**（要求 ≤18.37 mm） |
| 方位点数 | $L/\Delta x+1$ | **769** |
| 数据立方体 | $N_{ch}\times N_s\times N_b$ | **576×769×1001** |

### 7.3 窗口与模糊

| 量 | 公式 | 值 |
|:--|:--|--:|
| 无模糊斜距窗 | $c_0f_s/(2K_r)$ | **187.4 m**（=2.00× 环带 93.6 m） |
| 距离门 | $c_0/(2B)$ | **0.1872 m** |
| 方位模糊周期 | $\lambda H_p/(2\Delta x)$ | ±512 m（可用 ±256 m，波束足迹 ±218 m ✓） |
| 跨航迹栅瓣 | $\lambda H_p/(2d)$ | 3203/1601/1068 m（均在 ±972 m 照射带外 ✓） |
| 脉内 RVP | $4\pi K_r\Delta R(R+R_{\rm ref})/c_0^2$ | ~671 rad（须补偿） |
| 双基地残差 | $\Delta^2/(4R_t)$ | ≤0.113 mm → ≤25°（达标未建模） |

### 7.4 增益与数据

| 量 | 值 |
|:--|--:|
| 距离压缩增益 | 36.02 dB |
| 跨航迹相干增益 | 27.60 dB |
| 方位相干增益 | 28.86 dB |
| 三级合计 | ≈92.5 dB |
| 原始数据率 | 4.8 GB/s |
| 立方体数据量 | 7.09 GB → 340 MB → 79 MB → 12 MB |

### 7.5 指标符合性

| 指标 | 要求 | 本仿真/方案 | 结论 |
|:--|:--|:--|:--:|
| 高程分辨率 | < 1 m | 名义 0.1874 m；实测 $-3$ dB 0.2670 m | ✅ |
| 方位分辨率 | < 1 m | 名义 0.6673 m；实测 $-3$ dB 0.9500 m | ✅（余量 5%） |
| 测绘带宽 | 1.2–1.92 km | 1.944 km | ✅ |
| 跨航迹分辨率 | 6.6672 m（表 6-5，两程方向图） | 本模型名义 5.347 m / 实测 7.60 m（**定义不同**） | ⚠️ 需统一口径 |

---


**对应代码：三维定位误差的断言（目标峰值须落在真值 2 个栅格内）**

```matlab
assert(all(err_3(:) <= 2*max(stp)), '三维定位误差超过 2 个栅格。');
```

## 八、物理量含义与符号总表

### 8.1 几何与坐标

| 符号 | 含义 | 单位 | 本仿真值 |
|:--|:--|:--:|:--|
| $x,\ y,\ h$ | 方位向（沿航迹）/ 距离向（跨航迹）/ 高度向 | m | — |
| $H_p$ | 平台高度 | m | 5000 |
| $R_t$ | 目标单程斜距 $\sqrt{(H_p-h)^2+x^2+y^2}$ | m | 4992 ~ 5000 |
| $u_t,\ v_t$ | 方位/跨航迹方向余弦 $x_t/R_t,\ y_t/R_t$ | — | ≤1.2×10⁻³ / ≤4.4×10⁻³ |
| $\Delta R_t$ | 相对参考斜距 $R_t-R_{\rm ref}$ | m | −0.98 ~ −6.97 |
| $R_{\rm ref}$ | 去斜参考斜距 | m | 5000 |
| $q$ | 通用方向余弦（$u$ 或 $v$ 的统称） | — | — |

### 8.2 波形与时序

| 符号 | 含义 | 单位 | 本仿真值 |
|:--|:--|:--:|:--|
| $f_c,\ \lambda,\ k_c$ | 载频 / 波长 / 波数 | Hz, m, rad/m | 93.6 G / 3.2029 m−3 / 1961.8 |
| $B_h$ | 调频带宽 | Hz | 800 M |
| $T_p$ | 发射脉宽 | s | 5 µ |
| $K_r$ | 调频斜率 $B_h/T_p$ | Hz/s | 1.6×10¹⁴ |
| $t$ | 快时间（脉冲内） | s | 0 ~ 5 µs |
| $f_s$ | 去斜拍频有效采样率 | Hz | 200 M |
| $N_b$ | 拍频采样点数 | — | 1001 |
| $k_{\rm eq}(t)$ | 去斜等价波数 $2\pi K_rt/c_0$ | rad/m | 0 ~ 16.76 |
| $\Delta R_{\rm bin}$ | 距离门间隔 | m | 0.1872 |
| $W$ | 无模糊斜距窗 | m | 187.4 |
| PRF, PRI | 脉冲重复频率 / 周期 | Hz, s | 66 k / 15.152 µ |
| $N_{\rm slot}$ | TDMA 时隙数（= 发射通道数） | — | 24 |
| $f_{\rm snap},\ T_{\rm snap}$ | 方位快照率 / 快照时长 | Hz, s | 2750 / 363.64 µ |

### 8.3 阵列与孔径

| 符号 | 含义 | 单位 | 本仿真值 |
|:--|:--|:--:|:--|
| $y_{tx}(k),\ y_{rx}(j)$ | 发射/接收阵元跨航迹位置 | m | 表 6-4 / 0~1.38 |
| $y_{pc}(c)$ | 等效相位中心 $(y_{tx}+y_{rx})/2$ | m | 576 个 |
| $\Delta$ | 收发间距 $y_{tx}-y_{rx}$ | m | ≤1.5 |
| $L_v$ | 虚拟孔径长度 | m | 1.4975 |
| $x_a$ | 方位快照位置 | m | ±6 |
| $L_{\rm sar}$ | 合成孔径长度 | m | 12.0 |
| $\delta_k$ | 快照内时隙沿航迹偏移 | m | ±7.26 m−3 |
| $D$ | 天线方位尺寸 $\lambda/\theta_{\rm az}$ | m | 36.7 m−3 |
| $\theta_{\rm az},\ \theta_{\rm el}$ | 方位/俯仰波束宽度 | ° | 5 / 22 |

### 8.4 分辨率与宽度

| 符号 | 含义 | 公式 | 值 |
|:--|:--|:--|--:|
| $\rho_x$ | 方位名义分辨率 | $\lambda H_p/(2L_{\rm sar})$ | 0.6673 m |
| $\rho_y$ | 跨航迹名义分辨率 | $\lambda H_p/(2L_v)$ | 5.3471 m |
| $\rho_h$ | 高度分辨率 | $c_0/(2B_h)$ | 0.1874 m |
| $0.886\rho$ | 未加窗 $-3$ dB 宽 | sinc 半功率 | 见 §6.1 |
| $1.438\rho$ | Hann 加窗 $-3$ dB 宽 | Hann 主瓣 | 见 §6.1 |
| RCM | 距离徙动 $L^2/(8R)$ | — | 3.6 mm |

### 8.5 窗函数与谱

| 符号 | 含义 | 备注 |
|:--|:--|:--|
| $w_t,\ w_x,\ w_y$ | 拍频/方位/跨航迹 Hann 窗 | $w = 0.5-0.5\cos(2\pi i/(N-1))$ |
| PSL | 峰值旁瓣电平 | Hann：−31.5 dB；矩形：−13.3 dB |
| ENBW | 等效噪声带宽 | Hann ≈1.5 bin |


**本仿真对应代码（`imaging_simulation_matlab.m`）：**

```matlab
w_t    = hann_local(N_b);                      % 拍频维 Hann 窗，N_b x1
w_x    = hann_local(N_s);                      % 方位维 Hann 窗，N_s x1
w_y    = 0.5 - 0.5*cos(2*pi*(y_v-min(y_v))/(max(y_v)-min(y_v)));   % 跨航迹按位置加 Hann 窗，576x1
```

### 8.6 常用因子速查

| 因子 | 出现处 | 含义 |
|:--:|:--|:--|
| **2** | $2k_c$ | **双程**（往返各一次） |
| $c_0/2B$ | 分辨率、距离门 | 宽带测距刻度 |
| $\lambda H_p/2L$ | 两个横向分辨率 | 孔径测角：横向位移 = 距离 × 角度 |
| **0.886** | 未加窗 $-3$ dB | 半功率点 $x\approx0.443$，全宽 0.886 |
| **1.438** | Hann 加窗 $-3$ dB | 分辨率 ↔ 旁瓣折中 |
| $2\pi$ | 所有相位 | 转一圈；也是"一个分辨单元 = 孔径两端差 2π" |
| **+1** | $N_b,N_s$, 栅格数 | 点数 = 间隔数 + 1 |
| **1/24** | 快照率 | TDMA 24 时隙才凑齐一次完整阵列 |
| $K_r\cdot 2\Delta R/c_0$ | 拍频 | 距离 → 音高（去斜） |

---
## 九、待核实清单（与设计方对齐用）

| ## | 事项 | 影响 | 现状 |
|:--:|:--|:--|:--|
| 1 | 带宽口径：800 MHz / 160 MHz / 2 GHz | $\rho_h$ = 0.187 / 0.9375 / 0.075 m | 仿真取 800 MHz |
| 2 | 工作 PRF：66 kHz 还是 54.4 kHz | 66 kHz 下可用观测窗 3.05 µs → 分辨率退化到 ~1.64 m | 建议核对 |
| 3 | 波形：LFM+去斜 还是 步进频率 | 步进频率需 128 脉冲/方位位置 → 时序紧张 | 硬件指标更像 LFM+去斜 |
| 4 | 发射是否 TDMA（24 时隙） | 决定 576 通道是否可分、方位快照率 | 作用距离表"PRF=PRF₀×24"提示是 |
| 5 | 跨航迹分辨率定义 | 6.6672 m（两程方向图）vs 5.347 m（匹配滤波） | 需统一 |
| 6 | 三维结果是否需"直接反投影校验" | 当前三维结果由解析 PSF 合成，不含噪声 | 建议补一次三维 CBP |


---

## 十、附：局部函数与运行方式

> 主脚本：`D:\workspace\00-LearnDFT\w波段\imaging_simulation_matlab.m`；图件输出到 `simulation_report/`，数据与参数摘要输出到 `simulation_output_matlab/`。

**运行方式**

```matlab
% 运行成像链路（5 组图 + .mat + 参数摘要）
cd('D:\workspace\00-LearnDFT\w波段'); imaging_simulation_matlab

% 仅导出报告用图件与数值汇总
cd('D:\workspace\00-LearnDFT\w波段\simulation_report'); make_report_figs
```

**局部函数（可直接复制）**

```matlab
function w = hann_local(n)
%HANN_LOCAL 生成对称 Hann 窗，避免依赖 Signal Processing Toolbox。
    if n <= 1
        w = ones(n, 1);
    else
        w = 0.5 - 0.5*cos(2*pi*(0:n-1).'/(n-1));
    end
end

function y = add_noise(x, snr_dB)
%ADD_NOISE 按复数据平均功率加入圆对称复高斯白噪声。
    p_n = mean(abs(x(:)).^2)/10^(snr_dB/10);   % 噪声功率
    y = x + sqrt(p_n/2)*(randn(size(x)) + 1i*randn(size(x)));
end

function psi = range_resp(delta, k_eq, w_t)
%RANGE_RESP 去斜距离压缩的归一化解析响应（加窗 Dirichlet 核）：
%   psi(dR) = sum_n w_t(n)*exp(+1i*2*k_eq_n*dR)/sum(w_t)
% delta 为任意相对斜距行矢量，k_eq 为等价波数偏移列矢量，w_t 为拍频维窗。
    psi = reshape(w_t.'*exp(1i*2*k_eq*delta(:).')/sum(w_t), size(delta));
end

function out = apt_corr(p_ap, dq, factor, window)
%APT_CORR 加窗孔径的归一化复相关 sum_m w_m*exp(1i*factor*p_ap_m*dq)/sum(w)。
    out = reshape(window.'*exp(1i*factor*p_ap*dq(:).')/sum(window), size(dq));
end

function y = db_norm(x, floor_dB)
%DBNORM 按峰值归一化的幅度 dB，并限制显示动态范围。
    a = abs(x);
    peak = max(a(:));
    if peak <= eps; peak = 1; end
    y = max(20*log10(max(a/peak, 1e-12)), floor_dB);
end

function w = width_3db(db, delta)
%WIDTH_3DB 取 -3 dB 以上采样（主瓣）的跨度作为主瓣宽度，网格需关于峰值对称。
    d = delta(db(:) >= -3);
    w = d(end) - d(1);
end

```
