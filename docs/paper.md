# 级联孔径成像：相干预求和与测量子空间投影

## 摘要

成像前压缩孔径数据，既会改变保留的测量信息，也会改变后端所需的匹配核。本文以机载 W 波段时分复用多输入多输出合成孔径雷达（TDM-MIMO SAR）为对象，从逐时隙双基地传播路径建立三维前向模型，将级联孔径成像写成局部测量投影与全孔径相干合成的组合。矩形预求和产生由局部多普勒决定、可正可负的孔径加权函数；在块中心相位匹配下，其点扩散函数（point spread function, PSF）具有正弦积分闭式。当处理孔径截断在加权函数的第二零点时，响应出现两个对称峰，−3 dB 连通宽度为块长的约 0.83738 倍。采用精确压缩模板可以消除后端失配，但前端投影损失仍取决于保留子空间与场景模板族的关系。本文据此推导相关核误差、能量保持和局部定位信息的表达式，解释固定参考下的多分量压缩，并在同一传播模型下比较逐周期重建、未补偿预求和及参考相位补偿压缩。逐时隙双基地三维实验中，16 个周期单分量参考相位补偿压缩把复系数数目降至 1/16，在给定起伏散射场景中的三维复图像相对误差为 0.251%；未补偿预求和对应误差为 90.84%。相干目标对、扩展散射场景和共享噪声试验进一步显示了压缩维数与有效视场的关系。另以公开 3DRIED 原始复数调频连续波（frequency-modulated continuous-wave, FMCW）数据，经二维孔径变换与 Stolt 插值生成三维复反射率图像，检验实际相干数据的深度聚焦。

## 1. 引言

三维雷达成像需要联合利用频率、平台运动和物理阵列提供的观测方向。高载频使小孔径获得较窄的角响应，也使相位对时间错位、传播曲率和通道几何更加敏感。连续采集的多通道系统需要同时考虑前端数据压缩和后端计算量：压缩器决定保留哪些测量方向，成像器将保留的测量变换为空间响应。

子孔径分解已经形成成熟的快速成像方法。快速分解后向投影（fast factorized back-projection, FFBP）先形成局部图像，再通过插值和相位处理合成更大孔径的图像 [1,2]；多普勒预滤波与抽取则在采样前后控制频谱和数据率 [3]。本文研究将连续采集周期变换为少量复系数、再由这些系数重建三维图像的过程，考察局部变换如何与传播几何共同影响成像。

考虑一个最简单的选择：每块只保留未作相位补偿的复数和。即使块内距离包络几乎不动，载波相位仍会旋转。块和可能衰减、过零并改变符号；若后端把这个数当作块中心的一次普通观测，就使用了不同于真实采集过程的模板。修正模板能够消除这一失配，却不能恢复块和中已经相消的测量分量。压缩雷达检测中的噪声白化与压缩匹配可从统计上描述这两种作用 [4]。

本文从逐时隙、逐收发对的三维传播模型出发，推导矩形预求和的有限采样响应及其闭式近似。将一般级联表示为测量子空间投影后，可用相同指标比较不同压缩器。数值实验检验解析响应和三维场景重建，并记录实际计算规模。各压缩方法均以相同输入数据上的逐周期后向投影（back-projection, BP）为质量参考；公开数据实验则检验宽带相干观测的三维重建。

本文将“块内线性压缩后再进行全孔径相干成像”的处理方式称为级联孔径成像。下文的“未补偿预求和”指不补偿参考相位的块内复数求和；“参考相位补偿压缩”指先补偿预定参考点的相位，再投影到低阶正交基。二者是本文对具体处理配置的命名。采用块中心传播相位的近似匹配，与采用 $\mathbf C\mathbf a(\mathbf r)$ 的精确压缩模板匹配分别比较。

## 2. 三维采集模型

### 2.1 坐标、时隙与双基地传播

取右手坐标系，$x$ 为跨航迹方向，$y$ 为沿航迹方向，$h$ 为向上高度。平台以速度 $v$ 沿直线运动，参考高度为 $H_p$。第 $\ell$ 个采集周期的中心沿航迹位置为 $u_\ell$。这里一个采集周期指所有发射阵元依次发射一次的完整 TDM 周期，而非同一时刻的阵列快拍。每个采集周期含 $N_t$ 个发射时隙，同一时隙的所有接收阵元同时工作。以采集周期中心时刻为零，发射阵元 $a$ 的时隙偏移为

$$
\tau_a=\frac{a-(N_t-1)/2}{f_{\rm prf}},\qquad
u_{\ell a}=u_\ell+v\tau_a,\qquad a=0,\ldots,N_t-1.
\tag{1}
$$

采用单次散射假设，并在每次收发过程中使用停走近似（stop-and-go approximation）[11]；不同发射时隙的平台位置仍分别计算。跨航迹阵元位置为 $x_a^{\rm tx}$、$x_b^{\rm rx}$，则实际时隙的收发坐标为

$$
\mathbf p_{\ell a}^{\rm tx}=(x_a^{\rm tx},u_{\ell a},H_p),\qquad
\mathbf p_{\ell ab}^{\rm rx}=(x_b^{\rm rx},u_{\ell a},H_p).
\tag{2}
$$

候选散射位置 $\mathbf r=(x,y,h)$ 对应总传播路径

$$
D_{\ell ab}(\mathbf r)=
\|\mathbf r-\mathbf p_{\ell a}^{\rm tx}\|
+\|\mathbf r-\mathbf p_{\ell ab}^{\rm rx}\|.
\tag{3}
$$

前向和反向计算均使用这一路径函数。跨航迹阵列、慢时间运动、TDM 时间偏移和候选高度都包含在其中，因此可直接计算三维响应，无需先分解为三个一维函数。

设快时间处理后保留的频率为 $f_q=f_c+\nu_q$。选取与观测编号无关的常数总路径 $D_\star=2R_\star$，其中 $R_\star$ 为参考点的正侧视斜距，去除公共时延和相位，定义 $\Delta D_{\ell ab}(\mathbf r)=D_{\ell ab}(\mathbf r)-D_\star$。这一公共参考保留慢时间和通道之间的原始相位变化。离散散射场的复相位历史为

$$
d_{\ell abq}=\sum_{p=1}^{N_s}\alpha_p A_{\ell abq}(\mathbf r_p)
\exp\!\left[-j\frac{2\pi f_q}{c_0}\Delta D_{\ell ab}(\mathbf r_p)\right]
+n_{\ell abq}.
\tag{4}
$$

$\alpha_p$ 是复散射系数；$A$ 含天线照射、传播损耗及已知通道幅度。数值基准采用单位 $A$，以单独考察几何与压缩。将所有观测排列成向量后，式 (4) 写为

$$
\mathbf d=\mathbf A\boldsymbol\alpha+\mathbf n,\qquad
\mathbf a(\mathbf r)=\left\{
A_{\ell abq}(\mathbf r)e^{-j2\pi f_q\Delta D_{\ell ab}(\mathbf r)/c_0}
\right\}_{\ell abq}.
\tag{5}
$$

其中 $\mathbf a(\mathbf r)$ 为单位点目标的回波响应矢量，后文也称匹配模板；它包含各频率、通道与采集时刻的幅相响应。连续场景则把求和替换为对三维反射率的积分。本文的独立复高斯噪声模型为 $\mathbf n\sim\mathcal{CN}(0,\sigma^2\mathbf I)$，即每个复采样的噪声功率为 $\sigma^2$。

### 2.2 距离压缩与直接三维重建

对基带频率 $\nu_q$ 加权并作逆变换，可得距离压缩表示

$$
d_{\ell ab}(r)=\sum_p\alpha_p A_{\ell ab}(\mathbf r_p)
e^{-jk_c\Delta D_{\ell ab}(\mathbf r_p)}
\psi\!\left[r-\frac{\Delta D_{\ell ab}(\mathbf r_p)}2\right]+\eta_{\ell ab}(r),
\quad k_c=\frac{2\pi f_c}{c_0},
\tag{6}
$$

其中 $r$ 为相对单程斜距，$\psi(r)=\sum_q w_qe^{j4\pi\nu_qr/c_0}/\sum_qw_q$。完整后向投影在候选时延取样并补偿候选载波相位：

$$
I(\mathbf r)=\sum_{\ell ab}w_{\ell ab}
d_{\ell ab}\!\left[\frac{\Delta D_{\ell ab}(\mathbf r)}2\right]
e^{+jk_c\Delta D_{\ell ab}(\mathbf r)}.
\tag{7}
$$

也可直接用频率域式 (5) 计算 $\mathbf a(\mathbf r)^H\mathbf d$。频率权与孔径权用于调整点响应的主瓣和旁瓣；统计白化使用实际噪声协方差，二者承担不同功能。数值结果分别给出所用窗口和噪声度量。

距离徙动在式 (7) 中通过每个候选像点的取样位置自动处理。若把所有采集周期都取在同一个距离单元，便引入随孔径变化的包络错位。近轴单站几何下，令

$$
z=H_p-h,\qquad R_0=\sqrt{x^2+z^2},\qquad
R(u)=\sqrt{R_0^2+(u-y)^2},
\tag{8}
$$

则关于 $u=u_0$ 的展开为

$$
R(u)=R(u_0)+\frac{u_0-y}{R(u_0)}(u-u_0)
+\frac{R_0^2}{2R(u_0)^3}(u-u_0)^2+O[(u-u_0)^3].
\tag{9}
$$

一次项为距离走动，二次项为距离弯曲。正侧视且以目标为孔径中心时，一次项为零。三维重建中的候选 $x,y,h$ 共同决定式 (9) 的系数，因此直接计算式 (3) 是局部近似的统一参照。

### 2.3 等效相位中心近似与时隙间运动误差

令同一时隙的收发中点为 $\mathbf p_v$，基线为 $\mathbf d=\mathbf p^{\rm tx}-\mathbf p^{\rm rx}$，$R_v=\|\mathbf r-\mathbf p_v\|$，$\widehat{\mathbf r}=(\mathbf r-\mathbf p_v)/R_v$。双基地路径展开为

$$
D=2R_v+\frac{\|\mathbf d\|^2-(\widehat{\mathbf r}\cdot\mathbf d)^2}{4R_v}
+O(\|\mathbf d\|^4/R_v^3).
\tag{10}
$$

等效相位中心（收发中点）坐标 $x_v=(x^{\rm tx}+x^{\rm rx})/2$ 对应双程波数 $2k_c$；采用坐标之和时对应波数 $k_c$ [5]。二阶路径项给出中点替代的相位残差 $k_c(D-2R_v)$。其相位大小取决于路径误差与波长之比，与通道间包络是否位于同一距离单元是两个独立尺度。

将各发射时隙的位置统一近似为采集周期中心位置时，最大沿航迹偏移为

$$
\xi_{\max}=\frac{(N_t-1)v}{2f_{\rm prf}}.
\tag{11}
$$

一阶载波相位误差为 $2k_cR'(u)\xi$。这一项与多普勒乘时间偏移等价 [6]。因此，时隙坐标直接进入式 (3)，随后才在解析降维时假定同一采集周期内的平台位置不变。

## 3. 块内预求和如何改变孔径响应

### 3.1 有限采样下的预求和响应

为获得可解析的方位响应，考虑单位照射下的单点目标，采用等效相位中心近似，并假定同一采集周期内的平台位置不变，固定 $R_0$。去除中心斜距相位后的信号为

$$
s(u)=e^{-j\phi(u)},\qquad \phi(u)=2k_c[R(u)-R_0].
\tag{12}
$$

采集频率和沿航迹采样间隔为

$$
f_{\rm snap}=\frac{f_{\rm prf}}{N_t},\qquad
\Delta y=\frac{v}{f_{\rm snap}},\qquad L_n=n\Delta y.
\tag{13}
$$

$L_n$ 是一个块所占采样单元总长，也是相邻不重叠块中心的间距。块内首末采样中心相隔 $(n-1)\Delta y$。第 $m$ 块中心为 $u_m$，局部位置 $\xi_j=[j-(n-1)/2]\Delta y$，矩形预求和为

$$
s_m=\sum_{j=0}^{n-1}s(u_m+\xi_j).
\tag{14}
$$

保留块中心球面相位，在块内作一阶展开：

$$
s_m\simeq ne^{-j\phi(u_m)}g_n(u_m),\qquad
g_n(u)=\frac{\sin[na(u)/2]}{n\sin[a(u)/2]},\quad
a(u)=\phi'(u)\Delta y.
\tag{15}
$$

这是有限长矩形滤波器对局部相位斜率的响应。近轴条件下，$\phi'(u)\simeq4\pi(u-y_t)/(\lambda R_0)$。以 $t=2L_n(u-y_t)/(\lambda R_0)$ 表示，有

$$
g_n(u)\simeq\frac{\operatorname{sinc}(t)}{\operatorname{sinc}(t/n)}
\longrightarrow g(u)=\operatorname{sinc}(t),\qquad
\operatorname{sinc}(t)=\frac{\sin(\pi t)}{\pi t}.
\tag{16}
$$

由 $\phi''(u)=2k_cR_0^2/R(u)^3$，块内二阶相位满足

$$
\Phi_{\rm blk}\le\frac{\pi L_n^2}{2\lambda R_0}.
\tag{17}
$$

式 (17) 控制线性化的绝对相位误差，式 (16) 的分母控制有限采集周期数与连续积分的差异。两项分别随几何曲率和采样数变化。块和在 $g_n$ 的零点附近强烈相消，其符号变化保留到后端相干叠加中。

### 3.2 块中心近似匹配的闭式点响应

若后端仅补偿块中心的传播相位，则以 $\Delta=y-y_t$ 表示的局部点响应为

$$
p_n(\Delta)\propto\sum_{|u_m-y_t|\le L/2}
\operatorname{sinc}\!\left[\frac{2L_n(u_m-y_t)}{\lambda R_0}\right]
e^{-j4\pi\Delta(u_m-y_t)/(\lambda R_0)}.
\tag{18}
$$

定义归一化孔径截断和像点位置

$$
\kappa=\frac{L_nL}{\lambda R_0},\qquad z=\frac{\Delta}{L_n}.
\tag{19}
$$

对块中心作连续积分，除去不影响形状的尺度后得到

$$
\boxed{F_\kappa(z)=\int_{-\kappa}^{\kappa}\operatorname{sinc}(t)e^{-j2\pi zt}\,dt
=\frac{\operatorname{Si}[\pi\kappa(1+2z)]+\operatorname{Si}[\pi\kappa(1-2z)]}{\pi}},
\tag{20}
$$

其中 $\operatorname{Si}(x)=\int_0^x\sin t/t\,dt$。该结果由偶对称消去虚部，再对 $\sin(\pi t)\cos(2\pi zt)$ 使用积化和差得到。不同载频、斜距和块长的响应由同一族 $F_\kappa$ 描述。

当 $\kappa=2$，处理孔径为 $L=2\lambda R_0/L_n$，两侧边界落在加权函数的第二零点。此时

$$
F'_2(z)=\frac{4\sin(4\pi z)}{\pi(1-4z^2)},\qquad
z_{\rm pk}=\pm\frac14.
\tag{21}
$$

在可去奇点按连续极限取值。中心为局部极小，两侧为等高峰，中心幅度相对于峰值为 −1.89231457 dB。按幅度归一后的 **−3.000 dB** 阈值读取包含两峰的连通宽度，得

$$
W_{a,n}=c_2L_n,\qquad c_2=0.8373776032.
\tag{22}
$$

因此，该宽度包含两个峰及中间的浅谷。峰位、连通宽度和双目标可分性分别描述不同性质，实验中分别评价。逐周期、同孔径、均匀权的基线为

$$
p_{\rm full}(\Delta)\propto\operatorname{sinc}\!\left(\frac{2L\Delta}{\lambda R_0}\right),\qquad
W_{a,\rm full}=0.884487\frac{\lambda R_0}{2L}.
\tag{23}
$$

在 $\kappa=2$ 时，式 (22) 与式 (23) 的全宽比约为 3.787。分子和分母使用同一物理孔径、同一采集频率和同一 −3.000 dB 全宽定义。这个比值属于矩形预求和与块中心近似匹配的组合；下一节把后端模板改为精确压缩模板。

### 3.3 孔径选取与距离弯曲

对称孔径边缘相对中心的单程距离差为

$$
\Delta R_{\rm edge}=\sqrt{R_0^2+(L/2)^2}-R_0\simeq\frac{L^2}{8R_0}.
\tag{24}
$$

固定 $\kappa$，令 $c_\kappa$ 为 $F_\kappa$ 在所选连通主响应上的归一化宽度。消去 $L$ 后有

$$
\boxed{
W_{a,n}\simeq c_\kappa L_n,\quad
\Delta R_{\rm edge}\simeq\frac{\kappa^2\lambda^2R_0}{8L_n^2},\quad
W_{a,n}^2\Delta R_{\rm edge}\simeq\frac{c_\kappa^2\kappa^2\lambda^2R_0}{8}.}
\tag{25}
$$

这一关系描述了块长与处理孔径同时调整时的变化：增大块长，同时按 $L\propto L_n^{-1}$ 缩短处理孔径，方位响应变宽，边缘弯曲减小。固定物理孔径时，$\Delta R_{\rm edge}$ 保持不变，而 $\kappa$ 随块长变化。后文比较压缩方法时固定物理孔径，以区分压缩操作与数据长度的影响。

## 4. 压缩域匹配滤波与信息保持

### 4.1 精确压缩模板

把任意线性前端记为 $\mathbf C$，输出

$$
\mathbf z=\mathbf C\mathbf d,\qquad
\mathbf B=\mathbf C\mathbf A,\qquad
\boldsymbol\Sigma_z=\sigma^2\mathbf C\mathbf C^H.
\tag{26}
$$

压缩后的点目标响应为 $\mathbf C\mathbf a(\mathbf r)$，称为精确压缩模板，以区别于块中心近似；这里“精确”指按同一离散前向模型施加压缩矩阵，而非忽略模型误差。相应处理属于压缩域匹配滤波，并使用压缩后的噪声协方差进行白化 [4]。位置未知、复幅度未知的单点模型为 $\mathbf z=\alpha\mathbf C\mathbf a(\mathbf r)+\mathbf C\mathbf n$。消去 $\alpha$ 后，最大似然位置搜索对应统计量

$$
\boxed{
T_C(\mathbf r)=
\frac{|\mathbf a(\mathbf r)^H\mathbf C^H(\mathbf C\mathbf C^H)^\dagger\mathbf z|^2}
{\mathbf a(\mathbf r)^H\mathbf P_C\mathbf a(\mathbf r)},\qquad
\mathbf P_C=\mathbf C^H(\mathbf C\mathbf C^H)^\dagger\mathbf C.}
\tag{27}
$$

分母为正的候选点参与搜索；零能量模板没有该测量下的定位信息。$\mathbf P_C$ 是压缩矩阵行空间上的正交投影。若压缩器行正交，$\mathbf C\mathbf C^H=\mathbf I$，则式 (27) 简化为精确压缩模板的能量归一化匹配滤波。对无噪声单点 $\mathbf z=\alpha\mathbf C\mathbf a(\mathbf r_t)$，Cauchy–Schwarz 不等式给出

$$
T_C(\mathbf r)\le |\alpha|^2\mathbf a(\mathbf r_t)^H\mathbf P_C\mathbf a(\mathbf r_t)
=T_C(\mathbf r_t).
\tag{28}
$$

真值处达到全局最大值；若两个压缩模板共线，则它们给出相同最大值。行正交时，式 (28) 的上界等于 $|\alpha|^2\|\mathbf C\mathbf a(\mathbf r_t)\|_2^2$。块中心近似使用 $\widetilde{\mathbf B}$ 替代 $\mathbf C\mathbf A$，其响应包含模板失配，因此不满足同一个真值峰值结论。

### 4.2 相关核误差与成像区域

完整和压缩测量的相关核分别为

$$
K(\mathbf r,\mathbf r')=\mathbf a(\mathbf r)^H\mathbf a(\mathbf r'),\qquad
K_C(\mathbf r,\mathbf r')=\mathbf a(\mathbf r)^H\mathbf P_C\mathbf a(\mathbf r').
\tag{29}
$$

定义模板残差 $\mathbf e(\mathbf r)=(\mathbf I-\mathbf P_C)\mathbf a(\mathbf r)$，则

$$
K-K_C=\mathbf e(\mathbf r)^H\mathbf e(\mathbf r'),\qquad
|K-K_C|\le\|\mathbf e(\mathbf r)\|_2\|\mathbf e(\mathbf r')\|_2.
\tag{30}
$$

对离散场景字典，令 $\mathbf E=(\mathbf I-\mathbf P_C)\mathbf A$，有

$$
\mathbf A^H\mathbf A-\mathbf A^H\mathbf P_C\mathbf A=\mathbf E^H\mathbf E,
\qquad
\|\mathbf A^H\mathbf A-\mathbf A^H\mathbf P_C\mathbf A\|_2=\|\mathbf E\|_2^2.
\tag{31}
$$

模板族在保留子空间外的残差，可用于衡量压缩对某个场景区域的适用程度。若所有模板预先归一，且所考察区域中 $\|\mathbf e(\mathbf r)\|_2^2\le\varepsilon<1$，则压缩后归一相关系数与完整相关系数之差满足保守界

$$
|\mu_C(\mathbf r,\mathbf r')-\mu(\mathbf r,\mathbf r')|
\le\frac{2\varepsilon}{1-\varepsilon}.
\tag{32}
$$

证明中，未归一化核的差至多为 $\varepsilon$，两列向量的投影能量的几何均值位于 $[1-\varepsilon,1]$；把分子残差和归一化因子变化分开即可得到式 (32)。它约束相关核，实际峰形与相干多目标响应由该核及目标复幅度共同决定。

### 4.3 参考相位补偿与低阶子空间投影

对一个长度为 $n$ 的块，取离散正交基 $\mathbf Q_K\in\mathbb C^{n\times K}$，满足 $\mathbf Q_K^H\mathbf Q_K=\mathbf I_K$。本文使用对常数、一次及更高次多项式作 QR 正交化得到的固定基。设预定参考点在该块的单位模模板为 $\mathbf a_0$，压缩器为

$$
\mathbf C_{n,K}=\mathbf Q_K^H\operatorname{diag}(\overline{\mathbf a_0}).
\tag{33}
$$

各块组成块对角压缩矩阵；不同通道和频率保留自己的参考路径，$\mathbf a_0$ 的元素为 $\exp[-j2\pi f_q(D_{\ell ab}(\mathbf r_0)-D_\star)/c_0]$。$K=1$ 时先去除参考相位，再保留归一化 DC 分量。未补偿预求和直接使用常数基 $\mathbf Q_1^H$，保留式 (4) 的慢时间相位。参考相位补偿压缩的行正交性使白噪声方差在压缩前后保持一致，复系数数量变为原来的 $K/n$。

参考点附近，去相位后的模板随块内位置缓慢变化，可用少量低阶基表示。对单站近轴模型，目标相对参考中心偏移 $\delta y$ 时，块内残余相位斜率约为 $4\pi\delta y/(\lambda R_0)$，从而 $K=1$ 的保留能量近似为

$$
\eta_{n,1}(\delta y)\simeq
\left|\frac{\sin[n\omega/2]}{n\sin[\omega/2]}\right|^2,
\qquad \omega=\frac{4\pi\delta y\Delta y}{\lambda R_0}.
\tag{34}
$$

该式给出了块长对有效视场的影响：块越长，同样的目标偏移会在块内积累更多残余相位。增加 $K$ 使压缩器保留更多局部变化方向，但每块输出也相应增加。本文用固定参考和固定基检验这一几何关系，参考点在生成测试场景之前确定。

### 4.4 能量与局部定位信息

模板能量保持率为

$$
\eta(\mathbf r)=\frac{\mathbf a(\mathbf r)^H\mathbf P_C\mathbf a(\mathbf r)}
{\mathbf a(\mathbf r)^H\mathbf a(\mathbf r)}.
\tag{35}
$$

沿航迹参数 $y$ 的导数模板为 $\mathbf a_y=\partial\mathbf a/\partial y$。复幅度 $\alpha$ 未知时，把其两个实参数作为干扰参数消去，可得有效 Fisher 信息

$$
J_{y,C}=\frac{2|\alpha|^2}{\sigma^2}\left[
\mathbf a_y^H\mathbf P_C\mathbf a_y-
\frac{|\mathbf a^H\mathbf P_C\mathbf a_y|^2}{\mathbf a^H\mathbf P_C\mathbf a}
\right].
\tag{36}
$$

对 $\mathbf P_C=\mathbf I$ 得到完整数据结果。式 (35) 衡量信号本身是否保留，式 (36) 还要求保留与未知复幅度方向正交的位置变化分量。高能量保持与高定位信息因而相关但不等价。对三维参数，令 $\mathbf D=[\mathbf a_x,\mathbf a_y,\mathbf a_h]$，相同的 Schur 补给出

$$
\mathbf J_C=\frac{2|\alpha|^2}{\sigma^2}\operatorname{Re}\!\left\{
\mathbf D^H\left[\mathbf P_C-
\frac{\mathbf P_C\mathbf a\mathbf a^H\mathbf P_C}{\mathbf a^H\mathbf P_C\mathbf a}\right]\mathbf D
\right\}.
\tag{36a}
$$

当三个空间方向局部可辨识时，$\mathbf J_C^{-1}$ 给出局部无偏估计的定位协方差下界；其特征方向同时揭示观测几何中的弱约束方向。

## 5. 三维响应的尺度与计算实现

### 5.1 频率和阵列给出的空间尺度

带宽 $B$ 的连续 Hann 频率窗对应距离核

$$
\Psi_H(\zeta)=\operatorname{sinc}(\zeta)+\tfrac12\operatorname{sinc}(\zeta+1)
+\tfrac12\operatorname{sinc}(\zeta-1)
=\frac{\operatorname{sinc}(\zeta)}{1-\zeta^2},\qquad
\zeta=\frac{2B\rho}{c_0}.
\tag{37}
$$

$\zeta=\pm1$ 时极限为 $1/2$。由 $|\Psi_H|=10^{-3/20}$ 得

$$
W_r=1.438204558\frac{c_0}{2B}.
\tag{38}
$$

对于非均匀虚拟阵列，通道权按物理坐标而非通道序号赋值。近天底、已补偿参考二次相位时，跨航迹响应近似为

$$
b(\delta x)=\frac{\sum_vw_v e^{-j2k_cx_v\delta x/R_0}}{\sum_vw_v},\qquad
w_v=\tfrac12-\tfrac12\cos\!\left[\frac{2\pi(x_v-x_{v,\min})}{L_v}\right].
\tag{39}
$$

连续均匀填充的参考尺度为 $1.438204558\lambda R_0/(2L_v)$；实际宽度由离散坐标和权重决定。频率、跨航迹和沿航迹三个方向的尺度相差很大，三维展示使用物理坐标标注，并同时给出各方向切片。

### 5.2 高度进入路径，而非仅作为显示坐标

在局部坐标 $(\rho,x,y)$ 中，$\rho$ 表示正侧视斜距相对于参考 $R_0$ 的偏差。朝向地面的几何分支为

$$
h=H_p-\sqrt{(R_0+\rho)^2-x^2},\qquad
\delta h\simeq-\frac{R_0}{H_p-h_t}\delta\rho+
\frac{x_t}{H_p-h_t}\delta x.
\tag{40}
$$

完整成像时，每个候选 $h$ 均返回式 (3) 重新计算传播路径。由此，距离变化还改变沿航迹曲率与通道导向，不只是移动包络。只在包络中平移 $\rho$、固定方位曲率的近似会遗漏约 $k_c|\rho|U^2/R_0^2$ 的相位，$U$ 为半孔径；这一量随孔径长度的平方增大。

本研究的三维数值算子直接计算候选 $x,y,h$ 的完整路径，再沿频率、通道和慢时间相干累加。扩展场景先在原始观测域叠加各散射点，再执行相同成像流程。相邻体素因共同观测而相关，这种相关由传播算子自然产生。

### 5.3 计算量与压缩作用的位置

设有 $N_\ell$ 个采集周期、$N_c$ 个通道、$N_f$ 个频率和 $N_p$ 个像点。直接频率域后向投影的求和规模为 $O(N_pN_\ell N_cN_f)$。每 $n$ 个采集周期保留 $K$ 个分量后，成像计算阶段的规模变为

$$
O(N_pN_\ell N_cN_fK/n),
\tag{41}
$$

另需前端投影和压缩模板构建。式 (41) 统计已构建压缩字典上的应用，精确模板 $\mathbf C\mathbf A$ 的生成仍访问块内几何。方位实验分别计时字典构建、数据压缩和成像计算，并记录输出系数数目。

三维实验使用加权伴随成像算子（weighted adjoint imaging operator）。令 $\mathbf W$ 为频率 Hann 窗与通道 Hann 权之积构成的对角矩阵，并包含所有方法共用的总权归一因子。每个压缩块只混合同一通道、同一频率的连续采集周期，因此权在块内为常数，可在压缩坐标中定义相应的 $\mathbf W_z$，使 $\mathbf W\mathbf C^H=\mathbf C^H\mathbf W_z$。于是

$$
\mathbf i_C=\mathbf A^H\mathbf W\mathbf C^H\mathbf z
=(\mathbf C\mathbf A)^H\mathbf W_z\mathbf z.
\tag{42}
$$

实现中先通过 $\mathbf C^H$ 把压缩系数映射回原始测量空间，再施加窗口并共用精确几何后向投影；距离插值用于近似求取频率域加权和。由于这一实现仍访问完整测量格点，实验分别记录压缩输出系数的缩减量和后端运行时间。第 6.3 节的方位统计定位采用式 (27) 的模板能量归一化匹配滤波；三维复图像及其峰位均取自式 (42)，不作逐体素能量归一。

为降低距离插值的相对坐标范围，实现中缓存去除逐观测参考路径的信号。令 $\mathbf S=\operatorname{diag}\{e^{+j2\pi f_q[D_{\ell ab}(\mathbf r_0)-D_\star]/c_0}\}$，则缓存为 $\overline{\mathbf d}=\mathbf S\mathbf d$，其模板为 $\overline{\mathbf A}=\mathbf S\mathbf A$。相同物理压缩器在缓存坐标中写为 $\overline{\mathbf C}=\mathbf C\mathbf S^H$，所以

$$
\overline{\mathbf C}\,\overline{\mathbf d}=\mathbf C\mathbf d,\qquad
\overline{\mathbf A}^H\mathbf W\overline{\mathbf C}^H\mathbf z=\mathbf A^H\mathbf W\mathbf C^H\mathbf z.
\tag{43}
$$

式 (43) 使用了对角矩阵 $\mathbf S$ 与 $\mathbf W$ 的可交换性。未补偿预求和先用 $\mathbf S^H$ 恢复常数参考，再作块投影；参考相位补偿压缩则在缓存坐标中直接投影。因此，缓存调相不改变物理前端和加权成像算子。

## 6. 数值实验

本节由统一入口 [`src/cascade_imaging.m`](../src/cascade_imaging.m) 生成；参数、随机种子、运行读数和图件在 [`output/cascade/`](../output/cascade/) 集中保存。实验采用式 (3)–(5) 的传播约定，分别检验解析方位模型、压缩子空间和耦合三维重建。

### 6.1 相同输入数据下的方位向实验

所有方位方法使用 17440 个连续采集周期，单程首末采样中心跨度为 264.22727294 m，PRF 为 66 kHz，采集频率为 2750 Hz。块长分别为 8 和 16 个采集周期，对应单程采样单元总长 0.1212121213 和 0.2424242426 m。参考点固定为 $(x_0,y_0,h_0)=(-5,2.5,3)$ m；重建网格取 $y_0\pm0.3$ m、间隔 1 mm。

比较完整 BP、未补偿预求和加块中心近似、未补偿预求和加精确压缩模板，以及参考相位补偿压缩的 $K=1,2,4$。相同前端的近似匹配与精确模板匹配两组使用完全相同的压缩数据。图中 Full 表示完整 BP，Raw proxy 表示未补偿预求和后的块中心近似匹配，Raw matched 表示未补偿预求和后的精确模板匹配，Reference／Ref 表示参考相位补偿压缩；图中 snapshot 对应本文定义的采集周期。表中的“参考”也是参考相位补偿压缩的简称。无噪声目标位于参考方位偏移 0、0.08 和 −0.20 m；另对 $[-40,40]$ m、间隔 1 m 的独立模板探针计算能量保持率，以显示局部保真向区域边缘的变化。

噪声实验使用 64 组原始复高斯噪声，每个单位点目标的单采集周期 SNR 为 −30 dB，种子为 20261029。所有方法共享这 64 组实现。相干双目标采用 0.04、0.08 m 间距，以及 $0,\pi/2,\pi$ 相对相位。双目标判据要求各真值 ±0.012 m 内各有一个独立局部峰，两峰均高于全局最大值 −10 dB，且两峰间谷值低于较弱峰至少 3 dB。扩展方位场景含 $[-0.2,0.2]$ m 内间隔 4 mm 的 101 个复散射点，种子为 20261030，中心附加幅度为 8 的分量。

### 6.2 逐时隙双基地三维实验

三维实验在完整阵列和慢时间坐标中选取明确的子集。发射索引取 $\{1,4,7,10,13,16,19,24\}$，接收索引取 $\{1,8,16,24\}$，组成 32 个双基地通道。慢时间取 32 组，每组保留连续 16 个采集周期，组起点均匀分布在原 17440 采集周期序列上，共 512 个采集周期；每组内部保持原采集周期间隔，实际 TDM 时隙仍按式 (1) 计算。频率在 $f_c\pm75$ MHz 之间均匀取 65 点，共计 1,064,960 个复观测。

重建区域为 $x_0\pm20$ m、$y_0\pm0.4$ m、高度 −1 至 7 m，网格分别为 1 m、0.01 m、1/3 m，共 83,025 个体素。频率域 Hann 窗经 2048 点零填充逆变换形成距离像，再按精确双基地路径作线性距离插值与载波相位匹配。跨航迹权按虚拟中点物理位置使用 Hann 窗，慢时间采用均匀权。

场景包括参考位置的单点和一个 25 散射点起伏表面。后者的跨航迹偏移为 $\{-12,-6,0,6,12\}$ m，沿航迹偏移为 $\{-0.24,-0.12,0,0.12,0.24\}$ m，高度由

$$
h(x,y)=1.2+3.8\exp\!\left[-\left(\frac{x-x_0}{10}\right)^2-\left(\frac{y-y_0}{0.20}\right)^2\right]\ {\rm m}
\tag{44}
$$

给出。散射幅度和相位随机生成，中心点幅度设为 2.5；原始频率样本加入单点 SNR 为 −30 dB 的共享噪声。五种重建为完整 BP、16 个周期未补偿预求和的加权伴随、16 个周期参考 $K=1$、16 个周期参考 $K=4$ 和 8 个周期参考 $K=1$。

这些体图用于比较给定离散观测下的压缩保真度。分组孔径会产生由组间距决定的方位模糊，影响点响应与场景形状；完整 BP 和各压缩方法均使用相同的分组孔径。

![平台、阵列和三维实验采样几何](../output/cascade/fig01_geometry.png)

**图 1｜传播几何与数值采样。** a，机载参考几何；b，完整 24 发、24 收的阵元及虚拟中点位置；c，完整阵列的跨航迹点响应；d，三维实验实际保留的慢时间组。b、c 描述完整阵列，三维成像使用本节明确列出的 32 通道子集。

### 6.3 方位结果

在中心单点上，未补偿预求和的 8、16 个周期能量保持率分别为 0.240066、0.122452，而有效方位 Fisher 信息保持率分别为 0.040638、0.010183。精确压缩模板把无噪声最大值恢复到真值，但这些前端信息量与近似匹配组相同。参考相位补偿压缩改变保留子空间，在中心保留完整参考模板，并几乎保留局部方位导数。

| 方法 | 复系数比例 | 能量保持率 | Fisher 信息保持率 | 峰位误差 / m | −3 dB 全宽 / m | 64 次定位均方根误差（root mean square error, RMSE） / m |
|---|---:|---:|---:|---:|---:|---:|
| 完整 BP | 1 | 1 | 1 | 0 | 0.0267680 | 0.002525 |
| 8 个周期未补偿预求和的块中心近似匹配 | 1/8 | 0.240066 | 0.040638 | −0.031 | 0.1013782 | 0.126104 |
| 8 个周期未补偿预求和的精确模板匹配 | 1/8 | 0.240066 | 0.040638 | 0 | 0.0756035 | 0.083353 |
| 8 个周期参考 $K=1$ | 1/8 | 1 | 0.9999998 | 0 | 0.0267680 | 0.002525 |
| 16 个周期未补偿预求和的块中心近似匹配 | 1/16 | 0.122452 | 0.010183 | −0.091 | 0.2240399 | 0.131907 |
| 16 个周期未补偿预求和的精确模板匹配 | 1/16 | 0.122452 | 0.010183 | 0 | 0.1503941 | 0.126103 |
| 16 个周期参考 $K=1$ | 1/16 | 1 | 0.9999992 | 0 | 0.0267680 | 0.002525 |

表中两种块长使用相同的 264.22727294 m 单程首末中心跨度、66 kHz PRF 和 2750 Hz 采集频率。16 个周期结果因而属于约 $\kappa=4$ 的处理孔径，不能用第 3.2 节固定 $\kappa=2$ 的比例推算。近似匹配的峰位记录网格搜索在多峰中选中的一侧。16 个周期未补偿预求和的块中心近似匹配在 −0.20 m 离轴点上的左侧 −3 dB 交点超出重建网格，对应宽度在原始表中保留为空值。

![不同前端、匹配核和视场范围的响应](../output/cascade/fig02_compression.png)

**图 2｜压缩操作与后端匹配共同决定点响应。** a、b，在同一原始孔径上比较 8、16 个周期压缩；曲线独立峰值归一。c，固定参考点外的模板能量保持率；横轴每 1 m 采样一个探针。d，独立计算固定 $\kappa=2$ 的解析响应，显示双峰与连通宽度。d 的孔径按式 (19) 随块长变化，与 a、b 的固定输入比较分别解释。

宽视场扫描显示，压缩维数对区域边缘的影响更为明显。8 个周期参考 $K=1,2,4$ 在 ±40 m 探针上的最小能量保持率为 0.251612、0.819091、0.999203；16 个周期对应为 $5.92\times10^{-7}$、0.110525、0.877227。局部点响应几乎重合的配置，在区域边缘可以保留完全不同的测量能量。该结果与式 (34) 的块内残余相位解释一致。

双目标实验中，完整 BP 与所有参考相位补偿压缩通过六种配置中的五种；共同失败项是 0.04 m 间距、同相目标对。未补偿预求和的块中心近似匹配和未补偿预求和的精确模板匹配在这六种配置中均未满足谷深与双峰判据。对 101 点扩展场景，8、16 个周期未补偿预求和的块中心近似匹配的复尺度拟合形状误差分别为 0.9786、0.9949，精确模板匹配为 0.8934、0.9373，参考 $K=1$ 为 $4.54\times10^{-6}$、$1.84\times10^{-5}$。参考方法在这一固定局部场景中降低了误差；宽视场能量扫描则显示其适用范围。

![信息保持、共享噪声定位、计算核与扩展场景结果](../output/cascade/fig03_statistics.png)

**图 3｜信息、任务和计算的互补读数。** a，中心单点的能量和有效 Fisher 信息；b，64 组共享原始噪声下三个单点位置的定位 RMSE；c，预热后重复执行的前端投影与后端矩阵匹配时间；d，101 点相干场景相对于完整 BP 的复尺度拟合形状误差。图 c 对应已构建字典上的内存计算核，字典构建在指标文件中另行计时。

### 6.4 三维成像结果

图 4 给出起伏散射场景的体响应，以及参考单点在三个正交平面上的响应。完整 BP 在本次共享噪声实现中的峰位为 $(-5,2.5,3)$ m，三个坐标均落在真值网格点上；经真值点的跨航迹、沿航迹和高度切片的 −3 dB 全宽分别为 8.90034、0.0243533 和 1.35359 m。三维实验采用 32 通道子集，其跨航迹宽度大于图 1 中完整 576 通道对应的 7.69176 m。三个宽度均由该组实际采样、加窗和噪声实现读取。

![耦合三维散射场景及正交点响应](../output/cascade/fig04_volume.png)

**图 4｜精确双基地路径下的三维重建。** a，25 个相干散射点的真实坐标，颜色表示高度；b、c，完整 BP 与 16 个周期参考 $K=1$ 的体素响应，展示相对各体峰值不低于 −12 dB 的体素；d–f，参考单点在 $h=h_0$、$y=y_0$ 和 $x=x_0$ 平面上的完整 BP 响应。三组切片共用同一三维复图像。

表中能量保持率由无噪声场景的原始频率测量计算；三维复图像的归一化均方根误差（normalized root mean square error, NRMSE）则使用含共享原始噪声的全部 83,025 个复数体素，定义为 $\|\mathbf i_C-\mathbf i_{\rm full}\|_2/\|\mathbf i_{\rm full}\|_2$，不拟合增益。形状误差允许拟合一个统一复尺度，定义见第 9.2 节。

| 方法 | 复系数比例 | 单点能量保持率 | 场景能量保持率 | 方位全宽 / m | 三维复图像 NRMSE | 复尺度拟合形状误差 |
|---|---:|---:|---:|---:|---:|---:|
| 完整 BP | 1 | 1 | 1 | 0.0243533 | 0 | 0 |
| 16 个周期未补偿预求和，加权伴随 | 1/16 | 0.118748 | 0.121113 | 0.146952 | 0.908365 | 0.902957 |
| 16 个周期参考 $K=1$ | 1/16 | 1 | 0.9999297 | 0.0243527 | 0.00251290 | 0.00249551 |
| 16 个周期参考 $K=4$ | 1/4 | 1 | 1（所示精度） | 0.0243533 | $5.92\times10^{-10}$ | $5.92\times10^{-10}$ |
| 8 个周期参考 $K=1$ | 1/8 | 1 | 0.9999826 | 0.0243535 | 0.00128666 | 0.00127863 |

16 个周期未补偿预求和采用精确压缩模板的加权伴随，仍只保留约 12.1% 的场景能量，方位宽度约为完整 BP 的 6.03 倍。其单点峰位仍位于真值网格点，峰幅从完整 BP 的 1.02674 降为 0.146213。参考相位补偿压缩把同样的 66,560 个输出复系数用于表示参考邻域，$K=1$ 已使含噪三维复图像与完整 BP 接近；$K=4$ 保留 266,240 个系数，在该场景和网格上把差异降至约 $10^{-9}$。这一结果仅对应给定的局部模板族；宽视场需要多少分量，仍须结合图 2 的能量扫描判断。

![五种三维方法的场景投影及绝对幅度比较](../output/cascade/fig05_volume_comparison.png)

**图 5｜同一原始数据上的三维压缩比较。** a–d，完整 BP、16 个周期未补偿预求和、16 个周期参考 $K=1$ 和 $K=4$ 的沿跨航迹最大幅度投影，白圈表示散射点在方位–高度平面的真值；各图以完整 BP 三维复图像的全局峰值为共同 0 dB。e，单点方位切片使用单位反射体的共同绝对标度；f，五种方法相对于完整 BP 的三维复图像 NRMSE。所有图像沿同一组精确时隙路径重建，使用同一原始噪声实现。

三维计算按式 (42) 共用后向投影几何。上述结果比较压缩输出系数的缩减量和成像保真度，计算时间另记于运行指标中。分组慢时间孔径的近似方位模糊周期为 0.939685 m；本次显示区域为参考方位 ±0.4 m，图中仍保留由分组采样产生的旁瓣。场景点之间的相干叠加由完整三维复图像误差共同评价。

## 7. 公开相干数据的三维成像

### 7.1 数据与测量坐标

采用 Wei 等公开的 **3DRIED — Multiple_Targets (6)** 原始相干数据 [9]。作者数据仓库提供原始回波及重建参考，本研究从原始 MAT 文件中的复数 ADC 记录开始计算。文件含 82,413 帧，每帧为 $1\times4\times256$ 个复采样；选择接收通道 1，按作者预处理脚本的扫描规则形成 $407\times200\times256$ 的孔径–快时间数据体。对第 $j$ 行，取帧索引 $(j-1)407+\lfloor43j/200\rfloor+(1:407)$，并把偶数行水平次序反转。这样使用 81,400 条孔径记录，恢复步距为 1 mm 和 2 mm、首末中心跨度为 406 mm 和 398 mm 的蛇形扫描孔径。

本节采用三维距离徙动算法（range migration algorithm, RMA），通过 Stolt 插值完成波数域重采样 [10]。以 $(x_a,y_a,0)$ 表示孔径坐标，$z>0$ 表示离开孔径平面的法向成像坐标。MAT 元数据给出 chirp 起始频率 77 GHz、斜率 $S=70.294998169$ MHz/µs 和采样率 $F_s=5$ MHz，但未给出 ADC 开始采样延迟 `ADCstartTime`。本次显式取首个 ADC 样点频率 $f_0=77$ GHz，与作者预处理采用的约 78.8 GHz 中心频率一致；频率按

$$
f_n=f_0+\frac{S}{F_s}n,\qquad n=0,\ldots,255
\tag{45}
$$

构建；256 点采样时间窗对应带宽 $B_s=S\times256/F_s=3.599103906$ GHz，未加窗名义距离尺度 $c_0/(2B_s)=41.6482$ mm。处理采用实际快时间窗及元数据，二维扫描提供两个横向观测维度，频率变化提供法向深度维度。单通道按等效单站几何重建；本次处理未引入额外的通道标定或距离零点校准，$z$ 的绝对值据这一频率和坐标约定解释。

### 7.2 从球面相位到 基于 Stolt 插值的三维距离徙动算法

单站路径为 $D=2R$，其中 $R=\sqrt{(x-x_a)^2+(y-y_a)^2+z^2}$。该数据采用正拍频 IQ 约定，理想单点回波为

$$
d_+(x_a,y_a,f)=\alpha A(x_a,y_a,f)\exp\!\left(+j\frac{4\pi f}{c_0}R\right).
\tag{46}
$$

它与式 (4) 的负传播相位通过 IQ 共轭对应：取 $d_-=\overline{d_+}$，同时对复散射系数和模板共轭，即可沿用负相位匹配。这里直接保持原始 IQ，选择相应的变换符号；强度图对一致的整体共轭约定不变。

令双程波数 $k=4\pi f/c_0$，先对孔径坐标作采用负指数的二维 Fourier 变换。对位于 $(x_t,y_t,z_t)$ 的单点，驻相展开的相位为

$$
\widetilde d(k_x,k_y,k)\simeq b(k_x,k_y,k)\alpha
 e^{-j(k_xx_t+k_yy_t)}e^{+jk_zz_t},\qquad
 k_z=\sqrt{k^2-k_x^2-k_y^2},
\tag{47}
$$

其中 $b$ 包含传播衰减与驻相幅度。该色散关系把频率与两个横向空间频率联系起来，直接沿 $f$ 变换会把斜向传播的总距离与法向深度混合。Stolt 插值将每个 $(k_x,k_y)$ 上非均匀的 $k_z$ 样本映射到共同的均匀格点 $q$；本实现聚焦式 (47) 的相位，保留窗函数后的幅度权，不作绝对散射强度反演。令插值后的谱为 $\widetilde d_S(k_x,k_y,q)$，则重建写为

$$
I(x,y,z)\propto\iiint\widetilde d_S(k_x,k_y,q)
 e^{+j(k_xx+k_yy)}e^{-jqz}\,dk_x\,dk_y\,dq.
\tag{48}
$$

因而横向使用 IFFT，深度使用 FFT。离散格点 $q_m=q_{\min}+m\Delta q$ 的深度和载波相位为

$$
z_l=\frac{2\pi l}{N_z\Delta q},\qquad
I_q(z_l)=e^{-jq_{\min}z_l}\sum_{m=0}^{N_q-1}
 \widetilde d_S(q_m)e^{-j2\pi ml/N_z}.
\tag{49}
$$

式 (49) 中 $e^{-jq_{\min}z_l}$ 不改变幅度，却是保留三维复反射率图像相位所必需的因子。这里 $N_q=512$、$N_z=1024$；零填充使深度取样更密，实际分辨能力仍由频率和角谱支持决定。

数值实现对频率使用 Hann 窗，对两个孔径方向各使用总占比为 20% 的边缘余弦渐变窗，即中央 80% 保持单位权。横向 FFT 尺寸为 $512\times256$；仅保留 $\sqrt{k_x^2+k_y^2}\le k_{\min}\sin45^\circ$ 的角谱。均匀 $q$ 范围为 2282.25879–3377.87530 rad/m，线性 Stolt 插值在各谱线的有效样本区间外补零。正交投影、深度切片和阈值体素图均从重建的同一三维复图像中提取。

### 7.3 三维结果与独立点验证

图 6 展示原始回波重建出的 $512\times256\times332$ 三维复图像。其坐标范围为 $x\in[-256,255]$ mm、$y\in[-256,254]$ mm、$z\in[352.004,1299.266]$ mm，体素间隔为 $1\times2\times2.86182$ mm。最强响应位置为 $(-125,-100,775.553)$ mm；沿横向积分的平面能量 $E(z)=\sum_{x,y}|I(x,y,z)|^2$ 在 $z=1050.288$ mm 最大。二者分别描述局部强散射和整平面响应，因而不必位于同一深度。

![公开原始相干数据的三维正交投影、深度切片与点检查](../output/public-data/fig01_public_volume.png)

**图 6｜3DRIED 原始 IQ 的三维聚焦。** a，沿深度取最大幅度的 $x$–$y$ 投影；b、c，$x$–$z$ 和 $y$–$z$ 投影；d，横向积分能量最大处的深度切片；a–d 使用整个三维复图像的共同峰值归一。e，平面能量随深度的变化；f，独立球面单点通过同一重建算子后的深度剖面。实测深度均为本节元数据与未额外校准条件下的成像坐标。

为检查变换符号、坐标尺度与深度插值，独立生成同一 $407\times200$ 孔径上的球面回波 $d_+=e^{j4\pi fR/c_0}/R^2$，已知点为 $(24,-34,577)$ mm。通过完全相同的三维函数得到峰位 $(24,-34,578.088)$ mm，三个坐标误差为 $(0,0,1.088)$ mm，深度误差小于半个深度体素。该检查验证变换符号和坐标尺度。另在实测最强响应的横向坐标 $(x,y)=(-125,-100)$ mm 处，以满孔径球面路径直接作深度后向投影，采用相同的频率窗和孔径窗。直接 BP 与 RMA 的深度峰均为 775.553 mm，在 2.86182 mm 深度网格上差为 0；这一对照针对同一横向位置的深度切片。

![公开原始复数回波生成的三维阈值体素](../output/public-data/fig02_public_3d.png)

**图 7｜从重建三维复图像提取的三维响应。** 显示幅度不低于全体峰值 −15 dB 的体素，颜色表示各体素的成像深度；超过 35,000 个候选体素时按固定次序均匀抽取以便显示。体素来自式 (48) 的三维结果，横向结构和深度范围均与图 6 共用同一坐标。

原论文列出的目标距离为 55–60 cm [9]，因此图 8 另显示 $z=500$–$700$ mm 区域的横向投影和阈值体素。该区域直接从完整三维复图像选取，保留原深度坐标及全体幅度标度。较深处的强响应同时保留在图 6、7 中；直接 BP 对照表明，775.553 mm 的峰并非 Stolt 插值单独引入，也不能仅凭幅度把它归属为原论文所述近距目标。

![原论文目标距离附近的公开数据三维响应](../output/public-data/fig03_public_target_roi.png)

**图 8｜500–700 mm 深度区域的实测响应。** a，限定该深度范围的最大幅度投影；b，同一区域内幅度不低于 −18 dB 的体素，至多显示 18,000 点。两幅图均沿用完整体的全局峰值作为 0 dB，坐标未作距离偏移校正。

公开实验检验了原始宽带相干数据的深度聚焦与两种算子的一致性；实物绝对定位还需要已知位置及仪器时延标定。机载级联压缩的量化结论则来自第 6 节的共同数据实验。

## 8. 讨论

级联孔径成像需要根据原始场景模板族，同时设计前端保留子空间和后端匹配核。矩形求和选择固定的常数方向；其响应取决于原始载波相位在块内的变化。参考相位补偿压缩先把参考模板转为常数，再保留邻域内变化的低阶分量。因此，即使输出系数数量相同，保留的空间信息也可能相差很大。

式 (20) 解释了块中心近似产生双峰的原因，式 (27) 给出了真实压缩数据的匹配方式。压缩后的图像异常可能同时来自模板失配和投影损失：前者改变后端响应，后者改变可用测量。区分这两种作用后，可根据模板族在保留子空间外的残差改进压缩器，仅观察点响应的宽窄则不足以作出判断。

压缩所需的维数与有效视场有关。参考点附近的模板可以用少量系数表示；偏离参考点后，块内残余相位增大，所需维数也随之增加。式 (30)–(36) 分别从能量、相关性和局部定位信息衡量这种变化。因此，全场景压缩需要回答：在预定几何区域内达到给定质量要求，需要保留多少测量方向？多普勒滤波、低秩快速算子和信息保持压缩分别从频谱、计算与参数估计角度研究了相关问题 [3,7,8]，后续可沿这些方向比较方法。

三维结果还依赖观测方向的充分性。机载线阵与沿航迹运动形成两个空间孔径，带宽提供距离向分辨能力；公开近场数据通过二维机械扫描取得两个角向观测维度。两种采集方式可用共同的传播与匹配表达式处理，分辨尺度取决于各自的采样几何。本文通过仿真和公开数据检验了这一重建过程，后续将用机载数据考察同一模型下的通道校准、平台轨迹与真实散射特性。

## 9. 方法、指标与复现

### 9.1 系统参数

载频、阵列和运动尺度取自项目的[系统设计输入](../references/radar-system-design.md)与[作用距离计算输入](../references/radar-link-budget.md)。系统设计给出 24 发、24 收及阵元坐标，并讨论 5000 m 飞行高度；作用距离表包含 93.6 GHz 和 41.6667 m/s 配置。本文取 150 MHz 带宽，使未加窗单程距离单元约为 1 m；PRF 取便于比较的 66 kHz，接近输入计算表的 66.61824 kHz 配置。带宽、PRF、参考点、孔径长度和实验子集均作为本次数值模型的显式选择。

| 参数 | 配置 |
|---|---:|
| 光速 $c_0$ | 299792458 m/s |
| 载频 $f_c$；带宽 $B$ | 93.6 GHz；150 MHz |
| 波长 $\lambda$ | 3.2029108761 mm |
| 平台高度 $H_p$；地速 $v$ | 5000 m；41.6666667 m/s |
| PRF；发射时隙数；采集频率 | 66 kHz；24；2750 Hz |
| 采集周期间距 $\Delta y$ | 0.015151515164 m |
| 参考位置 $(x_0,y_0,h_0)$ | (−5, 2.5, 3) m |
| 参考正侧视斜距 | 4997.0025015 m |
| 接收阵元 | $0:0.060:1.380$ m，共 24 个 |
| 完整收发对数；虚拟中点跨度 | 576；1.4975 m |

发射阵元坐标为

$$
\begin{aligned}
x^{\rm tx}=\{&-0.115,-0.100,-0.085,-0.070,-0.050,-0.035,-0.020,-0.005,\\
&0.015,0.030,0.045,0.060,1.325,1.340,1.355,1.370,\\
&1.390,1.405,1.420,1.435,1.455,1.470,1.485,1.500\}\ {\rm m}.
\end{aligned}
\tag{50}
$$

576 个虚拟中点互异，但分布非均匀。系统参数描述完整采集几何；每项数值实验使用的实际通道、频率和慢时间子集另在结果中列出。

### 9.2 指标定义

单点宽度采用 $20\log_{10}(|I|/\max|I|)$ 的 −3.000 dB 连通区间全宽；交点在相邻采样的 dB 值之间线性插值。严格半功率对应 −3.01030 dB。峰位取固定重建网格上的最大值，报告相对于真值的误差；对于等高多峰，保留实际搜索得到的峰和完整切片。

压缩能量和 Fisher 信息分别按式 (35)、(36) 计算。含噪方法共享同一组原始采样噪声，压缩后噪声由各自的 $\mathbf C$ 产生。独立重复数按原始噪声实现计数。相干目标对同时改变间距和相对相位；扩展场景以多个复散射点在原始域叠加。

图像差异以完整 BP 为参考，比较时使用同一网格、观测和窗口。未拟合的三维复图像 NRMSE 为 $\|\mathbf i_C-\mathbf i_{\rm full}\|_2/\|\mathbf i_{\rm full}\|_2$。若允许拟合统一复尺度，记录

$$
\beta=\frac{\mathbf i_C^H\mathbf i_{\rm full}}{\mathbf i_C^H\mathbf i_C},\qquad
e_{\rm shape}=\frac{\|\beta\mathbf i_C-\mathbf i_{\rm full}\|_2}{\|\mathbf i_{\rm full}\|_2}.
\tag{51}
$$

这一指标衡量形状差异，统一增益由 $\beta$ 另行记录。独立峰值归一的图用于观察形状；图 5 另用共同幅度标度显示损失，原始测量的能量保持率由式 (35) 计算。

### 9.3 执行与产物

从仓库根目录进入 `src` 后运行：

```bash
cd src
matlab -batch "cascade_imaging"
matlab -batch "public_sar_3d"
```

[`cascade_imaging.m`](../src/cascade_imaging.m) 内的配置、场景、局部函数和绘图共同构成单一仿真入口；[`public_sar_3d.m`](../src/public_sar_3d.m) 对真实复数 ADC 数据完成孔径数据重排、三维聚焦和单点检查。两次实验均在 macOS 的 MATLAB R2021b 执行，运行日志的首行注明版本、平台和脚本，指标文件保存脚本 SHA-256、采样配置及运行读数。2026-10-29 的最终运行中，完整仿真含绘图耗时 212.23 s，其中五种方法、两类场景共用几何的三维 BP 耗时 139.61 s；公开数据处理含独立 BP 检查、点验证、存盘和绘图共耗时 145.60 s，其中实测体的 RMA 为 6.88 s。公开原始 MAT 为 714,245,776 bytes，SHA-256 为 `53ddd14c11ab7303a64f00d95c0eff02eccc22129bf68f296dd9a557423ae138`；出处和下载步骤见[数据来源记录](public-data-source.md)。两组完整三维复数数组及公开原始数据存于外置卷 `/Volumes/wangsr/w-band-sar-study/`，仓库保存复现入口、摘要指标及上述八幅论文图。术语选用及文献依据另见[术语核查记录](terminology-sources.md)。

## 参考文献

1. Ulander, L. M. H., Hellsten, H. & Stenstrom, G. Synthetic-aperture radar processing using fast factorized back-projection. *IEEE Transactions on Aerospace and Electronic Systems* **39**, 760–776 (2003). [DOI](https://doi.org/10.1109/TAES.2003.1238734).
2. Polisano, M. G., Manzoni, M. & Tebaldini, S. Synthetic Aperture Radar Processing Using Flexible and Seamless Factorized Back-Projection. *Remote Sensing* **17**, 1046 (2025). [原文](https://www.mdpi.com/2072-4292/17/6/1046).
3. Villano, M., Krieger, G. & Moreira, A. Data Volume Reduction in High-Resolution Wide-Swath SAR Systems. *5th IEEE Asia-Pacific Conference on Synthetic Aperture Radar* (2015). [DOI](https://doi.org/10.1109/APSAR.2015.7306169)；[DLR 原始论文](https://elib.dlr.de/96974/1/137.pdf).
4. Pollock, B. & Goodman, N. A. Detection Performance of Compressively Sampled Radar Signals. *IEEE Radar Conference*, 1117–1122 (2011). [作者机构全文](https://arrc.ou.edu/~goodman/pubs/RadarCon_11_detection_cs_radar_signals.pdf).
5. Rao, S. *MIMO Radar*. Texas Instruments, Application Report SWRA554A (2018 revision). [官方报告](https://www.ti.com/lit/an/swra554a/swra554a.pdf).
6. Bechter, J., Roos, F. & Waldschmidt, C. Compensation of Motion-Induced Phase Errors in TDM MIMO Radars. *IEEE Microwave and Wireless Components Letters* **27**, 1164–1166 (2017). [作者机构全文](https://mwt-www.e-technik.uni-ulm.de/world/data/downloads/papers/2017/2017_MTT_JB_Compensation_of_Motion_Induced_Phase_Errors_in_TDM_MIMO_Radars.pdf).
7. Demanet, L., Ferrara, M., Maxwell, N., Poulson, J. & Ying, L. A butterfly algorithm for synthetic aperture radar imaging. *SIAM Journal on Imaging Sciences* **5**, 203–243 (2012). [DOI](https://doi.org/10.1137/100811593)；[作者全文](https://math.mit.edu/icg/papers/butterfly-radar.pdf).
8. Heavens, A. F., Jimenez, R. & Lahav, O. Massive lossless data compression and multiple parameter estimation from galaxy spectra. *Monthly Notices of the Royal Astronomical Society* **317**, 965–972 (2000). [DOI](https://doi.org/10.1046/j.1365-8711.2000.03692.x).
9. Wei, S., Zhou, Z., Wang, M., Wei, J., Liu, S., Shi, J., Zhang, X. & Fan, F. 3DRIED: A High-Resolution 3-D Millimeter-Wave Radar Dataset Dedicated to Imaging and Evaluation. *Remote Sensing* **13**, 3366 (2021). [DOI](https://doi.org/10.3390/rs13173366)；[作者数据仓库](https://github.com/zzzc1n/3DRIED).

10. 韦维, 朱岱寅, 吴迪. 基于尺度变换原理的SAR波数域成像算法. *雷达学报* **9**, 354–362 (2020). [原文](https://radars.ac.cn/article/doi/10.12000/JR19112).
11. 易向东. 一种高效精确的FMCW SAR动静目标混合场景回波模拟方法. *电子与信息学报* **39**, 1872–1878 (2017). [原文](https://jeit.ac.cn/article/doi/10.11999/JEIT161384).
