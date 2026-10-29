<a id="_Toc38616689"></a>
公开

<table><tr><td><p>会签</p></td></tr><tr><td><p><a></a></p></td></tr><tr><td><p><a></a></p></td></tr><tr><td><p><a></a></p></td></tr><tr><td><p><a></a></p></td></tr><tr><td><p><a></a></p></td></tr><tr><td><p><a></a></p></td></tr><tr><td></td></tr><tr><td></td></tr><tr><td></td></tr><tr><td></td></tr><tr><td></td></tr><tr><td></td></tr></table>

<table><tr><td><p>名 称</p></td><td><p>毫米波线阵三维成像雷达 </p></td></tr><tr><td colspan="2"><p>技术方案</p></td></tr></table>

<table><tr><td></td></tr><tr><td></td></tr></table>

<table><tr><td><p>编写</p></td><td><p><a></a></p></td><td><p><a></a></p></td></tr><tr><td><p>校对</p></td><td><p><a></a></p></td><td><p><a></a></p></td></tr><tr><td><p>审核</p></td><td><p><a></a></p></td><td><p><a></a></p></td></tr><tr><td><p>标审</p></td><td><p><a></a></p></td><td><p><a></a></p></td></tr><tr><td><p>批准</p></td><td><p><a></a></p></td><td><p><a></a></p></td></tr></table>

文档修改记录

<table><tr><td><p>更改后版本</p></td><td><p>更改内容概述</p></td><td><p>日期</p></td><td><p>更改人</p></td><td><p>更改单编号</p></td></tr><tr><td></td><td></td><td></td><td></td><td><p>/</p></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr><tr><td></td><td></td><td></td><td></td><td></td></tr></table>

目  录

- [1 概述](#_Toc28799)
- [2 适用范围](#_Toc24802)
- [3 引用文件](#_Toc20466)
- [4 技术要求](#_Toc16776)
    - [4.1 产品安装位置](#_Toc29225)
    - 4.2 外形尺寸和接口要求
        - 4.2.1 外形尺寸和重量
        - 4.2.2 电气接口
    - [4.3 产品性能要求](#_Toc29361)
        - [4.3.1 高程方向分辨率优于1m](#_Toc14002)
        - [4.3.2 方位向分辨率优于1m](#_Toc21460)
        - [4.3.3 毫米波测绘带宽1.2 km～1.92 km（下视）](#_Toc22122)
    - 4.4 频率选择要求
    - 4.5 国产自主可控要求
- [5 系统组成和工作原理](#_Toc7867)
    - [5.1 系统组成](#_Toc10159)
    - [5.2 系统工作原理](#_Toc9190)
- [6 技术方案](#_Toc30203)
    - 6.1 硬件设计
        - [6.1.1 总体设计](#_Toc26066)
        - [6.1.2 W波段收发天线子系统](#_Toc20260)
        - [6.1.3 W频段雷达收发信道子系统](#_Toc3981)
        - 6.1.4 雷达信号采集模块子系统
        - 6.1.5 雷达信号处理机子系统
        - 6.1.6 惯导模块子系统
- [7 产线设计/改造方案](#_Toc30713)
- [8 可行性仿真分析（参考，可根据自己载荷修改下面条目）](#_Toc15489)
        - [8.1.1 高程方向分辨率优于1m](#_Toc26596)
        - [8.1.2 方位向分辨率优于1m](#_Toc13944)
        - [8.1.3 毫米波测绘带宽1.2 km～1.92 km（下视）](#_Toc25971)
- 9 自主可控情况（要求国产化率≥90%）
        - 9.1.1

        - 9.2.1 元器件清单

    - [10.1 MIMO布阵设计技术](#_Toc31164)
        - [10.1.1 技术难点](#_Toc28559)
        - 10.1.2 解决途径
    - [10.2 毫米波下视三维成像技术](#_Toc8728)
        - [10.2.1 技术难点](#_Toc13205)
        - [10.2.2 解决途径](#_Toc453)

    - [11.1 项目周期](#_Toc20271)
    - [11.2 进度安排](#_Toc18919)
    - [11.3 人员安排](#_Toc3905)

    - [12.1 硬件成果](#_Toc19054)
    - [12.2 交付文档](#_Toc20142)

    - [13.1 技术风险](#_Toc133)
    - [13.2 进度风险](#_Toc5572)

<a id="_Toc28799"></a>
# 1 概述

毫米波线阵三维成像雷达属于无人机应急测绘装备上一个提供毫米波三维图像的载荷，载荷技术指标为毫米波高程向分辨率优于1m，毫米波方位向分辨率优于1m，毫米波测绘带宽1.2km～1.92km（下视）。毫米波线阵三维成像雷达可以提供目标的形貌和位置信息，与可见光相机和激光雷达共同测绘识别灾情。

<a id="_Toc24802"></a>
# 2 适用范围

本技术方案适用于毫米波线阵三维成像雷达研制，明确雷达功能性能需求、雷达组成、工作原理等，为下一步工作提供依据。

<a id="_Toc20466"></a>
# 3 引用文件

《无人机灾害应急测绘与灾情快速感知载荷技术装备项目合同书》

<a id="_Toc16776"></a>
# 4 主要研究内容

本建设内容专注于装备研制，完成毫米波线阵三维成像雷达设计方案，进行毫米波阵列天线、毫米波宽带收发前端和雷达三维成像处理模块零部件研发，攻关MIMO稀疏布阵技术和毫米波下视三维成像算法等关键技术，完成3套毫米波线阵三维成像雷达研制。改造升级毫米波线阵三维成像雷达产线一套。

# 5 技术要求

<a id="_Toc29225"></a>
## 5.1 产品安装位置

毫米线阵三维成像雷达实时控制模块安装在机身第二载荷舱内，雷达天线安装在机腹下方，主起落架前方。安装位置示意图如下所示。

## 5.2 产品外形尺寸和接口要求

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/ef6754a11929dddd08340b2743e948816fb21da1c4172b4d2e75870fbca08216.jpg)

### 5.2.1 尺寸和重量约束

总重量：25kg。其中舱内重量5kg，舱外重量20kg。

尺寸约束：1800mm\*500mm\*82mm,φ250mm\*195mm

目前的设计尺寸：1900mm\*300mm\*100mm

### 5.2.2 接口要求

#### 5.2.2.1 电源接口

供电接口：J30J

舱外：28V 700W；舱内：28V 500W。

#### 5.2.2.2 通信接口

RS485。

<a id="_Toc29361"></a>
## 5.3 产品性能要求

<a id="_Toc14002"></a>
高程方向分辨率优于1m；

<a id="_Toc21460"></a>
方位向分辨率优于1m；

<a id="_Toc22122"></a>
毫米波测绘带宽1.2 km～1.92 km（下视）；

具备毫米波线阵三维成像雷达建模处理功能；

一致性：各样机之间性能指标差距≤1%。

可靠性要求：连续稳定运行10000h以上无故障（如何分解给毫米波雷达）

<a id="_Toc7867"></a>
# 6 系统组成和工作原理

<a id="_Toc10159"></a>
## 6.1 系统组成

毫米波线阵三维成像雷达包括W波段相控阵发射前端、W波段MIMO接收通道、采集处理模块、实时控制模块、电源转换模块、结构和电缆网组成。系统原理框图如下所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 5-1 毫米波线阵三维成像雷达系统原理框图

W波段相控阵发射前端包括1个发射一次变频模块、2个12通道移相衰减模块、6个4通道发射模块、24个W波段发射天线和时钟本振模块；W频段MIMO接收通道包括24个W波段接收天线、12个2通道接收模块和供电与控制模块；采集处理模块包括3个8通道采集板、主控板；实时控制模块包括光交换机和雷达信号处理机。电源转换模块包含28V转24V电源转换器和28V转24V电源转换器。毫米波线阵三维成像雷达的硬件产品配套表如下表所示。

<table><tr><td><p>序号</p></td><td><p>模块</p></td><td><p>数量</p></td></tr><tr><td><p>1</p></td><td><p>W波段相控阵发射前端</p></td><td><p>1</p></td></tr><tr><td><p>1.1</p></td><td><p>发射一次变频模块</p></td><td><p>1</p></td></tr><tr><td><p>1.2</p></td><td><p>12通道移相衰减模块</p></td><td><p>2</p></td></tr><tr><td><p>1.3</p></td><td><p>4通道发射模块</p></td><td><p>6</p></td></tr><tr><td><p>1.4</p></td><td><p>W波段发射天线</p></td><td><p>24</p></td></tr><tr><td><p>1.5</p></td><td><p>时钟本振模块</p></td><td><p>1</p></td></tr><tr><td><p>1.5.1</p></td><td><p>一本振（11.4GHz）</p></td><td><p>1</p></td></tr><tr><td><p>1.5.2</p></td><td><p>1分16功分器</p></td><td><p>1</p></td></tr><tr><td><p>1.5.3</p></td><td><p>二本振（21GHz）</p></td><td><p>1</p></td></tr><tr><td><p>1.5.4</p></td><td><p>1分10功分</p></td><td><p>2</p></td></tr><tr><td><p>2</p></td><td><p>W波段MIMO接收通道</p></td><td><p>1</p></td></tr><tr><td><p>2.1</p></td><td><p>W波段接收天线</p></td><td><p>24</p></td></tr><tr><td><p>2.2</p></td><td><p>2通道接收模块</p></td><td><p>12</p></td></tr><tr><td><p>2.3</p></td><td><p>供电与控制模块</p></td><td><p>1</p></td></tr><tr><td><p>3</p></td><td><p>采集处理模块</p></td><td><p>1</p></td></tr><tr><td><p>3.1</p></td><td><p>8通道采集板</p></td><td><p>3</p></td></tr><tr><td><p>3.2</p></td><td><p>主控板</p></td><td><p>1</p></td></tr><tr><td><p>4</p></td><td><p>实时控制模块</p></td><td><p>1</p></td></tr><tr><td><p>4.1</p></td><td><p>光交换机</p></td><td><p>1</p></td></tr><tr><td><p>4.2</p></td><td><p>雷达信号处理机</p></td><td><p>1</p></td></tr><tr><td><p>5</p></td><td><p>电源转换模块</p></td><td><p>1</p></td></tr><tr><td><p>5.1</p></td><td><p>28V转24V电源转换器</p></td><td><p>1</p></td></tr><tr><td><p>5.2</p></td><td><p>28V转12V电源转换器</p></td><td><p>1</p></td></tr><tr><td><p>6</p></td><td><p>结构</p></td><td><p>1</p></td></tr><tr><td><p>7</p></td><td><p>电缆网</p></td><td><p>1</p></td></tr></table>
  
表 5-1 毫米波线阵三维成像雷达配套表

<a id="_Toc9190"></a>
## 6.2 系统工作原理

毫米波线阵三维成像雷达工作时，由实时控制模块按照上位机配置的相关参数，产生雷达控制信号，控制信号经采集处理模块中的8通道采集板和主控板产生射频信号，射频信号分别进入W频段相控阵发射前端中的发射一次变频模块、12通道移相衰减模块、4通道发射模块完成上变频和移相操作后，由W波段相控阵发射前端中的W波段发射天线辐射向地面。地面目标散射后的回波信号由W波段MIMO接收通道中的接收天线接收，再经过2通道接收模块下变频后到采集处理模块，采集处理模块中的8通道采集模块采集回波信号送给雷达信号处理机进行数字采样和实时信号处理，最终将获取到的压缩三维图像通过网线传输到边缘计算平台。图 5-2所示为毫米波线阵三维成像雷达分系统的测绘过程示意图。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/51fd456143f7c81fa1f7343d4c10672dcacf167ad108ffaca92b0027fb479039.jpg)  
图 5-2 毫米波线阵三维成像雷达的测绘过程示意图

在飞机飞行轨道上，毫米波线阵三维成像雷达一次可以对一片矩形区域进行成像。其基本工作过程是:飞机在目标上空飞行时，载机平台上的毫米波线阵三维成像雷达发射毫米波信号照射目标，由毫米波线阵三维成像雷达接收毫米波回波并通过三维成像算法来完成三维图像获取。根据垂直航迹方向MIMO成像、高度维距离像和方位向合成孔径雷达成像来确定目标表面点的空间三维坐标，从而实现三维成像。

## 6.3 频率选择

产品频率选择满足工信部无〔2025〕22号 工业和信息化部印发的《雷达无线电管理规定（试行）》规定的相关设计要求。根据无线电定位主要业务划分，交通路侧雷达使用频率范围为92-94GHz,与相同频率FOD设备干扰保护距离应大于1公里。本产品选择93.2GHz\~94GHz频率，后续将根据交通路侧雷达的频率范围使用要求申请频率许可。

<a id="_Toc30203"></a>
# 7 技术方案

<a id="_Toc26066"></a>
## 7.1 总体设计

### 7.1.1 设计原则

贯彻“通用化、模块化、系列化”的设计思想，遵循总体规划、统一设计、统一规范的研制原则，简化种类，方便操作，使设备具有较好的兼容性、互换性和可扩展性。

充分发挥技术优势，系统集成尽量采用国内外通用、成熟、先进的技术和产品，保证系统的功能和指标满足任务需要。

利用我所近年来在相关方面的研究成果以及成熟技术和产品，确保系统的适用性、可靠性和先进性，缩短研制周期，降低系统研制风险。

### 7.1.2 总体方案概述

为了满足任务书指标要求，提出一种毫米波线阵三维成像雷达系统设计方案。

毫米波线阵三维成像雷达采用下视三维成像工作模式。飞机在目标上空飞行时，载机平台上的毫米波线阵三维成像雷达发射毫米波信号照射目标，由毫米波线阵三维成像雷达接收毫米波回波并经过三维成像处理来完成高度、方位和俯仰三维强度图像的获取。根据跨轨道方向MIMO阵列方向成像、高度维距离像和沿轨道方向合成孔径雷达成像来确定目标表面点的空间三维坐标，从而实现三维成像。各部分的工作原理如下：

W波段相控阵发射前端负责将将数字模块产生的线性调频脉冲信号上变频和移相，经过多级功率放大，将每路信号推到2w给到发射天线，形成发射波束并辐射。其中，时钟本振模块为接收和发射通道变频提供本振信号，为采集处理模块提供时钟信号。

W波段MIMO接收通道模块中接收天线接收到信号后进入24路接收通道。每路信号分别通过其中的低噪放，经过镜像抑制滤波后再通过次谐波混频器一次下变频到L频段，其中二本振信号将一次变频后的信号进行二次变频产生中频信号给采集处理模块。

采集处理模块负责发射信号产生、回波信号的采集功能，采用小型化的采集和处理模块研制，实时控制模块实现实时信号处理、系统主控并提供对外接口，具有处理实时性好的特点。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-1 毫米波线阵三维成像雷达组成框图

毫米波线阵三维成像雷达舱外部分包含W波段相控阵发射前端、W波段MIMO接收通道、采集处理模块和电源模块，通过整机结构进行集成，舱内部分为实时控制模块。各模块间通过线缆网连接。舱外部分通过减震平台与无人机相连接，隔离飞机姿态扰动。舱内部分采用单板卡设计，实现系统控制、信号产生、采集与处理以及与边缘计算平台的网络接口等功能。总体结构布局示意图如下图所示。

补充结构图

图 6-2 总体结构布局示意图

### 7.1.3 布阵设计

目前的毫米波阵列如果按照满足奈奎斯特采样定律的半波长布阵，存在布阵空间不足，阵列单元布不下的问题。MIMO（Multiple Input Multiple Output）稀疏布阵定义为一种多输入多输出的稀疏布阵方式，它突破了奈奎斯特采样定律的限制，解决了布阵空间不足的问题

天线稀疏布阵设计抽取方法1：3抽取。采用MIMO布阵设计，发射和接收单元各24个，布阵设计如下图所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-8阵列天线单元位置及等效天线单元位置

图中的蓝色“\*”表示24个接收天线单元位于MIMO阵列下侧，橙色“○”表示24个发射单元，按两组分布在左上和右上，中间黄色“●”为单元等效相位中心位置。接收天线单元的位置和发射天线单元的位置如下所示。

<table><tr><td colspan="8"><p>接收天线单元的位置（m）</p></td></tr><tr><td><p>0.000</p></td><td><p>0.060</p></td><td><p>0.120</p></td><td><p>0.180</p></td><td><p>0.240</p></td><td><p>0.300</p></td><td><p>0.360</p></td><td><p>0.420</p></td></tr><tr><td><p>0.480</p></td><td><p>0.540</p></td><td><p>0.600</p></td><td><p>0.660</p></td><td><p>0.720</p></td><td><p>0.780</p></td><td><p>0.840</p></td><td><p>0.900</p></td></tr><tr><td><p>0.960</p></td><td><p>1.020</p></td><td><p>1.080</p></td><td><p>1.140</p></td><td><p>1.200</p></td><td><p>1.260</p></td><td><p>1.320</p></td><td><p>1.380</p></td></tr></table>
  
表 6-3接收天线单元的位置  
表 6-4 发射天线单元的位置

<table><tr><td colspan="8"><p>发射天线单元的位置（m）</p></td></tr><tr><td><p>-0.115</p></td><td><p>-0.100</p></td><td><p>-0.085</p></td><td><p>-0.070</p></td><td><p>-0.050</p></td><td><p>-0.035</p></td><td><p>-0.020</p></td><td><p>-0.005</p></td></tr><tr><td><p>0.015</p></td><td><p>0.030</p></td><td><p>0.045</p></td><td><p>0.060</p></td><td><p>1.325</p></td><td><p>1.340</p></td><td><p>1.355</p></td><td><p>1.370</p></td></tr><tr><td><p>1.390</p></td><td><p>1.405</p></td><td><p>1.420</p></td><td><p>1.435</p></td><td><p>1.455</p></td><td><p>1.470</p></td><td><p>1.485</p></td><td><p>1.500</p></td></tr></table>

发射天线布阵以四个阵元一组，间隔是0.015m,总共三组。组与组之间的间隔是0.02m。阵列长度为1.615m。

下面为子阵天线单元方向图和阵因子方向图，子阵天线单元俯仰波束宽度为22.96°。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-9子阵天线单元方向图

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-10阵因子方向图

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-11阵列俯仰方向图

阵列俯仰方向图是单元方向图和阵列因子方向图的乘积。阵列俯仰方向图如上图所示。0度指向的方向图，与第一栅瓣的能量差为61.1171dB。11度指向的方向图，与第一栅瓣的能量差为36.165dB。0度指向的方向图，与最强噪声的能量差为63.4238dB。11度指向的方向图，与最强噪声的能量差为51.2645dB。有效动态范围大于50dB。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-7  0度时阵列俯仰方向图的局部放大

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-14  11度时阵列俯仰方向图的局部放大

0度和11度阵列天线的俯仰方向3dB天线阵列波束宽度θ分别是0.0764度，0.0775度。根据方位分辨率的计算公式：

Dx=2\*H\*tand(θ/2)

其中Dx为俯仰方向分辨率，H为飞行高度，当H为5000m时，俯仰方向分辨率为6.6672米和6.7632米。

### 7.1.4 系统结构设计

#### 7.1.4.1 结构设计思路

毫米波线阵三维成像雷达整机结构主要包含舱外和舱内两部分。结构设计的目的是：满足雷达系统技术指标和使用环境条件下，提出使雷达整机体积更小质量更轻的结构方案，对雷达系统各组成部件和各分系统仪器设备的结构进行合理的组合和分布，做好各分系统结构接口的协调工作。

毫米波线阵三维成像舱外尺寸主要受布阵方式和位置的影响。本方案采用两端发射中间接收的稀疏布阵方式，舱外整机结构包络尺寸为1900×300×100mm（长×宽×高），毫米波线阵三维成像雷达的整机结构如下图所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/87eae4287d52f842834ab6313c713efdd505eed959331c06b2276148acdabfca.jpg)  
图 6-16 舱外整机结构示意图

雷达整机结构主要由减震系统和雷达主机结构两大部分构成：

减震系统：主要用于降低飞机振动对雷达的影响，实现飞行姿态隔离，对内用于连接固定雷达主机，对外与无人机固定安装；

雷达主机结构内部主要包含的核心功能模块有：W波段相控阵发射前端、W波段MIMO接收通道、采集处理模块、电源模块，外层覆盖天线透波罩，无遮挡的同时可防水，满足雷达的各项工作指标。雷达支撑壳体内根据各模块的厚度和重量紧凑布局。内部各系统间通过线缆进行连接，根据各模块间的结构接口调整布局方向，满足接口易插拔，线缆最短，走线方便等需求。

补充结构图

图 6-58 毫米波线阵三维成像雷达主机结构爆炸图

#### 7.1.4.2 结构减震设计

整机对外减震设计：

整机与无人机之间的减振通过减震平台实现。

整机内部减震设计：

内部模块均有各自金属结构，保护内部印制板不因震动导致损伤。印制板等重要器件均使用导热垫和外壳相接触，既可以实现热传导达到散热目的，又可以软接触减少震动损伤。

#### 7.1.4.3 结构热设计

毫米波线阵三维成像雷达主要发热源为W波段相控阵发射前端、W波段MIMO接收通道、采集处理模块和实时控制模块，主要通过以下两种方式：

（1）热传导，直接将热传导在金属散热板和外壳上。内部模块与金属外壳直接安装。针对高功耗元件，利用金属的高导热系数，在结构设计上采用凸台作为热沉覆盖在发热元件上，为消除导热系数小的空气隙，功耗元件与凸台之间加导热垫；

（2）对流散热：风冷散热设计，同时在壳体外表面增加侧吹风扇，加速热量传导至对流空气中。

### 7.1.5 任务质量特性和功耗分析

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/ef6754a11929dddd08340b2743e948816fb21da1c4172b4d2e75870fbca08216.jpg)

根据结构设计结果与实际加工材料计算，得到各单机各零件的重量分配表如下所示。

<table><tr><td><p>序号</p></td><td><p>名称</p></td><td><p>子模块</p></td><td><p>数量(个)</p></td><td><p>单个重量(kg)</p></td><td><p>重量（kg）</p></td></tr><tr><td rowspan="5"><p>1</p></td><td rowspan="5"><p>W波段相控阵发射前端</p></td><td><p>发射一次变频模块</p></td><td><p>1</p></td><td><p>0.4</p></td><td><p>0.4</p></td></tr><tr><td><p>12通道移相衰减模块</p></td><td><p>2</p></td><td><p>0.2</p></td><td><p>0.4</p></td></tr><tr><td><p>4通道发射模块</p></td><td><p>6</p></td><td><p>0.6</p></td><td><p>3.6</p></td></tr><tr><td><p>W波段发射天线</p></td><td><p>24</p></td><td><p>0.08</p></td><td><p>1.92</p></td></tr><tr><td><p>时钟本振模块</p></td><td><p>1</p></td><td><p>0.25</p></td><td><p>0.25</p></td></tr><tr><td rowspan="2"><p>2</p></td><td rowspan="2"><p>W波段MIMO接收通道</p></td><td><p>W波段接收天线</p></td><td><p>24</p></td><td><p>0.08</p></td><td><p>1.92</p></td></tr><tr><td><p>2通道接收模块</p></td><td><p>12</p></td><td><p>0.3</p></td><td><p>3.6</p></td></tr><tr><td></td><td></td><td><p>供电和控制模块</p></td><td></td><td></td><td></td></tr><tr><td rowspan="2"><p>3</p></td><td rowspan="2"><p>采集处理模块</p></td><td><p>8通道采集板</p></td><td><p>3</p></td><td><p>0.2</p></td><td><p>0.6</p></td></tr><tr><td><p>主控板</p></td><td><p>1</p></td><td><p>0.2</p></td><td><p>0.2</p></td></tr><tr><td><p>4</p></td><td><p>电源转换模块</p></td><td><p>28V转24V电源转换器</p></td><td><p>1</p></td><td><p>0.25</p></td><td><p>0.25</p></td></tr><tr><td></td><td></td><td><p>28V转12V电源转换器</p></td><td><p>1</p></td><td><p>0.25</p></td><td><p>0.25</p></td></tr><tr><td><p>5</p></td><td><p>整机结构</p></td><td><p>整机结构</p></td><td><p>1</p></td><td><p>5</p></td><td><p>5</p></td></tr><tr><td><p>6</p></td><td><p>天线罩</p></td><td><p>天线罩</p></td><td><p>1</p></td><td><p>4</p></td><td><p>4</p></td></tr><tr><td><p>7</p></td><td><p>电缆网</p></td><td><p>电缆网</p></td><td><p>1</p></td><td><p>2.3</p></td><td><p>2.3</p></td></tr><tr><td colspan="3"><p>总重量（kg）</p></td><td colspan="3"><p>24.69（需要修改）</p></td></tr></table>
  
表 6-6毫米波线阵三维成像雷达舱内重量分析  
表 6-7毫米波线阵三维成像雷达舱内部分重量

<table><tr><td><p>序号</p></td><td><p>名称</p></td><td><p>数量(个)</p></td><td><p>单个重量(kg)</p></td><td><p>重量（kg）</p></td></tr><tr><td><p>1</p></td><td><p>雷达信号处理机</p></td><td><p>1</p></td><td><p>2</p></td><td><p>2</p></td></tr><tr><td><p>2</p></td><td><p>交换机</p></td><td><p>1</p></td><td><p>1</p></td><td><p>1</p></td></tr><tr><td><p>3</p></td><td><p>二次电源模块</p></td><td><p>1</p></td><td><p>2</p></td><td><p>2</p></td></tr><tr><td colspan="2"><p>总重量（kg）</p></td><td colspan="3"><p>5</p></td></tr></table>

毫米波线阵三维成像雷达的功耗主要来源于W波段相控阵发射前端、W波段MIMO接收通道、采集处理模块和实时处理模块四部分。W波段相控阵发射前端供电输入24V，24通道全开时产生的连续波电流48A，设计雷达发射占空比为30%，因此发射前端正常工作时产生的电流为14.4A，对应功耗345.6W。W波段MIMO接收通道供电输入24V，工作时单个模块产生的电流为0.5A，因此接收通道产生的功耗为288W。采集处理模块的供电输入为12V，单个8通道采集板功耗约30W，整个采集处理模块功耗约120W左右。实时处理模块功耗20V@5A，功耗约100W左右。考虑二次电源损耗整体功耗分配如下表所示。其中舱外功耗约856W，舱内功耗为144W	，总功耗小于1000W。

<table><tr><td></td><td><p>名称</p></td><td><p>功耗（W）</p></td></tr><tr><td><p>1</p></td><td><p>W波段相控阵发射前端</p></td><td><p>384</p></td></tr><tr><td><p>2</p></td><td><p>W波段MIMO接收通道</p></td><td><p>320</p></td></tr><tr><td><p>3</p></td><td><p>采集处理模块</p></td><td><p>152</p></td></tr><tr><td><p>4</p></td><td><p>实时控制模块</p></td><td><p>144</p></td></tr><tr><td colspan="2"><p>合计</p></td><td><p>1000</p></td></tr></table>
  
表 6-8 毫米波线阵三维成像雷达功耗分析

## 7.2 W波段相控阵发射前端设计

W波段相控阵发射前端包括1个发射一次变频模块、2个12通道移相衰减模块、6个4通道发射模块构成的发射通道、24个W波段发射天线和时钟本振模块。发射通道负责将1路DA产生的中频信号上变频（二次变频）到W频段，24路发射分成2个12路的相控阵发射前端并集成W频段相控阵发射天线。时钟本振模块部分产生高低本振信号支持多路的上下变频，同时给AD，DA提供参考时钟。组成框图如下所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-17W波段相控阵发射前端组成框图

<a id="_Toc20260"></a>
### 7.2.1 W波段发射天线

#### 7.2.1.1 主要技术指标

天线的主要技术指标如表 6-9所示。

<table><tr><td><p>序号</p></td><td><p>指标类型</p></td><td><p>指标要求</p></td></tr><tr><td></td><td><p>频率范围</p></td><td><p>93GHz-95GHz</p></td></tr><tr><td></td><td><p>中心频率</p></td><td><p>94GHz</p></td></tr><tr><td></td><td><p>工作带宽</p></td><td><p>2GHz</p></td></tr><tr><td></td><td><p>发射天线增益</p></td><td><p><a></a>≥23.0327dBi</p></td></tr><tr><td></td><td><p>接收天线增益</p></td><td><p>≥23.0327dBi</p></td></tr><tr><td></td><td><p>水平波束宽度</p></td><td><p>≥5°</p></td></tr><tr><td></td><td><p>垂直波束宽度</p></td><td><p>≤22°</p></td></tr></table>
  
表 6-9天线主要技术指标

#### 7.2.1.2 设计方案

毫米波线阵三维成像雷达分系统采用W波段天线，天线由发射天线和接收天线组成，天线在发射模式将W波段高频调频源信号辐射至目标。W波段相控阵发射前端中的W波段天线采用角锥喇叭设计，该天线易实现低副瓣特性。

根据分系统对天线低副瓣、高增益的使用需求，收发天线采用角锥喇叭天线的形式，以此达到单通道波束宽度的要求。角锥喇叭天线外形如下图所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/976d0663f44a11f2407ffb627f836feb21a03cddfaa5f5604305e78ec5546f99.jpg)  
图 6-17天线设计模型

经过指标估算，天线辐射口面约为12mm×31mm，可实现23.0327dBi的天线增益及6.12517°×22°的波束宽度要求。仿真结果如下图所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-18天线单元S11

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/d51430fa2ee77bf21d3e8269de6994b714cb117783b6893de57abbedc6accbc1.jpg)  
图 6-19天线方位向仿真结果（94GHz）

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-20天线距离向仿真结果（94GHz）

通过以上仿真设计，收发天线的方向图增益理论大于23.0327dBi，扣除可能的传输损耗1dB，实际天线增益大于22.0327dBi；水平方向的波束宽度约22°，俯仰波束宽度6°，基本满足设计要求。

### 7.2.2 发射通道设计

发射通道包含发射一次变频模块、12通道移相衰减模块和4通道发射模块，D/A产生一路1.8GHz±500MHz信号，二次上变频后变到W频段。其中第一次上变频到9.6GHz±400MHz，分成两个12路，每路都有移相衰减器，二次上变频到93.6GHz±400MHz通过本振抑制滤波器，最后经过W频段进行多级功率放大，将每路信号推到2w给到发射天线（24路）。其中两次变频采用的本振信号与接收通道共用。

发射通道整体结构示意图如下图所示：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/864f71550c4bc550eca44edab697d6ee864ebe7309a063b537dc8de4f00d674a.png)  
图 6-20 24路发射通道示意图

#### 7.2.2.1 主要技术指标

1. 输入中频：1.4GHz\~2.2GHz；
2. 输入中频数量：：1路；
3. 输入信号功率 ：≥0dBm；
4. 带宽：0.8GHz；
5. 输出射频信号；93.6GHz±400MHz；
6. 输出路数：24路（上下各12路）；
7. 移相位数：6位；
8. 输出信号功率：2W（单通道）；
9. 发射杂散抑制：45dBc（不含谐波）；

10）相位噪声要求：输出相位噪声：93.6GHz：

<table><tr><td><p>频偏（Hz）</p></td><td><p>100</p></td><td><p>1K</p></td><td><p>10K</p></td><td><p>100K</p></td><td><p>1M</p></td></tr><tr><td><p>相噪（dBc/Hz）</p></td><td><p>-70</p></td><td><p>-80</p></td><td><p>-85</p></td><td><p>-90</p></td><td><p>-105</p></td></tr></table>

#### 7.2.2.2 设计方案

##### 7.2.2.2.1 4通道发射模块

4通道发射模块具备4路输入输出信号，其中输入信号为变频模块变频后产生的中频信号9.2-10GHz，分别标记为IF1-IF4；输出信号标记为RFO1-RFO4通过天线输出。安装时每3个4通道发射模块定为一组，共包含12个发射通道，如下图所示。整个发射通道共设计为2组，合计24路发射通道。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/584ba292c251939ef607ef8485d817010a392f9f5219f00f91b3710e16414b2d.png)  
图 6-20 4通道发射模块结构图

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/ad4a9e11fa8eecabe41b73109727acf8549938dc150b3041b6e9669b3599085a.png)  
图 6-20 发射模块组

4通道发射模块的接口定义及输入输出信号设计要求如下表所示。

<table><tr><td><p>序号</p></td><td><p>标识</p></td><td><p>定义</p></td><td><p>接口类型</p></td><td><p>说明</p></td></tr><tr><td><p>1</p></td><td><p>M002T4-XS01</p></td><td><p>供电与控制口</p></td><td><p>J30J-15ZKP</p></td><td><p>+24V,TTL1~TTL4 ，连接到12路移相衰减模块</p></td></tr><tr><td><p>2</p></td><td><p>LO2</p></td><td><p>本振输入</p></td><td><p>SMA-K</p></td><td><p>＞0dBm@21GHz</p></td></tr><tr><td><p>3</p></td><td><p>IFIN1</p></td><td><p>中频输入</p></td><td></td><td><p>＞0dBm@9.2-10.0GHz</p></td></tr><tr><td><p>4</p></td><td><p>IFIN2</p></td><td><p>中频输入</p></td><td></td><td><p>＞0dBm@9.2-10.0GHz</p></td></tr><tr><td><p>6</p></td><td><p>IFIN3</p></td><td><p>中频输入</p></td><td></td><td><p>＞0dBm@9.2-10.0GHz</p></td></tr><tr><td><p>7</p></td><td><p>IFIN4</p></td><td><p>中频输入</p></td><td></td><td><p>＞0dBm@9.2-10.0GHz</p></td></tr><tr><td><p>8</p></td><td><p>RF1</p></td><td><p>发射输出</p></td><td></td><td><p>＞33dBm@93.2-94.0GHz</p></td></tr><tr><td><p>9</p></td><td><p>RF2</p></td><td><p>发射输出</p></td><td></td><td><p>＞33dBm@93.2-94.0GHz</p></td></tr><tr><td><p>10</p></td><td><p>RF3</p></td><td><p>发射输出</p></td><td></td><td><p>＞33dBm@93.2-94.0GHz</p></td></tr><tr><td><p>11</p></td><td><p>RF4</p></td><td><p>发射输出</p></td><td></td><td><p>＞33dBm@93.2-94.0GHz</p></td></tr></table>
  
表 6-9四路发射模块接口列表  
表 6-9供电与控制口M002T4-XS01的引脚定义

<table><thead><tr><th><p>线号</p></th><th><p>名称</p></th><th><p>定义</p></th><th><p>说明</p></th></tr><tr><th><p>1</p></th><th><p>TTL1</p></th><th><p>通道1触发+</p></th><th><p>双绞</p></th></tr><tr><th><p>2</p></th><th><p>TTL1地</p></th><th><p>通道1触发-</p></th><th><p>双绞</p></th></tr><tr><th><p>3</p></th><th><p>TTL2</p></th><th><p>通道2触发+</p></th><th><p>双绞</p></th></tr><tr><th><p>4</p></th><th><p>TTL2地</p></th><th><p>通道2触发-</p></th><th><p>双绞</p></th></tr><tr><th><p>5</p></th><th><p>TTL3</p></th><th><p>通道3触发+</p></th><th><p>双绞</p></th></tr><tr><th><p>6</p></th><th><p>TTL3地</p></th><th><p>通道3触发-</p></th><th><p>双绞</p></th></tr><tr><th><p>7</p></th><th><p>TTL4</p></th><th><p>通道4触发+</p></th><th><p>双绞</p></th></tr><tr><th><p>8</p></th><th><p>TTL4地</p></th><th><p>通道4触发-</p></th><th><p>双绞</p></th></tr><tr><th><p>9</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th rowspan="6"><p>四通道全开, 连续波电流8A.</p><p>二次稳压,产生-5V,+5V,+15V时序电.</p><p>脉冲调制和近端储能.</p></th></tr><tr><th><p>10</p></th><th><p>供电输入</p></th><th><p>+24V</p></th></tr><tr><th><p>11</p></th><th><p>供电输入</p></th><th><p>+24V</p></th></tr><tr><th><p>12</p></th><th><p>供电地</p></th><th><p>+24V地</p></th></tr><tr><th><p>13</p></th><th><p>供电地</p></th><th><p>+24V地</p></th></tr><tr><th><p>14</p></th><th><p>供电地</p></th><th><p>+24V地</p></th></tr><tr><th><p>15</p></th><th><p>NC</p></th><th></th><th></th></tr></thead></table>

安装方式:

1. 用M2螺钉安装到天线模块
2. 用M3螺钉安装到整机结构骨架

##### 7.2.2.2.2 12通道的移相衰减模块

12通道的移相衰减模块如下图所示,具备一路射频输入接口和12路射频输出接口（见背面）。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/7bab5060e329950c6a3570f83ec058e991f77e738b27ab083d7595d809bd19e7.png)  
图 6-18 12通道移相衰减模块正面

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/fa03b5411240de92e00646b641d8bc1525b926d759158d459d3e1e43db289ab8.png)  
图 6-18 12通道移相衰减模块背面

12通道的移相衰减模块安装结构如下图所示。其中12通道的移相衰减模块通过背面的SMP连接器与四路发射模块的输入信号信号端连接，12通道移相衰减模块信号输入端通过射频电缆与发射一次变频模块射频信号输出端口连接。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/cd57a33a0d9f0b86acd93b36c1092c085c1da651878724abd24a760b53e3d42a.png)  
图 6-18 12通道移相衰减模块结构图

12通道移相衰减模块接口定义及输入输出信号设计要求如下表所示：

表 6-9 12通道移相衰减模块接口定义

<table><tr><td><p>序号</p></td><td><p>标识</p></td><td><p>定义</p></td><td><p>接口类型</p></td><td><p>说明</p></td></tr><tr><td><p>1</p></td><td><p>RFIN</p></td><td><p>射频输入</p></td><td><p>SMP-K</p></td><td><p>＞15dBm@9.2-10.0GHz</p></td></tr><tr><td><p>2~13</p></td><td><p>RFO1~RFO12</p></td><td><p>射频输出</p></td><td></td><td><p>0dBm±1dB@9.2-10.0GHz</p></td></tr><tr><td><p>14</p></td><td><p>M006T12-XS01</p></td><td><p>供电控制输入</p></td><td><p>J30J-37ZKP</p></td><td><p>连接到供电与控制模块</p></td></tr><tr><td><p>15</p></td><td><p>M006T12-XS02</p></td><td><p>供电控制输出</p></td><td><p>J30J-15ZKP</p></td><td><p>连接到M002T4-XS01</p></td></tr><tr><td><p>16</p></td><td><p>M006T12-XS03</p></td><td><p>供电控制输出</p></td><td><p>J30J-15ZKP</p></td><td><p>连接到M002T4-XS01</p></td></tr><tr><td><p>14</p></td><td><p>M006T12-XS04</p></td><td><p>供电控制输出</p></td><td><p>J30J-15ZKP</p></td><td><p>连接到M002T4-XS01</p></td></tr></table>
  
表 6-9  供电与控制口M006T12-XS01节点定义如下：

<table><thead><tr><th><p>线号</p></th><th><p>名称</p></th><th><p>定义</p></th><th><p>说明</p></th></tr><tr><th><p>1</p></th><th><p>LD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>波控码生效LD</p><p>主控板——&gt;12通道移相衰减模块A</p></th></tr><tr><th><p>2</p></th><th><p>LD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th><p>3</p></th><th><p>TXEN_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>发射波门out</p><p>主控板——&gt;12通道移相衰减模块A</p></th></tr><tr><th><p>4</p></th><th><p>TXEN_N</p></th><th><p>422 3.3V</p></th></tr><tr><th><p>5</p></th><th><p>TXD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>控制串口T</p><p>主控板——&gt;12通道移相衰减模块A</p></th></tr><tr><th><p>6</p></th><th><p>TXD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th><p>7</p></th><th><p>RXD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>控制串口R</p><p>12通道移相衰减模块A——&gt;主控板</p></th></tr><tr><th><p>8</p></th><th><p>RXD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th><p>9</p></th><th><p>TTL+</p></th><th><p>TTL 3.3v</p></th><th rowspan="2"><p>预留</p><p>主控板——&gt;12通道移相衰减模块A</p></th></tr><tr><th><p>10</p></th><th><p>TTL地</p></th><th><p>TTL 地</p></th></tr><tr><th><p>11</p></th><th><p>LD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>波控码生效LD</p><p>主控板——&gt;12通道移相衰减模块B</p></th></tr><tr><th><p>12</p></th><th><p>LD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th><p>13</p></th><th><p>TXEN_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>发射波门out</p><p>主控板——&gt;12通道移相衰减模块B</p></th></tr><tr><th><p>14</p></th><th><p>TXEN_N</p></th><th><p>422 3.3V</p></th></tr><tr><th><p>15</p></th><th><p>TXD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>控制串口T</p><p>主控板——&gt;12通道移相衰减模块B</p></th></tr><tr><th><p>16</p></th><th><p>TXD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th><p>17</p></th><th><p>RXD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>控制串口R</p><p>12通道移相衰减模块B——&gt;主控板</p></th></tr><tr><th><p>18</p></th><th><p>RXD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th><p>19</p></th><th><p>TTL+</p></th><th><p>TTL 3.3v</p></th><th><p>预留</p><p>主控板——&gt;12通道移相衰减模块B</p></th></tr><tr><th><p>20</p></th><th><p>TTL地</p></th><th><p>TTL 地</p></th><th><p>双绞</p></th></tr><tr><th><p>21~29</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th rowspan="2"><p>12通道全开, 连续波电流24A.二次稳压,产生-5V,+5V,+15V时序电.脉冲调制和近端储能.</p></th></tr><tr><th><p>30~37</p></th><th><p>供电地</p></th><th><p>+24V地</p></th></tr></thead></table>

##### 7.2.2.2.3  发射一次变频模块

发射一次变频模块，主要产生发射需要的9.2-10GHz信号，根据设计要求其中IF IN为发射链路的输入信号频率为1.4～2GHz,本振信号为11.4GHz,经上变频后输出频率为9.2～10GHz的两路信号到12通道移相衰减模块。整体设计如下所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/ad1e4a4c5c737ac04fb95e788aecdf87ff7015c5cc1c2480c90b4a8974c2981e.png)  
图 6-18 发射一次变频模块结构图

表 6-9 发射一次变频模块接口

<table><tr><td><p>序号</p></td><td><p>标识</p></td><td><p>定义</p></td><td><p>接口定义</p></td><td><p>说明</p></td></tr><tr><td><p>1</p></td><td><p>XS01</p></td><td><p>供电输入</p></td><td><p>J30J_9ZKP</p></td><td><p>含锁定指示</p></td></tr><tr><td><p>2</p></td><td><p>LO_IN</p></td><td><p>一本输入</p></td><td><p>SMA-K</p></td><td><p>3dBm±2dB@11.4GHz</p></td></tr><tr><td><p>3</p></td><td><p>IF_IN</p></td><td><p>中频输入</p></td><td><p>SMA-K</p></td><td><p>0dBm@1.4-2.0GHz</p></td></tr><tr><td><p>4</p></td><td><p>RF_OUT1</p></td><td><p>二中输出</p></td><td><p>SMA-K</p></td><td><p>13dBm@9.2-10GHz</p></td></tr><tr><td></td><td><p>RF_OUT2</p></td><td></td><td><p>SMA-K</p></td><td></td></tr></table>
  
表 6-9 供电与控制口XS01的引脚定义

<table><thead><tr><th><p>线号</p></th><th><p>名称</p></th><th><p>定义</p></th><th><p>说明</p></th></tr><tr><th><p>1</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>2</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>3</p></th><th><p>供电输入地</p></th><th><p>+24V-</p></th><th></th></tr><tr><th><p>4</p></th><th><p>供电输入地</p></th><th><p>+24V-</p></th><th></th></tr><tr><th><p>5</p></th><th><p>NC</p></th><th></th><th></th></tr><tr><th><p>6</p></th><th><p>NC</p></th><th></th><th></th></tr><tr><th><p>7</p></th><th><p>NC</p></th><th></th><th></th></tr><tr><th><p>8</p></th><th><p>NC</p></th><th></th><th></th></tr><tr><th><p>9</p></th><th><p>NC</p></th><th></th><th></th></tr></thead></table>

#### 7.2.2.3 指标分析

发射一次变频模块主要是为发射模块提供中频输入信号，如下表所示该模块输入信号频率为1.4～2.2GHz输入功率为 0dBm。一本振频率11.4GHz 输入信号功率为13dBm,上变频到9.2～10GHz,经滤波放大后输出功率为13dBm。

表 6-9 发射一次变频模块链路预算

<table><tr><td colspan="7"><p>发射一次变频模块链路核算</p></td><td colspan="2"><p>常温</p></td></tr><tr><td><p>功能</p></td><td><p>型号</p></td><td><p>频率GHz</p></td><td><p>增益dB</p></td><td><p>NF dB</p></td><td><p>输出P-1,dBm</p></td><td><p>输入功率,dBm</p></td><td><p>输出功率,dBm</p></td><td><p>总增益,dBm</p></td></tr><tr><td><p>连接器</p></td><td><p>SMA</p></td><td><p>1.4~2.2</p></td><td><p>-0.2</p></td><td><p>0.2</p></td><td><p>　</p></td><td><p>0</p></td><td><p>-0.2</p></td><td><p>-0.2</p></td></tr><tr><td><p>温补衰减器</p></td><td><p>6dB</p></td><td><p>　</p></td><td><p>-7</p></td><td><p>7</p></td><td><p>　</p></td><td><p>-0.2</p></td><td><p>-7.2</p></td><td><p>-7.2</p></td></tr><tr><td><p>放大器</p></td><td><p>预留</p></td><td><p>　</p></td><td><p>　</p></td><td><p>　</p></td><td><p>　</p></td><td><p>-7.2</p></td><td><p>-7.2</p></td><td><p>-7.2</p></td></tr><tr><td><p>衰减器</p></td><td><p>预留</p></td><td><p>　</p></td><td><p>　</p></td><td><p>　</p></td><td><p>　</p></td><td><p>-7.2</p></td><td><p>-7.2</p></td><td><p>-7.2</p></td></tr><tr><td><p>混频器</p></td><td><p>MM1-0115H</p></td><td><p>1G-15G</p></td><td><p>-8.5</p></td><td><p>8.5</p></td><td><p>10</p></td><td><p>-7.2</p></td><td><p>-15.7</p></td><td><p>-15.7</p></td></tr><tr><td><p>放大器</p></td><td><p>HGC417A</p></td><td><p>8G-12G</p></td><td><p>30.5</p></td><td><p>1</p></td><td><p>27.5</p></td><td><p>-15.7</p></td><td><p>14.8</p></td><td><p>14.8</p></td></tr><tr><td><p>滤波器</p></td><td><p>定制</p></td><td><p>9.2-10</p></td><td><p>-1.5</p></td><td><p>0</p></td><td><p>　</p></td><td><p>14.8</p></td><td><p>13.3</p></td><td><p>13.3</p></td></tr></table>

四路发射模块采用4路独立的输入输出，射频链路预算如下表所示：其中输入信号（从12通道移相衰减模块输入）设计为10dBm,经过混频后产生93.2-94GHz的射频信号，经过两次放大后最终输出信号功率大于2W；

表 6-9路发射通道射频链路预算

<table><tr><td colspan="8"><p>发射通道链路核算</p></td><td colspan="2"><p>常温</p></td><td rowspan="2"><p>备注</p></td></tr><tr><td><p>模块</p></td><td><p>功能</p></td><td><p>型号</p></td><td><p>频率GHz</p></td><td><p>增益dB</p></td><td><p>NF dB</p></td><td><p>输出P-1,dBm</p></td><td><p>输入功率,dBm</p></td><td><p>输出功率,dBm</p></td><td><p>总增益,dBm</p></td></tr><tr><td rowspan="8"><p>4通道发射模块</p></td><td><p>连接器</p></td><td><p>SMP</p></td><td><p>9.2~10</p></td><td><p>-0.2</p></td><td><p>0.2</p></td><td></td><td><p>10</p></td><td><p>9.8</p></td><td><p>-0.2</p></td><td></td></tr><tr><td><p>放大器</p></td><td><p>预留</p></td><td></td><td><p>0</p></td><td></td><td></td><td><p>9.8</p></td><td><p>9.8</p></td><td><p>-0.2</p></td><td></td></tr><tr><td><p>衰减器</p></td><td></td><td></td><td><p>-5</p></td><td></td><td></td><td><p>9.8</p></td><td><p>4.8</p></td><td><p>-5.2</p></td><td></td></tr><tr><td><p>混频器</p></td><td><p>TCC2002M</p></td><td></td><td><p>-12</p></td><td><p>12</p></td><td><p>10</p></td><td><p>4.8</p></td><td><p>-7.2</p></td><td><p>-17.2</p></td><td><p>本振2：21GHZ</p></td></tr><tr><td><p>放大器</p></td><td><p>TCC2119A</p></td><td><p>92-96</p></td><td><p>20</p></td><td><p>3.5</p></td><td><p>27</p></td><td><p>-7.2</p></td><td><p>12.8</p></td><td><p>2.8</p></td><td></td></tr><tr><td><p>固定衰减器</p></td><td><p>TCC1905T</p></td><td><p>92-96</p></td><td><p>0</p></td><td></td><td></td><td><p>12.8</p></td><td><p>12.8</p></td><td><p>2.8</p></td><td><p>预留</p></td></tr><tr><td><p>放大器</p></td><td><p>TCC2117A</p></td><td><p>92-96</p></td><td><p>21</p></td><td></td><td><p>34</p></td><td><p>12.8</p></td><td><p>33.8</p></td><td><p>23.8</p></td><td></td></tr><tr><td><p>波导探针</p></td><td></td><td></td><td><p>-0.3</p></td><td></td><td></td><td><p>33.8</p></td><td><p>33.5</p></td><td><p>23.5</p></td><td></td></tr></table>

**末级放大器：**

W波段功率放大器芯片TCC2117A频率范围覆盖92-96GHz,饱和输出可达34dBm, 满足输出功率大于2W（33dBm）的指标要求。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/55328f5a95c67bb4c9461ac4c67900f8ad69fe1b33ffbb8d315fdf88fcb2db41.png)

**混频器：**

混频器采用W波段高中频混频器芯片TCC2002M，频率范围覆盖70-110GHz,变频损耗为12dBm, 本振到射频的隔离度为25dBm,射频输入功率P1dB为6dBm,各项性能满足射频链路设计。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/0a6be04af3c42f714e8dfe397bcaea613cca8222f7d1bbb5de5c8e4ea0ea7bf1.png)

### 7.2.3 时钟本振模块设计

#### 7.2.3.1 主要技术指标

100MHz参考输出功率：5±2dBm；

100MHz稳态相位噪声：

≤-95dBc/Hz@10Hz；

≤-130dBc/Hz@100Hz；

≤-155 dBc/Hz@1KHz；

≤-160dBc/Hz@10KHz；

≤-165dBc/Hz@100KHz。

300MHz参考输出功率：5±2dBm；

300MHz稳态相位噪声：

≤-95dBc/Hz@10Hz；

≤-130dBc/Hz@100Hz；

≤-155 dBc/Hz@1KHz；

≤-160dBc/Hz@10KHz；

≤-165dBc/Hz@100KHz。

#### 7.2.3.2 设计方案

收发链路变频采用共用一本振信号11.4GHz（13路）和二本振信号21GHz（18路）。时钟本振模块包含一本振、1分16功分器、二本振和1分10功分器四个模块。一本振输出信号经1分16路功分器后，其中一路信号到达发射一次变频模块的本振信号的输入端口如图15D所示，剩下的12路到达12个接收模块的LO1输入端，参与接收的二次变频。二本振21GHz信号经过一个10路功分器后其中6路信号到达6个4通道发射模块的LO2端，参与发射二次变频，剩余12路信号达到接收模块的LO2端参与接收一次变频。

一本振模块如下图所示，包含一路本振输出和参考时钟输入（100MHz）。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/0b5717fb6e5c69ba5cd1f1d32aaa976b0090f95dac821be27ef962c642cc2425.png)  
图 6-20 一本振结构示意图

表 6-9 一本振振接口列表

<table><tr><td><p>序号</p></td><td><p>标识</p></td><td><p>定义</p></td><td><p>接口类型</p></td><td><p>说明</p></td></tr><tr><td><p>1</p></td><td><p>XS01</p></td><td><p>供电输入</p></td><td><p>J30J_9ZKP</p></td><td><p>含锁定指示，连接到供电与控制模块</p></td></tr><tr><td><p>2</p></td><td><p>REFIN</p></td><td><p>参考输入</p></td><td><p>SMA-K</p></td><td><p>0dBm±2dB@100MHz</p></td></tr><tr><td><p>3</p></td><td><p>LO1</p></td><td><p>一本输出</p></td><td><p>SMA-K</p></td><td><p>17dBm@11.4GHz</p></td></tr></table>
  
表 6-9 供电与控制口XS01的引脚定义

<table><thead><tr><th><p>线号</p></th><th><p>名称</p></th><th><p>定义</p></th><th><p>说明</p></th></tr><tr><th><p>1</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>2</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>3</p></th><th><p>供电输入地</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>4</p></th><th><p>供电输入地</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>5</p></th><th><p>锁定指示</p></th><th><p>DL1</p></th><th><p>一本振锁定指示,高有效</p></th></tr><tr><th><p>6</p></th><th><p>NC</p></th><th></th><th><p>内部接口,不连接</p></th></tr><tr><th><p>7</p></th><th><p>NC</p></th><th></th><th><p>内部接口,不连接</p></th></tr><tr><th><p>8</p></th><th><p>NC</p></th><th></th><th><p>内部接口,不连接</p></th></tr><tr><th><p>9</p></th><th><p>NC</p></th><th></th><th><p>内部接口,不连接</p></th></tr></thead></table>

一本振输出信号经过1分16路功分器后进行分发，功分器结构和接口统计如下所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/45258507f1b0956f2a418048b427f74da130a43b498d6d3234f1c624de70b47c.png)  
图 6-20  1分16功分器模块  
表 6-9 本振信号分配

一本振功分接口统计(1分16模块,置中心)：

<table><tr><td><p>频率GHz</p></td><td><p>位置</p></td><td><p>数量(路数)</p></td></tr><tr><td><p>11.4GHz</p></td><td><p>到发射1次变频</p></td><td><p>1个模块共1路</p></td></tr><tr><td><p>11.4GHz</p></td><td><p>到接收2次变频</p></td><td><p>12</p></td></tr><tr><td colspan="2"><p>合计</p></td><td><p>13/16 (3/16路接负载)</p></td></tr></table>

二本振模块如下图所示，包含一路本振输出和两路本振输出以及参考时钟输出（100MHz、300MHz），100MHz提供给一本振模块，300MHz时钟提供给采集处理模块进行时间同步。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/a3a40908717b71e5b4f5ac4554b65da4fd272cf7b090856d698f085cc8f61aeb.png)  
图 6-20 二本振结构示意图

表 6-9 二本振接口列表

<table><tr><td><p>序号</p></td><td><p>标识</p></td><td><p>定义</p></td><td><p>接口类型</p></td><td><p>说明</p></td></tr><tr><td><p>1</p></td><td><p>XS01</p></td><td><p>供电输入</p></td><td><p>J30J_9ZKP</p></td><td><p>含锁定指示，连接到供电与控制模块</p></td></tr><tr><td><p>2</p></td><td><p>REOUT</p></td><td><p>参考输出</p></td><td><p>SMA-K</p></td><td><p>内置晶振5dBm±2dB@100MHz</p></td></tr><tr><td></td><td><p>CLKOUT 1</p></td><td><p>时钟输出</p></td><td><p>SMA-K</p></td><td><p>300MHz时钟</p></td></tr><tr><td></td><td><p>CLKOUT 2</p></td><td><p>时钟输出</p></td><td><p>SMA-K</p></td><td><p>300MHz时钟</p></td></tr><tr><td></td><td><p>CLKOUT 3</p></td><td><p>时钟输出</p></td><td><p>SMA-K</p></td><td><p>300MHz时钟</p></td></tr><tr><td></td><td><p>CLKOUT 4</p></td><td><p>时钟输出</p></td><td><p>SMA-K</p></td><td><p>300MHz时钟</p></td></tr><tr><td><p>3</p></td><td><p>LO2_OUTA</p></td><td><p>二本输出</p></td><td><p>SMA-K</p></td><td><p>13dBm@21GHz</p></td></tr><tr><td><p>4</p></td><td><p>LO2_OUTB</p></td><td><p>二本输出</p></td><td><p>SMA-K</p></td><td><p>13dBm@21GHz</p></td></tr></table>
  
表 6-9 供电与控制口XS01的引脚定义

<table><thead><tr><th><p>线号</p></th><th><p>名称</p></th><th><p>定义</p></th><th><p>说明</p></th></tr><tr><th><p>1</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>2</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>3</p></th><th><p>供电输入地</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>4</p></th><th><p>供电输入地</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>5</p></th><th><p>锁定指示</p></th><th><p>DL2</p></th><th><p>二本振锁定指示,高有效</p></th></tr><tr><th><p>6</p></th><th><p>NC</p></th><th></th><th><p>内部接口,不连接</p></th></tr><tr><th><p>7</p></th><th><p>NC</p></th><th></th><th><p>内部接口,不连接</p></th></tr><tr><th><p>8</p></th><th><p>NC</p></th><th></th><th><p>内部接口,不连接</p></th></tr><tr><th><p>9</p></th><th><p>NC</p></th><th></th><th><p>内部接口,不连接</p></th></tr></thead></table>

二本振21GHz信号分辨经过一个10路功分器，功分后的本振信号其中三路到达4通道发射模块参与二次上变频，将X频段信号上变频到W频段进行发射。6路到达2通道接收模块进行一次下变频。

表 6-9 本振信号分配

二本振功分接口统计(两个1分10模块,置两侧)

<table><tr><td><p>频率GHz</p></td><td><p>位置</p></td><td><p>数量</p></td></tr><tr><td><p>21GHz</p></td><td><p>到发射2次变频</p></td><td><p>6个模块共6路</p></td></tr><tr><td><p>21GHz</p></td><td><p>到接收1次变频</p></td><td><p>12个模块共12路</p></td></tr><tr><td colspan="2"><p>合计</p></td><td><p>18/20 (2/20路接负载)</p></td></tr></table>

#### 7.2.3.3 频率规划方案

频率规划方案如表 6-10所示：

表 6-10 发射频率规划方案

<table><tr><td><p>输入频率IF1</p></td><td><p>低本振LO1</p></td><td><p>第一次变频IF2</p></td><td><p>高本振LO2</p></td><td><p>RF</p></td></tr><tr><td><p>1.4GHz-2.2GHz</p></td><td><p>11.4GHz</p></td><td><p>9.2GHz-10.0GHz</p></td><td><p>84GHz</p></td><td><p>93.2GHz-94GHz</p></td></tr></table>

对于发射而言：

n\*IF1±m\*LO1，除了n=1,m=1外,n+m≤8内无组合频率落在IF2±500MHz频带内。

n\*IF2±m\*LO2，除了n=1,m=1外,n+m≤9内无组合频率落在RF±2GHz频带内。

以上频点归化使发射满足杂散大于50dBc要求。

特别注意，由于LO1+LO2落在了RF±1GHz频带内。所以对LO1的隔离格外重要。需要防止LO1泄露到高混频处。

对于接收：

表 6-11 接收频率规划方案

<table><tr><td><p>输入频率RF</p></td><td><p>本振LO1</p></td><td><p>IF</p></td><td><p>镜像</p></td></tr><tr><td><p>93.2GHz-94GHz</p></td><td><p>91.8GHz</p></td><td><p>1.4GHz-2.2GHz</p></td><td><p>90.4GHz~89.6</p></td></tr></table>

nRF±m\*LO除了n=1,m=1外,n+m≤10内无组合频率落在IF±500MHz频带内；镜像抑制可以滤除。

#### 7.2.3.4 指标分析

一本振频率源模块为定制输出点频为11.4GHz，输出功率为27dBm,经过16路功分器分配后输出信号功率为14.5dBm,满足发射一次变频模块对本振输入信号的设计值。

表 6-9  一本振模块链路预算

<table><tr><td colspan="5"><p>LO1 :11.4GHz  一本振模块链路预算</p></td><td colspan="2"><p>常温</p></td></tr><tr><td><p>功能</p></td><td><p>型号</p></td><td><p>频率GHz</p></td><td><p>增益dB</p></td><td><p>输入功率,dBm</p></td><td><p>输出功率,dBm</p></td><td><p>总增益,dBm</p></td></tr><tr><td><p>频率源</p></td><td><p>定制</p></td><td><p>11.4</p></td><td><p>　</p></td><td><p>0</p></td><td><p>27</p></td><td><p>0</p></td></tr><tr><td><p>功分器</p></td><td><p>定制</p></td><td><p>8-12GHz</p></td><td><p>-12.5</p></td><td><p>27</p></td><td><p>14.5</p></td><td><p>4.5</p></td></tr></table>

二本振模块包含10.5GHZ频率源经过二次倍频并将信号放大到26dB,并功分两路信号输出，最终经过两个10路功分器到达发射模块第二次变频和接收模块第一次变频。

表 6-9  二本振模块链路预算

<table><tr><td colspan="6"><p>LO2 :21GHz    二本振模块链路预算</p></td><td colspan="3"><p>常温</p></td></tr><tr><td><p>功能</p></td><td><p>型号</p></td><td><p>频率GHz</p></td><td><p>增益dB</p></td><td><p>P-1dB</p></td><td><p>NF dB</p></td><td><p>输出P-1,dBm</p></td><td><p>输入功率,dBm</p></td><td><p>输出功率,dBm</p></td></tr><tr><td><p>频率源</p></td><td><p>定制</p></td><td><p>10.5</p></td><td><p>0</p></td><td><p>　</p></td><td><p>　</p></td><td><p>　</p></td><td><p>4</p></td><td><p>4</p></td></tr><tr><td><p>衰减器</p></td><td><p>预留</p></td><td><p>　</p></td><td><p>　</p></td><td></td><td><p>　</p></td><td><p>　</p></td><td><p>4</p></td><td><p>4</p></td></tr><tr><td><p>倍频器X2</p></td><td><p>HGC577</p></td><td><p>21</p></td><td><p>　</p></td><td><p>　</p></td><td><p>　</p></td><td><p>　</p></td><td><p>4</p></td><td><p>18</p></td></tr><tr><td><p>滤波器</p></td><td><p>HGC170-24A</p></td><td><p>　</p></td><td><p>-2.4</p></td><td></td><td><p>　</p></td><td><p>　</p></td><td><p>18</p></td><td><p>15</p></td></tr><tr><td><p>衰减器</p></td><td><p>10dB</p></td><td><p>　</p></td><td><p>-6</p></td><td></td><td><p>　</p></td><td><p>　</p></td><td><p>15</p></td><td><p>9</p></td></tr><tr><td><p>放大器</p></td><td><p>HGC486A</p></td><td><p>16-40GHz</p></td><td><p>21</p></td><td><p>17</p></td><td><p>2.5</p></td><td><p>25</p></td><td><p>9</p></td><td><p>26</p></td></tr><tr><td><p>功分器</p></td><td><p>HGC154L</p></td><td><p>　</p></td><td><p>-3.5　</p></td><td></td><td><p>　</p></td><td><p>　</p></td><td><p>26</p></td><td><p>22.5</p></td></tr></table>

<a id="_Toc3981"></a>
## 7.3 W波段MIMO接收通道设计

W频段MIMO接收通道包括24个W波段接收天线、12个2通道接收模块和供电与控制模块，采用MIMO方式负责同时接收24路天线接收的回波信号，分别进行低噪声放大，然后分别下变频到24路中频，然后经过采集处理模块AD采样，传输到实时控制模块进行数字处理信号处理。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-17W波段MIMO接收通道组成框图

### 7.3.1 W波段接收天线

毫米波线阵三维成像雷达分系统接收天线将目标回波信号至后端采集处理模块输出中频信号至后端实时控制模块进行信号处理。W波段相控阵接收天线与发射天线采用同种设计方案。

### 7.3.2 2通道接收模块

#### 7.3.2.1 主要技术指标

1. RF输入频率：93.6GHz±400MHz
2. 通道数量：24路；
3. 带宽：800MHz；
4. 接收噪声系数：≤4.5dB；
5. 最大接收增益：≥40dB;
6. 输入P1dB: ≥-18dBm；
7. 输出中频：1.4GHz\~2.2GHz；
8. 增益控制：1\~31dB; 1dB步进；
9. 输出P1dB: ≥8dBm；
10. 输出中频杂散抑制：与信号无关杂散：≤-60dBm，与信号有关杂散：≥-55dBc。

#### 7.3.2.2 方案设计

接收通道包含12个2通道接收模块，每个模块具备2路输入输出信号。2通道接收模块采用2路独立的输入输出，其中输入信号接收天线接收到的93.2-94GHz信号，分别标记为RFN1- RFN2;输出信号标记为IFO1-IFO4通过天线输出；如下图所示：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/df6aa2e48edee9e406f85a3a9b0ac01542bc12b8c1b36cf6eb43e0debd769023.png)  
图 6-17 2通道接收模块示意图

24路接收通道安装效果如图10所示：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/1d0229a9038894c136093da4249ad4135fa9bc01bb84e35f0444ac550b598491.png)  
图 6-17  24路接收通道示意图

2通道接收模块接口定义与输入输出信号设计值如下表所示。

表 6-9  2通道接收模块接口列表

<table><tr><td><p>序号</p></td><td><p>标识</p></td><td><p>定义</p></td><td><p>接口类型</p></td><td><p>说明</p></td></tr><tr><td></td><td><p>M002T4-XS01</p></td><td><p>供电与控制口</p></td><td><p>J30J-15ZKP</p></td><td><p>+24V,TTL1~TTL6</p></td></tr><tr><td><p>1</p></td><td><p>RFIN1</p></td><td><p>射频输入1</p></td><td></td><td><p>＜-18 dBm@93.2-94.0GHz</p></td></tr><tr><td><p>2</p></td><td><p>RFIN2</p></td><td><p>射频输入2</p></td><td></td><td><p>＜-18 dBm @93.2-94.0GHz</p></td></tr><tr><td><p>3</p></td><td><p>LO1</p></td><td><p>本振输入</p></td><td><p>SMA-K</p></td><td><p>＞0dBm@11.4GHz</p></td></tr><tr><td><p>4</p></td><td><p>LO2</p></td><td><p>本振输入</p></td><td><p>SMA-K</p></td><td><p>＞0dBm@21GHz</p></td></tr><tr><td><p>6</p></td><td><p>IFO1</p></td><td><p>中频输出</p></td><td><p>SMP-K</p></td><td><p>＞10dBm@9.2-10.0GHz</p></td></tr><tr><td><p>7</p></td><td><p>IFO2</p></td><td><p>中频输出</p></td><td><p>SMP-K</p></td><td><p>＞10dBm@9.2-10.0GHz</p></td></tr></table>
  
表 6-9 供电与控制口M002T4-XS01的引脚定义

<table><thead><tr><th><p>线号</p></th><th><p>名称</p></th><th><p>定义</p></th><th><p>说明</p></th></tr><tr><th><p>1</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th rowspan="4"><p>2通道全开, 连续波电流0.5A.二次稳压,产生-5V,+5V时序电.脉冲调制和近端储能.</p></th></tr><tr><th><p>2</p></th><th><p>供电输入</p></th><th><p>+24V</p></th></tr><tr><th><p>3</p></th><th><p>供电地</p></th><th><p>+24V地</p></th></tr><tr><th><p>4</p></th><th><p>供电地</p></th><th><p>+24V地</p></th></tr><tr><th><p>5</p></th><th><p>NC</p></th><th></th><th></th></tr><tr><th><p>6</p></th><th><p>TTL1</p></th><th><p>通道1触发+</p></th><th><p>双绞</p></th></tr><tr><th><p>7</p></th><th><p>TTL1地</p></th><th><p>通道1触发-</p></th><th><p>双绞</p></th></tr><tr><th><p>8</p></th><th><p>TTL2</p></th><th><p>通道2触发+</p></th><th><p>双绞</p></th></tr><tr><th><p>9</p></th><th><p>TTL2地</p></th><th><p>通道2触发-</p></th><th><p>双绞</p></th></tr><tr><th><p>10</p></th><th><p>TTL3</p></th><th><p>数控衰减4</p></th><th></th></tr><tr><th><p>11</p></th><th><p>TTL4</p></th><th><p>数控衰减8</p></th><th></th></tr><tr><th><p>12</p></th><th><p>TTL5</p></th><th><p>数控衰减16</p></th><th></th></tr><tr><th><p>13</p></th><th><p>TTL6</p></th><th><p>数控衰减32</p></th><th></th></tr><tr><th><p>14</p></th><th></th><th></th><th></th></tr><tr><th><p>15</p></th><th></th><th></th><th></th></tr></thead></table>

2通道接收模块安装方式：

1. 用M2螺钉安装到天线模块；
2. 用M3螺钉安装到整机结构骨架

#### 7.3.2.3 接收指标分析

接收射频链路预算如下表所示：其中输入信号设计为-30dBm,经过两次变频后产生1.4-2.2GHz的射频信号，经过放大后最终输出信号功率为16dB,满足指标要求P-1≥8dBm；

表 6-9接收通道射频链路预算

<table><tr><td colspan="7"><p>接收通道 </p></td><td colspan="2"><p>常温</p></td></tr><tr><td><p>功能</p></td><td><p>型号</p></td><td><p>频率GHz</p></td><td><p>增益dB</p></td><td><p>NF dB</p></td><td><p>输出P-1,dBm</p></td><td><p>输入功率,dBm</p></td><td><p>输出功率,dBm</p></td><td><p>总增益,dBm</p></td></tr><tr><td><p>波导探针</p></td><td><p>　</p></td><td><p>93.2~94</p></td><td><p>-0.5</p></td><td><p>0.5</p></td><td><p>0</p></td><td><p>-30</p></td><td><p>-30.5</p></td><td><p>-0.5</p></td></tr><tr><td><p>低噪放</p></td><td><p>TCC2108N</p></td><td><p>93.2~94</p></td><td><p>19</p></td><td><p>3.5</p></td><td><p>11</p></td><td><p>-30.5</p></td><td><p>-11.5</p></td><td><p>18.5</p></td></tr><tr><td><p>滤波器</p></td><td><p>　</p></td><td><p>93.2~94</p></td><td><p>-3</p></td><td><p>3</p></td><td><p>　</p></td><td><p>-11.5</p></td><td><p>-14.5</p></td><td><p>15.5</p></td></tr><tr><td><p>混频器</p></td><td><p>TCC2002M</p></td><td><p>　</p></td><td><p>-12</p></td><td><p>12</p></td><td><p>10</p></td><td><p>-14.5</p></td><td><p>-26.5</p></td><td><p>3.5</p></td></tr><tr><td><p>固定衰减器</p></td><td><p>MH013</p></td><td><p>　</p></td><td><p>0</p></td><td><p>0</p></td><td><p>0</p></td><td><p>-26.5</p></td><td><p>-26.5</p></td><td><p>3.5</p></td></tr><tr><td><p>滤波器</p></td><td><p>STBP9R3-1R8-K544</p></td><td><p>8.4-10.2</p></td><td><p>-2</p></td><td><p>2</p></td><td><p>0</p></td><td><p>-26.5</p></td><td><p>-28.5</p></td><td><p>1.5</p></td></tr><tr><td><p>放大器</p></td><td><p>HGC378A</p></td><td><p>7-13G</p></td><td><p>34</p></td><td><p>0.7</p></td><td><p>13</p></td><td><p>-28.5</p></td><td><p>5.5</p></td><td><p>35.5</p></td></tr><tr><td><p>数控衰减器</p></td><td><p>HGC217B</p></td><td><p>DC-20</p></td><td><p>-2.7</p></td><td><p>2.7</p></td><td><p>24</p></td><td><p>5.5</p></td><td><p>2.8</p></td><td><p>32.8</p></td></tr><tr><td><p>固定衰减器</p></td><td><p>MH013</p></td><td><p>　</p></td><td><p>-3</p></td><td><p>3</p></td><td><p>　</p></td><td><p>2.8</p></td><td><p>-0.2</p></td><td><p>29.8</p></td></tr><tr><td><p>混频器</p></td><td><p>MM1-0115H</p></td><td><p>1G-15G</p></td><td><p>-8.5</p></td><td><p>8.5</p></td><td><p>10</p></td><td><p>-0.2</p></td><td><p>-8.7</p></td><td><p>21.3</p></td></tr><tr><td><p>固定衰减器</p></td><td><p>MH013</p></td><td><p>　</p></td><td><p>-3</p></td><td><p>3</p></td><td><p>　</p></td><td><p>-8.7</p></td><td><p>-11.7</p></td><td><p>18.3</p></td></tr><tr><td><p>滤波器</p></td><td><p>HGC177-1.8C</p></td><td><p>1.3-2.3</p></td><td><p>-4</p></td><td><p>4</p></td><td><p>　</p></td><td><p>-11.7</p></td><td><p>-15.7</p></td><td><p>14.3</p></td></tr><tr><td><p>放大器</p></td><td><p>HGC301-11</p></td><td><p>0.5-4G</p></td><td><p>32</p></td><td><p>0.7</p></td><td><p>19.5</p></td><td><p>-15.7</p></td><td><p>16.3</p></td><td><p>46.3</p></td></tr><tr><td><p>连接器</p></td><td><p>SMA</p></td><td><p>1.4-2.2</p></td><td><p>-0.3</p></td><td><p>0.3</p></td><td><p>20</p></td><td><p>16.3</p></td><td><p>16</p></td><td><p>46</p></td></tr></table>

#### 7.3.2.4 关键元器件指标分析

1.低噪声放大器

接收链路第一级采用了一款W波段低噪声放大器芯片，频率范围覆 盖 92GHz\~96GHz，小信号增益典型值为 19dB，噪声系数在93.2～94GHz频段为3.5dB，是目前市面上该频段芯片能做到的最小值，由于接收链路的噪声主要由第一级低噪声放大器决定，如图12所示：经过计算整个接收链路的噪声为5.28，而纸指标要求小于4.5dB.因此当前链路设计无法满足指标要求。由于低噪声放大器芯片自身的噪声只能做到3.5dB,再加上混频器带来的单边噪声，因此噪声系数指标无法满足要求。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/1fc411fd065ab428d7841865fcb69f1dfe6a65fcb3d480173179b3c70961197d.png)  
图 6-17  低噪声放大器性能参数

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/f28f23da96fe6ff58ab94e95b5b5d87075e636d1fdfbcd1e1a6beb14163f826b.png)  
图 6-17  低噪声放大器指标测试曲线

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/9f4d0093f57400021b3062cb3db7503cbf93c4a186aad47787c5ea4c63ac908f.png)  
图 6-17噪声系数链路仿真

2 中频滤波器

接收第一次变频，频率由93.2～94GHz下变频到9.2～10GHz,如图13A所示，第一次变频主要考虑产生的2\*(RF×LO)杂散信号，因此需要采用低通滤波器抑制≥18.4GHz的信号。而本振频率基频21GHz,选用的低通滤波器在该频点有50dB的抑制度，

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e8b151897f769280597c5c66c280a0e0119adb426156a917b31b77b22cfc531.png)

如下图所示，该滤波器在≥18.4GHz，≤42GHz频段的信号的抑制度可以达到45dB以上，再配合混频器的隔离度有25dB,（详见图8混频器性能指标）因此对杂散信号的抑制度满足接收链路的要求。

图 6-17 接收一变杂散仿真

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/d754e506fa608bb046a8a4dca0998a65d1f4f104c42afa5fdeb6eeb36e9c127e.png)  
图 6-17 接收一变滤波器

3 数控衰减器

接收指标里有增益控制要求；1\~31dB; 1dB步进；本设计采用了7位数控衰减器最小步进为0.25dB,具备1dB步进增益控制精度。7位控制可实现最大31.75dB的信号衰减，满足指标要求的1～31dB增益控制的功能要求。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/15789610a27b4f46b91261796fbff573db21c46e1859d327672bffb53b438a3e.png)  
图 6-17 数控衰减器资料

### 7.3.3 供电与控制模块

供电与控制单元主要是为发射模块、接收模块、变频模块等提供电源供应和控制收发通道工作，如下表所示：XS01-XS19接口与其对应模块接口线号定义相同。

表 6-9 供电与控制模块接口定义

<table><tr><td><p>序号</p></td><td><p>标识</p></td><td><p>定义</p></td><td><p>接口类型</p></td><td><p>说明</p></td></tr><tr><td><p>1~12</p></td><td><p>XS01~XS12</p></td><td><p>接收供电与控制</p></td><td><p>J30J-15ZKP</p></td><td></td></tr><tr><td><p>13~14</p></td><td><p>XS13,XS14</p></td><td><p>发射供电与控制</p></td><td><p>J30J-15ZKP</p></td><td></td></tr><tr><td><p>15~19</p></td><td><p>XS15~XS17</p></td><td><p>频综与变频供电</p></td><td><p>J30J-37ZKP</p></td><td><p>含本振锁定指示</p></td></tr><tr><td><p>20</p></td><td><p>XS18</p></td><td><p>通讯/控制口</p></td><td><p>J30J-31ZKP</p></td><td><p>和采集处理模块通信接口</p></td></tr><tr><td><p>21</p></td><td><p>XS19</p></td><td><p>供电口</p></td><td><p>J30J-37ZKP</p></td><td><p>24V</p></td></tr></table>
  
表 6-9 供电与控制口XS22的引脚定义

<table><thead><tr><th><p>线号</p></th><th><p>名称</p></th><th><p>定义</p></th><th><p>说明</p></th></tr><tr><th><p>1~25</p></th><th><p>供电输入</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>26~50</p></th><th><p>供电输入地</p></th><th><p>+24V</p></th><th></th></tr><tr><th><p>51</p></th><th><p>NC</p></th><th></th><th><p>备用</p></th></tr></thead></table>
  
表 6-9 XS18与采集控制模块接口定义

<table><thead><tr><th><p>序号</p></th><th><p>信号类型</p></th><th><p>信号名称</p></th><th><p>电平标准</p></th><th><p>方向</p></th></tr><tr><th></th><th rowspan="2"><p>波控码生效LD</p></th><th><p>LD_P</p></th><th><p>422 3.3V</p></th><th><p>主控板——&gt;12通道移相衰减模块A</p></th></tr><tr><th></th><th><p>LD_N</p></th><th><p>422 3.3V</p></th><th></th></tr><tr><th></th><th rowspan="2"><p>发射波门out</p></th><th><p>TXEN_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>主控板——&gt;12通道移相衰减模块A</p></th></tr><tr><th></th><th><p>TXEN_N</p></th><th><p>422 3.3V</p></th></tr><tr><th></th><th rowspan="2"><p>控制串口T</p></th><th><p>TXD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>主控板——&gt;12通道移相衰减模块A</p></th></tr><tr><th></th><th><p>TXD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th></th><th rowspan="2"><p>控制串口R</p></th><th><p>RXD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>12通道移相衰减模块A——&gt;主控板</p></th></tr><tr><th></th><th><p>RXD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th></th><th><p>TTL+</p></th><th rowspan="2"><p>预留</p></th><th><p>TTL 3.3v</p></th><th rowspan="2"><p>主控板——&gt;12通道移相衰减模块A</p></th></tr><tr><th></th><th><p>TTL地</p></th><th><p>TTL 地</p></th></tr><tr><th></th><th rowspan="2"><p>波控码生效LD</p></th><th><p>LD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>主控板——&gt;12通道移相衰减模块B</p></th></tr><tr><th></th><th><p>LD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th></th><th rowspan="2"><p>发射波门out</p></th><th><p>TXEN_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>主控板——&gt;12通道移相衰减模块B</p></th></tr><tr><th></th><th><p>TXEN_N</p></th><th><p>422 3.3V</p></th></tr><tr><th></th><th rowspan="2"><p>控制串口T</p></th><th><p>TXD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>主控板——&gt;12通道移相衰减模块B </p></th></tr><tr><th></th><th><p>TXD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th></th><th rowspan="2"><p>控制串口R</p></th><th><p>RXD_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>12通道移相衰减模块B——&gt;主控板</p></th></tr><tr><th></th><th><p>RXD_N</p></th><th><p>422 3.3V</p></th></tr><tr><th></th><th><p>TTL+</p></th><th rowspan="2"><p>预留</p></th><th><p>TTL 3.3v</p></th><th rowspan="2"><p>主控板——&gt;12通道移相衰减模块B</p></th></tr><tr><th></th><th><p>TTL地</p></th><th><p>TTL 地</p></th></tr><tr><th></th><th rowspan="2"><p>接收波门out</p></th><th><p>RXEN_P</p></th><th><p>422 3.3V</p></th><th rowspan="2"><p>主控板——&gt;接收前端</p></th></tr><tr><th></th><th><p>RXEN_N</p></th><th><p>422 3.3V</p></th></tr><tr><th></th><th><p>TTL1</p></th><th><p>数控衰减4</p></th><th><p>TTL1</p></th><th><p>主控板——&gt;接收前端</p></th></tr><tr><th></th><th><p>TTL2</p></th><th><p>数控衰减8</p></th><th><p>TTL2</p></th><th><p>主控板——&gt;接收前端</p></th></tr><tr><th></th><th><p>TTL3</p></th><th><p>数控衰减16</p></th><th><p>TTL3</p></th><th><p>主控板——&gt;接收前端</p></th></tr><tr><th></th><th><p>TTL4</p></th><th><p>数控衰减32</p></th><th><p>TTL4</p></th><th><p>主控板——&gt;接收前端</p></th></tr><tr><th></th><th><p>GND</p></th><th><p>GND</p></th><th><p>GND</p></th><th></th></tr><tr><th></th><th><p>GND</p></th><th><p>GND</p></th><th><p>GND</p></th><th></th></tr><tr><th></th><th><p>GND</p></th><th><p>GND</p></th><th><p>GND</p></th><th></th></tr><tr><th></th><th><p>GND</p></th><th><p>GND</p></th><th><p>GND</p></th><th></th></tr><tr><th></th><th><p>GND</p></th><th><p>GND</p></th><th><p>GND</p></th><th></th></tr></thead></table>

## 7.4 采集模块子系统

采集模块由两块8通道采集模块组成，主要实现以下功能：

1. 基带信号的产生，16路中频信号的采集
2. 对采集信号进行预处理
3. 将预处理后的信号传输给雷达数据处理机。
4. 对信道、天线控制
5. 接收惯导信息

### 7.4.1 主要技术指标

采集处理模块技术指标

1. 中频接收与ADC：
    - 3dB带宽：800MHz
    - 接收通道：8通道
    - 中频：1.8GHz
    - 输入信号功率：-50\~0dBm
    - 采样率：2.4Gsps
    - AD平坦度小于3dB
    - ADC有效位数：9bit
    - AD动态范围：大于50dB
2. 中频发射与DAC：
    - 3dB带宽：800MHz
    - 发射通道：1通道
    - 中频：1.8GHz
    - 输出中频幅度：≥-10dBm
    - DA位数：≥12bit
    - DA平坦度3dB
    - DA有效位数10位
    - DA动态范围：≥50dB

### 7.4.2 设计方案（需要补充）

采集处理模块是雷达的数模/模数转换中心，数字信号处理和计算中心，雷达工作时序控制中心，对外接口通信中心。其主要完成的功能如下：

1. 时序产生功能：通过接收来自雷达处理机的指令，来产生系统正常工作所需的各种工作时序，如PRF、CPI时序、发射接收切换时序、波控收发转换时序等；
2. DA波形产生功能：具备根据雷达工作模式，控制DA芯片产生相应的中频模拟信号；
3. AD采集功能：负责对雷达24路中频回波进行模数转换；
4. 信号预处理功能：主要包括数字正交下变频功能、距离压缩功能；
5. 数据传输：将预处理后的数据传给雷达信号处理机。
6. 天线和信道控制功能：接收来自雷达处理机的指令，实现对信道和天线的控制，包括发射接收切换时序、接收机增益控制等；
7. 惯导数据接收：能接收来自串口的惯导数据，并将惯导数据传送给雷达信号处理机。

采集处理模块的互联关系如下图所示：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-22 采集处理模块互联关系图

采集处理模块通过J30J接插件为2通道接收模块、12通道移相衰减模块、4通道发射模块和惯导模块提供控制。

信号处理器的输入时钟由频综提供，时钟频率300M，输入到LMX2594、LTC6953时钟发生器中，产生AD9689和AD9173的参考输入时钟和FPGA的JESD204B工作所需的所有时钟。FPGA的100M系统时钟由晶振提供。

雷达信号处理机通过PCIE发送控制信号到采集处理模块，采集处理模块的FPGA接收到控制命令后，产生雷达工作所需的各种同步信号，在发射触发的控制下产生线性调频信号通过AD9173发送到微波模块，同时接收微波模块的16路回波信号通过AD9689进行模数转换，并在采样触发信号的控制下采集数据，采集到的数据进入数据处理板进行处理后通过PCIE发给PC端做后续处理分析。信号处理器硬件设计

根据采集处理模块的功能，需要选择ADDA芯片来实现波形的产生和采集，采集处理板FPGA实现雷达工作时序的产生和控制，以及对内对外各种通信控制，并且在数据处理板FPGA中实现数字信号预处理，根据信号处理器设计需求和主要功能。

本设计中采集处理模块由3块8通道采集板组成，主要实现DA发射，AD采集，回波预处理，将预处理后的数据通过PCIE传输给雷达信号处理机做后续处理，雷达工作时序产生和控制。

1472个字节；主包协议群里面有 RJ45接口 UDP TCPIP协议

主控芯片选用XILINX公司的XCKU060，实现对雷达系统的控制和ADDA芯片的控制，实现各种对外对内接口， DA发射波形产生，AD采集数据以及信号预处理，数据传输。

ADDA数模模数转换芯片选用ADI公司的AD9689和AD9173。用以对微波模块的输出中频信号进行采样和把发射波形数据送入微波模块。AD9689具有2个接收通道，最大采样率2.6Gbps,采样位数14bit。AD9173具有2个发射通道，转化率12.6Gbps。

时钟芯片选用LMX2594、LTC6953芯片，用以产生AD9689和AD9173的参考时钟和FPGA的JESD204B工作所需的所有时钟。FPGA的系统时钟由晶振直接产生。

## 7.5 实时控制模块

实时控制模块是整个雷达系统的控制中心和运算中心，其通过PCIE读写寄存器来实现对采集处理模块的控制，接收采集处理模块预处理后的数据，对其进行算法处理。

### 7.5.1 主要功能

实时控制模块是整个雷达系统的控制中心和运算中心，其主要完成的功能如下：

1. 系统控制功能：具有相应控制台以接收上位机发送的控制指令，并能监测、下发雷达指令；
2. 数据存储功能：负责对原始数据、导航信息或运算结果进行存储；

### 7.5.2 实时控制模块选型

实时控制模块需要具有非常强的并行数据处理能力，大容量的内存，大容量的固态存储，丰富的外设接口，以及简单的编程环境和较低的开发难度。为此选用NVIDA公司的Jetson AGX Thor 的GPU处理模组。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/649bbda8535c0f871e9df7b1d250f0e86020ebc18393f04d753c2ca088b53aca.jpg)  
图 6-23 Jetson AGX Thor 

具体如下特点：

1. 基于Blackwell架构，集成2560个CUDA内核、96个第五代Tensor Core及14核Arm Neoverse-V3AE CPU，其CPU运行速度较Orin提升约2.6倍
2. 提供高强力的AI 计算性能。将FP8性能推至约1000 TOPS，FP4性能更是达到2000 TOPS——在稀疏模式下更可达成2070 FP4 TFLOPS的峰值算力；
3. 丰富的外设接口。提供了丰富的 I/O 选项，包括具有 4 × 25GbE 的 QSFP 插槽、有线多 GbE RJ45 连接器、多个 USB 端口以及其他接口;
4. 内存配备 128GB LPDDR5X 统一内存，显存带宽高达 273 GB/s，能够轻松承载大型 Transformer 模型。
5. 功率可在 40W 到 130W 之间灵活配置，适应不同场景的能效需求。

根据系统前端指标，单通道采样带宽设计为400MHz，在50%占空比条件下，单通道有效采样率折算为200MS/s（每秒2亿次采样）。结合每个采样点8bit（1Byte）的位宽，单通道原始数据率为200MB/s。																						毫米波线阵三维成像雷达共配置24路并行接收通道，因此前端采集的总数据吞吐量为：200 MB/s × 24 = 4800 MB/s（约合 37.5 Gb/s）。这一量级的数据流对后端处理平台的I/O接口带宽及实时计算能力提出了极高要求。

选用NVIDIA Jetson AGX Orin作为雷达信号处理核心，其硬件接口规格完全能够覆盖37.5 Gb/s的数据接入需求。该平台配备PCIe Gen5高速总线以及1路5GbE以太网接口和QSFP28复用四路25GbE高速光口，具备远超当前数据率的物理层吞吐能力，能够确保24路通道海量雷达数据的无损、低延迟实时摄取，彻底规避了数据拥塞与丢包风险。

除了满足基础的接口带宽要求，其强大的GPU并行计算能力与高带宽内存架构能够高效支撑雷达信号处理中密集的快速傅里叶变换（FFT）、脉冲压缩、恒虚警率检测（CFAR）以及基于深度学习的目标识别等并行计算任务。为雷达海量数据的实时处理与特征提取提供了坚实的算力保障，是应对雷达信号处理复杂算法的理想选择。

<a id="_Toc30713"></a>
# 8 产线建设

<a id="_Hlk206576514"></a>
## 8.1 阵列探测器制造工艺研究

依托MEMS中心开展阵列探测器制造工艺研究。MEMS中心拥有1600㎡的净化厂房，建立了多条批量生产线，承担各类传感器以及RF MEMS器件的研制生产，拥有全套的传感器及MEMS研制所需的工艺设备、检测设备、环境试验条件设备等300余台套。

承担军品级产品的生产交付，同时承研各类军品预研项目，是国家一级保密资格单位，通过了GJB 9001B质量体系认证，拥有中国实验室国家认可委员会和国防科技工业实验室国防认可委员会认可的检测试验中心和电磁兼容实验室。

现有MEMS技术研制条件能够完全满足三维射频同轴MEMS生产及研制需求，包括各类工艺设备如离子束镀膜机、反应溅射沉积设备、光刻机、电铸机、研磨抛光机，以及检测设备如显微镜、台阶仪、测试探针台等。此外，还有针对芯片封装集成的相关键合、划片、打孔设备，如下图所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/b47fc5cf0e7cab56f91caf9b2558beb22446a4d059f70d45f862c84b4342711b.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/467b805876f8ebed9b389f65e21b5b24e766c8741e7c4e77fe49460a0d236358.jpg)

（a）磁控溅射设备          （b）光刻机

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/31bf1bb41aa4ed540eb2718ae3b7a12f245c9df17ff1028fdcb52ccff5ff53b8.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5c8d6d82e8386bb5c76486863a3b20e464860482f5faa14e11c5a169a9a6a146.jpg)

（c）研磨抛光设备      （d）化学机械抛光（CMP）

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/0b46e4f30bee0eaea9e2dc6b70bdebf03a7fb3f3ac47d9e78e167948b2454497.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/ff187f8ceef61d34547097c29c3985560a0993d4b8505c3bc965c65cbdcc8e39.jpg)

(e) 键合机                 (f) 微组装设备

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/89ee3bdb9f9fc7849fec8017cf6d77679f8113d005ca2c8d9683d917423c564f.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/2197c62be9153fc6e15395c6aa59f8ef9629d63617a674312298f36a3ec575cc.jpg)

(g) 精密自动划片机            (h) 激光打孔/划片机

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/b0c38d5121bd04d52ff1cc110817bf6003546d71dbfa75790110788acf3c24ce.jpg)  
图 2-43主要射频MEMS微系统工艺设备

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/f499cd45980fa4b014c6f2cb1eb51223310233628a33f5ecbec8ff26f4e8daaa.jpg)  
图 7-5复杂系统总装总测生产线

## 8.2 MIMO系统生产体系与检测体系

在航天长征火箭技术有限公司的现有生产体系中，完善毫米波（W波段）测试平台建设，形成如下图所示的MIMO系统生产体系与检测体系。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/7425c747bccf26dc4352c9bc03e775ed102f071b43dc9798782b799be762c2e3.png)  
图 8-3 MIMO系统生产体系与检测体系组成框图

1. 高性能计算仿真中心

航天长征火箭技术有限公司已建成高性能计算仿真中心，具有运行可靠、功能强大的计算和数据处理平台，计算仿真能力处于航天系统的领先行列，可为本项目各类数学模型建立、工程仿真提供有力支撑。

该高性能计算仿真中心具有如下特点：

1．计算机机房基础设施环境安全，已经通过国家保密办的验收；

2．配备了ANSYS、FEKO、CST、GRASP、POS、FEST3D等多学科多种类专业仿真软件，可以进行从系统级到部件级的热、力、机、电性能多学科协同仿真计算，并可满足多方面设计的需求；

3．计算集群提供128个刀片服务器计算节点，4台32核心SMP服务器，4台管理服务器，8台存储管理服务器。全部节点共提供了1760个2.4GHz的CPU处理器核心，具备超强的计算能力，理论峰值运算速度高达16.9Tflops(每秒16.9万亿次浮点运算)；

4．进程间通信能力强，点对点双向网络带宽达到线速40Gb/s，MPI层消息传递延迟小于1.6微秒；

5．基于全局共享的可扩展并行存储架构，共配置8个数据存储节点，前端接入双向40Gb/s Infiniband，后端接入4套共55TB 的企业级存储阵列，存储带宽高达64Gb/s；

6．采用集中管理、远程使用、记录统计进行统一管理。可以实现计算节点及存储资源的负载均衡、统一管理和调配；

7．实现LICENSE集中管理，提供快速的状态查询、报警、错误自动恢复等功能，避免计算任务冲突，保证LICENSE资源7×24小时可用。

2. 高性能制造中心

航天长征火箭技术有限公司拥有大型结构件精密加工车间、天线微波特种加工车间和精密结构件加工车间三个军品加工车间，共配各种主要机加设备140余台（套），其中数控设备50余台。可进行精密零、部组件的切削加工、电加工、钣金件加工及焊接加工，具备1.5万台（套）产品配套加工结构件的生产能力。

机加车间拥有HSC55 Linear精密高速五轴加工中心，DMU60 monoBLOCK五轴五联动数控加工中心等五轴数控加工设备，可满足高精度要求、具备复杂形面的U型架、仪器舱等结构件的生产加工；拥有HSC75Linear精密高速三轴加工中心，VCP600立式加工中心等三轴数控加工设备可满足方位轴、轮毂等导引头用重要结构件的设计精度要求；拥有CINCINNATI 2500/1040大型机床，可实现最大2500×1040×700mm大型结构件的精密加工；拥有GS250m全功能拟控车床，E51M数控车削中心等高精度数控车床，可实现回转体零件的高精度、高效率加工。

同时，具有较强的电加工能力，拥有瑞士GF阿奇夏米尔CUT200精密慢走丝线切割机、NHC7740B-B数控中走丝线切割机床、F0350MS高精度电火花成型加工机床等多台电加工设备，可满足异形结构件的加工要求。

在电装、总装方面，七〇四所制造中心下辖航天电子产品电装总装车间、系统集成总装车间和航天电缆网制造车间三个总装车间，一个电路板组合件精密焊装车间，一个产品工程中心。

电路板组合件精密焊装车间拥有10万级洁净间，电装设备近300台（套），可完成各类高密度印制板组合件的焊装。拥有全自动贴片机、十温区回流焊炉、X-ray检测仪、自动光学检测仪、分针监测仪、芯片成型机、全自动点胶机、全自动植球机、等离子清洗机、维修工作站、全自动网板清洗机等一系列自动化程度较高的设备仪器，具备年产单板4.6万块的生产能力。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/24c9c039596c6f5b0c54377e3fbe6cedabb2799fd8715e5883f8a1d2c0f84a2e.jpg)  
图 2-45 机加车间

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/4e981e7e679f71c19365e2200b40988a0c688ae61bd608826b10677ef80b92f8.jpg)  
图 2-46 SMT生产现场

3. MIC实验室

在微波/毫米波组件小型化研制生产条件方面，航天长征火箭技术有限公司在北京海淀永丰航天科技园专门建立了MIC实验室，实验室包含一个200多平米的万级超净间，引进了先进的MIC工艺线和MCM工艺线，拥有贴片、键合、封装设备，以及微波试验电路快速制版系统等完善的微波集成电路研制与生产的专业仪器设备，可满足批量生产需求。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/d24e1dddd556e76697e7e33c445a65ceaa3b00118e9ad7bcb9f07afc97029126.jpg)  
图 2-47 MIC实验室

4. 微波中心实验室

根据技术发展的需要，于2002年投资近3000万元人民币，建设了一个微波/毫米波实验室，并配备了多种先进的仪器设备。实验室各种仪器配套齐全，有各种矢量网络分析仪（包括脉冲矢量网络分析仪）、频谱分析仪、微波信号源和矢量信号源、信号源分析仪、功率计和功率分析仪、噪声系数测试仪、矢量信号分析仪、高速示波器等高端仪器设备，总数量达数百台套，测试频率可覆盖到110GHz。同时还拥有成熟的射频、基带导航芯片应用、测试平台。

实验室自建成以来，有效的保证了所内很多重大型号的研制，对微波产品的研制起到了良好的保障作用。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/772b75cbb28f5689c8f3e69f36d26840b3fa34b1557bfe1830cc8c728a1118d3.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/ee875ef527caa48b7a73ea5d97d00941bb8f5339fbfb774017ac46cbc1a27d67.jpg)  
图 2-48 微波中心实验室

5. 测试平台

在射频芯片的批量测试过程中，人为因素对产品指标影响很微妙，在相同的测试设备、测试方法、测试工装的条件下，减少人为影响因素的最佳途径就是建设自动化测试平台。自动化测试平台的建设，既避免了人为因素的影响，能够真实反应产品的真实指标；又节约劳动力，提高测试效率，降低成本。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/e3a4cec7cc2281dd40869eae206664c8dfaba937e6d435bd6a4139291364fa20.png)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/18e347f7b94479370b7833348e708b4ed2be6d98850798f617bef323ae2aa234.jpg)  
图 2-49 射频芯片自动化测试平台

6. 环境实验室

拥有经过认证的中国合格评定国家认可实验室（CNAS实验室），能满足各种产品环境验收试验及典型试验，能够完成高低温试验，温度循环，温湿度交变试验，冷热真空试验、检漏试验，振动、冲击、离心及模拟运输试验。还有用于“三防”试验的YQ-250气流式试验箱，四个19英寸机柜可同时进入的用于地面设备和系统的大容积高低温箱。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 2-50 环境实验室

## 8.3 质量保障体系

航天长征火箭公司多年来承担军工产品生产任务，建立了运行有效的质量管理体系，培养了一批质量意识强，具有强烈的责任心和开拓精神的工作团队，为研制出高质量、高可靠的产品奠定了良好的基础，为研制任务的顺利进行提供了充分的保障。制定了健全的项目实施质量保障体系，包括质量保障组织机构以及质量管控措施。

（1）质量保障组织机构

主管太赫兹领域副所长担任常务指挥；项目总师具体负责项目技术抓总，组织落实质量措施及计划安排；质量管理处负责组织并监督质量措施的落实，牵头可靠性预计、分析、试验等工作；科研生产部负责技术状态管理、生产外协及计划安排；工艺技术部负责工艺管理及工艺技术状态控制，组织并监督工艺过程的实施；物资与供应管理处负责元器件选用评审及采购工作；研究室负责提供质量管理所需相关技术资料；其它各部门、各类人员按所相关规定各负其责，各部门一把手对本部门工作和产品质量负全责。长征火箭公司的设备研制过程严格履行质量管理与过程控制相关文件的规定，保证设备研制过程质量可控。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/9c0197a80ec29d97e7e53981e7d9346f560651acc5971489f18e01aa90512f5f.jpg)  
图 2-51 质量保障组织架构

（2）质量管控措施

该项目将按照GJB 9001C-2017《质量管理体系要求》对产品研制全过程（设计、生产、试验、交付和服务）进行质量控制；

硬件设计按照所标准Q/Ab201.12C《设计和开发过程控制程序》、根据GJB909A对关键件和重要件进行严格的质量控制、按QJ2664对形成关键特性、重要特性的工序、检测等环节符合国、军标要求，按照所标准Q/Ab206.01A《产品检验和试验程序》，根据GJB841建立故障报告、分析和纠正措施的闭环系统，严格遵循“双五条”的归零要求，在研制、试验、使用过程中发生的质量问题按Q/QJA10《航天产品质量问题归零实施要求》管理；

项目软件开发和管理严格按照软件工程化规范进行软件开发，开发全过程严格遵循GJBZ102-97《软件可靠性安全性设计准则》、GB8566-88《计算机软件开发规范》、GB/T 12504-90《计算机软件质量保证计划规范》以及GB/T 14394-93《计算机软件可靠性和可维护性管理》等标准进行管理；

在质量监督方面，管理单位可随时派代表对产品质量保证情况进行检测和监督。

<a id="_Toc15489"></a>
# 9 指标符合性分析

<a id="_Toc26596"></a>
### 9.1.1 高程向分辨率优于1m

信号带宽的大小决定了系统的高度向分辨率。具体公式如下：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/9e6eb80c74c25133a8f9216f425b4dcb1a6921c4d4c226b8813ebfbfd97b4342.png)

式中： $c$ 为光速， $B$ 为信号带宽， $PRF>1.3*B_{d}$ 为距离分辨率。

<table><thead><tr><th><p><strong>雷达高度向分辨率（m）</strong></p></th><th><p><strong>雷达信号带宽</strong></p></th></tr></thead><tbody><tr><td><p>0.9375</p></td><td><p>160MHz</p></td></tr></tbody></table>
  
表 8-1不同距离分辨率下的雷达信号带宽

因此，设计系统发射信号带宽160MHz时，系统的分辨率是0.9375m, 可满足雷达高程向分辨率优于1m的指标要求。

<a id="_Toc13944"></a>
### 9.1.2 方位向分辨率优于1m

图像方位向分辨率取决于实际处理所采用的孔径长度。

下视情况下，方位向分辨率计算公式如下：

$$
\rho _{a}=\frac{\lambda R}{2L}=\frac{\lambda R}{2v\Delta t}
$$

式中，雷达中心频率为93.6GHz，对应的中心波长λ为3.2cm； v为沿航向的速度38.9m/s\~50m/s，R为斜距离， $\Delta t$ 为合成孔径时间。在不同的飞行速度下，为了达到方位向分辨率的要求，需要的积累时间不同。经计算可以得到各飞行速度下的方位分辨率如下表所示。

<table><tr><td><p><strong>波长(mm)</strong></p></td><td><p><strong>飞行高度R (m)</strong></p></td><td><p><strong>子孔径时间 (s)</strong></p></td><td><p><strong>沿航向的速度（m/s）</strong></p></td><td><p><strong>雷达方位分辨率(m)</strong></p></td></tr><tr><td><p>3.2</p></td><td><p>5000</p></td><td><p>0.2198</p></td><td><p>38.9</p></td><td><p>0.9375</p></td></tr><tr><td><p>3.2</p></td><td><p>5000</p></td><td><p>0.1709</p></td><td><p>50</p></td><td><p>0.9375</p></td></tr></table>
  
表 8-2毫米波线阵三维成像雷达的方位分辨率（v=38.8889m/s\~50m/s时）

由上所述，当飞行速度为38. 9m/s时，通过配置合成孔径时间0.2198s；当飞行速度为50m/s时，配置合成孔径时间0.1709s均可以达到0.9375m的分辨率。同理，当飞行速度介于两者之间时，可通过配置其他合成孔径时间达到分辨率优于1m的指标要求。

<a id="_Toc25971"></a>
### 9.1.3 毫米波测绘带宽1.2 km～1.92 km（下视）

指标符合性分析如下：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 8-1天线俯仰方向图

天线俯仰方向图如图 8-1所示，在俯仰方向采样相控阵实波束扫描的方式，成像宽度主要指图像距离向幅宽，主要受天线俯仰方向波束宽度、下视角、飞行高度等因素限制，具体幅宽公式如下：

$$
W_{g}=h[tan\left(\theta +\frac{\theta _{0.5}}{2}\right)-tan(\theta -\frac{\theta _{0.5}}{2})]
$$

<table><tr><td><p><strong>工作频率（GHz）</strong></p></td><td><p><strong>飞行高度（m）</strong></p></td><td><p><strong>波束宽度（°）</strong></p></td><td><p><strong>波束覆盖范围（km）</strong></p></td></tr><tr><td><p>93GHz（W）</p></td><td><p>5000</p></td><td><p>22°</p></td><td><p>1.94</p></td></tr></table>
  
表 8-3下视成像模式下的成像宽度

俯仰方向波束宽度 $\theta _{0.5}$ 为22度、下视角 $\theta$ 为0度、飞行高度h5000，计算得到测绘带宽为1.94km，满足指标要求。

<a id="_Toc15328"></a>
# 10 关键技术及解决途径

<a id="_Toc31164"></a>
## 10.1 MIMO布阵设计技术

<a id="_Toc28559"></a>
### 10.1.1 技术难点

在W波段，天线尺寸大于奈奎斯特定律采样间隔，为了突破物理极限，需要采用稀疏布阵的解决方案。SISO阵列成像结果中由于多径效应导致的“鬼影”现象比较严重，MIMO阵列收发天线在空间分散布置，可以有效缓解该问题。

<a id="_Toc8728"></a>
### 10.1.2 解决途径

#### 10.1.2.1 天线稀疏布阵设计方法1

天线稀疏布阵设计方法1设计抽取方法1：4抽取。

本方案采用MIMO布阵设计，发射和接收单元各24个，如图 6-1所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-1阵列天线单元位置及等效天线单元位置

图中的蓝色“”表示24个接收天线单元，位于MIMO阵列下侧，橙色“○”表示24个发射单元，分为两组分布在接收阵元的左上和右上，中间黄色“●”代表单元等效相位中心位置。接收天线单元的位置设计如表 6-1所示，发射天线单元的位置设计如表 6-2所示。

<table><tr><td colspan="8"><p>接收天线单元的位置（m）</p></td></tr><tr><td><p>0.000</p></td><td><p>0.060</p></td><td><p>0.120</p></td><td><p>0.180</p></td><td><p>0.240</p></td><td><p>0.300</p></td><td><p>0.360</p></td><td><p>0.420</p></td></tr><tr><td><p>0.480</p></td><td><p>0.540</p></td><td><p>0.600</p></td><td><p>0.660</p></td><td><p>0.720</p></td><td><p>0.780</p></td><td><p>0.840</p></td><td><p>0.900</p></td></tr><tr><td><p>0.960</p></td><td><p>1.020</p></td><td><p>1.080</p></td><td><p>1.140</p></td><td><p>1.200</p></td><td><p>1.260</p></td><td><p>1.320</p></td><td><p>1.380</p></td></tr></table>
  
表 6-1接收天线单元的位置  
表 6-2 发射天线单元的位置

<table><tr><td colspan="8"><p>发射天线单元的位置（m）</p></td></tr><tr><td><p>-0.140</p></td><td><p>-0.120</p></td><td><p>-0.100</p></td><td><p>-0.075</p></td><td><p>-0.055</p></td><td><p>-0.035</p></td><td><p>-0.010</p></td><td><p>0.010</p></td></tr><tr><td><p>0.030</p></td><td><p>0.055</p></td><td><p>0.075</p></td><td><p>0.095</p></td><td><p>1.300</p></td><td><p>1.320</p></td><td><p>1.340</p></td><td><p>1.365</p></td></tr><tr><td><p>1.385</p></td><td><p>1.405</p></td><td><p>1.430</p></td><td><p>1.450</p></td><td><p>1.470</p></td><td><p>1.495</p></td><td><p>1.515</p></td><td><p>1.535</p></td></tr></table>

发射天线布阵以三个阵元为一组，间隔是0.02m,总共四组。组与组之间的间隔是0.025m。阵列长度为1.675m。

子阵天线单元方向图如图 6-2所示，俯仰波束宽度为22.96°。阵因子方向图如图 6-3所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-2子阵天线单元方向图

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-3阵因子方向图

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-4阵列俯仰方向图

阵列俯仰方向图是单元方向图和阵列因子方向图的乘积。阵列俯仰方向图如图 6-4所示。0度指向的方向图，与第一栅瓣的能量差为61.1171dB。11度指向的方向图，与第一栅瓣的能量差为36.1650dB。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-5阵列俯仰方向图

阵列俯仰方向图如图 6-5所示。0度指向的方向图，与最强噪声的能量差为55.4740dB。11度指向的方向图，与最强噪声的能量差为46.5535dB。有效动态范围大于40dB。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-6  0度时阵列俯仰方向图的局部放大

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-7  11度时阵列俯仰方向图的局部放大

如图 6-6和图 6-7所示，0度和11度阵列天线的俯仰方向3dB天线阵列波束宽度θ分别是0.0760度，0.0775度。根据方位分辨率的计算公式：

Dx=2\*H\*tand(θ/2)

其中Dx为俯仰方向分辨率，H为飞行高度，当H为5000m时，俯仰方向分辨率为6.6323米和6.7632米。

#### 10.1.2.2 天线稀疏布阵设计方法2

天线稀疏布阵设计方法2设计抽取方法1：3抽取。

本方案采用MIMO布阵设计，发射和接收单元各24个，如图 6-8所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-8阵列天线单元位置及等效天线单元位置

图中的蓝色“\*”表示24个接收天线单元位于MIMO阵列下侧，橙色“○”表示24个发射单元，按两组分布在左上和右上，中间黄色“●”为单元等效相位中心位置。接收天线单元的位置如表 6-3所示，发射天线单元的位置如表 6-4所示。

<table><tr><td colspan="8"><p><a></a>接收天线单元的位置（m）</p></td></tr><tr><td><p>0.000</p></td><td><p>0.060</p></td><td><p>0.120</p></td><td><p>0.180</p></td><td><p>0.240</p></td><td><p>0.300</p></td><td><p>0.360</p></td><td><p>0.420</p></td></tr><tr><td><p>0.480</p></td><td><p>0.540</p></td><td><p>0.600</p></td><td><p>0.660</p></td><td><p>0.720</p></td><td><p>0.780</p></td><td><p>0.840</p></td><td><p>0.900</p></td></tr><tr><td><p>0.960</p></td><td><p>1.020</p></td><td><p>1.080</p></td><td><p>1.140</p></td><td><p>1.200</p></td><td><p>1.260</p></td><td><p>1.320</p></td><td><p>1.380</p></td></tr></table>
  
表 6-3接收天线单元的位置  
表 6-4 发射天线单元的位置

<table><tr><td colspan="8"><p>发射天线单元的位置（m）</p></td></tr><tr><td><p>-0.115</p></td><td><p>-0.100</p></td><td><p>-0.085</p></td><td><p>-0.070</p></td><td><p>-0.050</p></td><td><p>-0.035</p></td><td><p>-0.020</p></td><td><p>-0.005</p></td></tr><tr><td><p>0.015</p></td><td><p>0.030</p></td><td><p>0.045</p></td><td><p>0.060</p></td><td><p>1.325</p></td><td><p>1.340</p></td><td><p>1.355</p></td><td><p>1.370</p></td></tr><tr><td><p>1.390</p></td><td><p>1.405</p></td><td><p>1.420</p></td><td><p>1.435</p></td><td><p>1.455</p></td><td><p>1.470</p></td><td><p>1.485</p></td><td><p>1.500</p></td></tr></table>

发射天线布阵以四个阵元一组，间隔是0.015m,总共三组。组与组之间的间隔是0.02m。阵列长度为1.615m。

如图 6-9所示子阵天线单元方向图的俯仰波束宽度为22.96°。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-9子阵天线单元方向图

阵因子方向图如图 6-10所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-10阵因子方向图

阵列俯仰方向图是单元方向图和阵列因子方向图的乘积。阵列俯仰方向图如图 6-11所示。0度指向的方向图，与第一栅瓣的能量差为61.1171dB。11度指向的方向图，与第一栅瓣的能量差为36.165dB。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-11阵列俯仰方向图

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-12阵列俯仰方向图

阵列俯仰方向图如图 6-13所示。0度指向的方向图，与最强噪声的能量差为63.4238dB。11度指向的方向图，与最强噪声的能量差为51.2645dB。有效动态范围大于50dB。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-13  0度时阵列俯仰方向图的局部放大

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)  
图 6-14  11度时阵列俯仰方向图的局部放大

如图 6-13和图 6-14所示，0度和11度阵列天线的俯仰方向3dB天线阵列波束宽度θ分别是0.0764度，0.0775度。根据方位分辨率的计算公式：

Dx=2\*H\*tand(θ/2)

其中Dx为俯仰方向分辨率，H为飞行高度，当H为5000m时，俯仰方向分辨率为6.6672米和6.7632米。

#### 10.1.2.3 天线稀疏布阵设计对比

<table><tr><td></td><td><p>布阵方法1</p></td><td><p>布阵方法2</p></td></tr><tr><td><p>阵列长度（m）</p></td><td><p>1.675m</p></td><td><p>1.615m</p></td></tr><tr><td><p>0度俯仰方向角度</p></td><td><p>0.0760°</p></td><td><p>0.0764°</p></td></tr><tr><td><p>0度俯仰方向的分辨率</p></td><td><p>6.6323m</p></td><td><p>6.6672m</p></td></tr><tr><td><p>11度俯仰方向角度</p></td><td><p>0.0775°</p></td><td><p>0.0775°</p></td></tr><tr><td><p>11度俯仰方向分辨率</p></td><td><p>6.7632m</p></td><td><p>6.7632m</p></td></tr><tr><td><p>0度主瓣与第一栅瓣能量差</p></td><td><p>61.1171dB</p></td><td><p>61.1171dB</p></td></tr><tr><td><p>11度主瓣与第一栅瓣能量差</p></td><td><p>36.1650dB</p></td><td><p>36.165dB</p></td></tr><tr><td><p>0度主瓣与噪低能量差</p></td><td><p>55.4740dB</p></td><td><p>63.4238dB</p></td></tr><tr><td><p>11度主瓣与噪低能量差</p></td><td><p>46.5535dB</p></td><td><p>51.2645dB</p></td></tr></table>
  
表 6-5两个阵列的指标对比

根据两个阵列的指标对比，布阵方法2的噪底更低，布阵更均匀，分辨率在6.67m\~6.76m之间。

## 10.2 毫米波下视三维成像技术

<a id="_Toc13205"></a>
### 10.2.1 技术难点

毫米波线阵三维成像雷达系统是一种可以精确获得地面及地面目标三维信息的三维成像系统，可以全天候、全天时工作。针对三维地理实体的精确应急测绘方面的需求，急需解决传统SAR只能获取二维成像，在地形变化陡峭和环境复杂的区域，三维目标在二维图像上会产生严重混叠，导致大量目标看不清、辨不明、难以理解等问题，形成三维环境构建、目标精细化解译能力，达到三维地理实体精确测绘的效果。

<a id="_Toc453"></a>
### 10.2.2 解决途径

本系统采用下视阵列技术和下视合成孔径雷达技术相结合的体制，大大提升了高程向的分辨率，增强可靠性，可选距离、大范围、高效率持续作业，为恶劣气候条件下的山体形变及滑坡监测、地震灾害损伤评估、农林病虫害监测等提供有效手段。

<a id="_Toc3375"></a>
合成孔径(SAR)成像算法中的距离多普勒(RD, Range Doppler)算法、距离徙动(RM, Range Migration)算法、以及线频调变标(CS, Chirp Scaling)算法大都使用与单站均匀的空间采样数据，不容易处理多发多收(MIMO,  Multiple-Input Multiple-Output)阵列结构的回波数据，而来源于计算机层析(CT,  Computerized Tomography)成像技术的卷积逆投影(CBP, Convolution Back Projection)算法，不受天线阵列形式的限制，能够直接进行MIMO阵列成像。

近场MIMO阵列成像算法过程总结如下：

**Step 1**：计算成像区域V的空间坐标，并对成像区域进行N个像素点分割，某一组收发组合对单个像素点的回波可以表示为：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/e07bad1389e63ca997adeba1e3cac632fb4dbfec4c8683698fccd63c7273cbb5.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/fec82047f4d28855a26243c3fc9116f2c02d0d773afe5b66807fddf1b34cf9ac.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/dfc97e6be4d6bf32f71745b35dafac3cb3ab9e235a0504157092fdf17fd7a887.jpg)

其中 <em>K</em>为频率步进信号的空间频率，与瞬时频率<em>f</em>、电磁波在空间中的传输速度<em>c</em>之间的关系为=，，其中<em>K<sub>ωmin</sub></em>和<em>K<sub>ωmax</sub></em>分别为空间频率的最小值和最大值。

该组收发组合对目标区域内所有像素的回波可以表示为：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/72bab02530f1b639c13d7450819c9bde08da66191cf37663576e07a295cd1554.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/400976ad431b01cc77007c074efd1e58e3c1bfb5c753eeee0c044b7afd0ab8c2.jpg)

其中<em>D</em>为目标所在的区域，方位向跨度为<em>P<sub>x</sub></em>，距离向跨度为<em>P<sub>y</sub></em>，<em>r</em>为目标的位置向量，。

将像素公式的连续积分离散为对 *N*个像素点回波的求和

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/620f6d607c8d68bc22f2a1d96a2cbf66d857bb7d9c880a375e0d00dc66afb77c.jpg)

<strong>Step 2</strong>：对应每一组收发组合<em>A<sub>t</sub></em> <em>A<sub>r</sub></em>，对目标区域内任意像素点成像时均需要乘以一组滤波函数来补偿相位误差，滤波函数为<em>H<sub>0</sub></em>。补偿后目标区域的信号可以表示为，

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/6343d99aceadc0b1ce62b31218fcfb72655ce7928f7a5f132f930903ac52e99d.jpg)

**Step 3**：对上式做距离向上的积分，并沿方位向求和。假设所设计的MIMO 阵列在方位向上共有 Q 组收发组合，则第n个像素点的成像结果为，

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/960db33dbb45b4ae173a30c28b234ae7e1da08ee9ad4b89e78d8840e43b12a12.jpg)

沿方位向求和代表不同方位照射目标位置信号的合成。

**Step 4**：按照Step 3将目标区域内所有像素点依次成像，就可以得到整个目标区域的二维成像结果。算法的流程图如图 6-15所示。

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/3a11919612243db71c8fb331b6c5f1770dc61af00ba3efe8e99226f5cbff2c2a.jpg)  
图 6-15 CBP 算法流程图

# 11 工作计划

<a id="_Toc20271"></a>
## 11.1 项目周期

根据合同要求，航天长征火箭技术有限公司需要于2027年3月30日完成毫米波线阵三维成像雷达研制，并开展和无人机平台的联调联试，配合完成飞行试验。

<a id="_Toc18919"></a>
## 11.2 进度安排

<table><tr><td><p>序号</p></td><td><p>工作内容</p></td><td><p>时间</p></td><td><p>备注</p></td></tr><tr><td><p>1</p></td><td><p>完成技术方案设计并通过评审</p></td><td><p>2026/3/31</p></td><td></td></tr><tr><td><p>2</p></td><td><p>完成各子系统设计与投产</p></td><td><p>2026/4/30</p></td><td></td></tr><tr><td><p>3</p></td><td><p>完成各子系统研制</p></td><td><p>2026/9/30</p></td><td></td></tr><tr><td><p>4</p></td><td><p>完成控制软件初步编写</p></td><td><p>2026/9/30</p></td><td></td></tr><tr><td><p>5</p></td><td><p>完成数据处理算法初步编写</p></td><td><p>2026/12/31</p></td><td></td></tr><tr><td><p>6</p></td><td><p>完成毫米波线阵三维成像雷达研制</p></td><td><p>2027/3/30</p></td><td></td></tr><tr><td><p>7</p></td><td><p>配合开展与无人机飞行试验</p></td><td><p>2027/9/30</p></td><td></td></tr><tr><td><p>8</p></td><td><p>飞行试验数据处理</p></td><td><p>2027/12/31</p></td><td></td></tr><tr><td><p>9</p></td><td><p>完成毫米波线阵三维成像雷达第三方测试</p></td><td><p>2027/12/31</p></td><td></td></tr><tr><td><p>10</p></td><td><p>配合完成验收</p></td><td><p>2028/7/30</p></td><td></td></tr></table>
  
表12-1研制团队

<a id="_Toc3905"></a>
## 11.3 人员安排

<table><tr><td><p>序号</p></td><td><p>姓名</p></td><td><p>职务/职称</p></td><td><p>岗位/业务</p></td></tr><tr><td><p>1</p></td><td><p>刘昊</p></td><td><p>副所长</p></td><td><p>副总师</p></td></tr><tr><td><p>2</p></td><td><p>孙兆阳</p></td><td><p>主任</p></td><td><p>技术负责人</p></td></tr><tr><td><p>3</p></td><td><p>任百玲</p></td><td><p>研究员</p></td><td><p>总体</p></td></tr><tr><td><p>4</p></td><td><p>刘强</p></td><td><p>高级工程师</p></td><td><p>总体、控制软件</p></td></tr><tr><td><p>5</p></td><td><p>屈轩羽</p></td><td><p>助理工程师</p></td><td><p>总体、算法设计</p></td></tr><tr><td><p>6</p></td><td><p>朱明</p></td><td><p>研究员</p></td><td><p>硬件设计</p></td></tr><tr><td><p>7</p></td><td><p>赵旭</p></td><td><p>工程师</p></td><td><p>FPGA设计</p></td></tr><tr><td><p>8</p></td><td><p>周利苹</p></td><td><p>工程师</p></td><td><p>硬件设计</p></td></tr><tr><td><p>9</p></td><td><p>张学兵</p></td><td><p>助理工程师</p></td><td><p>结构设计</p></td></tr><tr><td><p>10</p></td><td><p>李佳益</p></td><td><p>工程师</p></td><td><p>结构设计</p></td></tr><tr><td><p>11</p></td><td><p>于溪</p></td><td><p>工程师</p></td><td><p>测试调试</p></td></tr><tr><td><p>12</p></td><td><p>宋凯迪</p></td><td><p>工程师</p></td><td><p>数据处理</p></td></tr></table>
  
表12-2研制团队

# 12 交付成果

<a id="_Toc19054"></a>
## 12.1 硬件成果

本项目硬件交付包括毫米波线阵三维成像雷达。具体如下表。

<table><tr><td><p>序号</p></td><td><p>工作项目</p></td><td><p>数量</p></td><td><p>备注</p></td></tr><tr><td><p>1</p></td><td><p>毫米波线阵三维成像雷达</p></td><td><p>3</p></td><td></td></tr></table>
  
表13-1硬件清单

<a id="_Toc20142"></a>
## 12.2 交付文档

设备出所时，完成全套技术文件归档，并交付用户，包括电子版和纸质装订版。本单位提供技术文件的提交形式包括纸质文件和光盘。

交付的文件清单包括：

<table><tr><td><p>序号</p></td><td><p>文档名称</p></td><td><p>备注</p></td></tr><tr><td><p>1</p></td><td><p>《毫米波线阵三维成像雷达设计方案》</p></td><td></td></tr><tr><td><p>2</p></td><td><p><a></a>《毫米波线阵三维成像雷达研制技术报告》</p></td><td></td></tr><tr><td><p>3</p></td><td><p>《毫米波雷达天线布阵技术方案》</p></td><td></td></tr><tr><td><p>4</p></td><td><p>《雷达三维成像处理技术方案》</p></td><td></td></tr></table>
  
表13-2文件清单

<a id="_Toc10918"></a>
# 13 研制风险分析

<a id="_Toc133"></a>
## 13.1 技术风险

1）本项目涉及的MIMO稀疏布阵技术、下视三维成像技术，相关技术在科学上和相关项目上已部分得到验证，总体技术风险可控；

2）技术指标难度较高，系统连接关系复杂，需充分开展地面验证试验。

<a id="_Toc5572"></a>
## 13.2 进度风险

1）节点要求紧张，研制周期短，需跨单位协调；

2）需严格控制技术状态，尽快明确载荷与平台的机械、电气接口关系，开展投产；

3）需严格按计划把控外购模块的进度周期，控制所内投产模块加工周期，保证项目的完成。

<a id="OLE_LINK1"></a>
# 附 详细指标分析

## 13.3 作用距离

第一步：距离R处的功率通量密度

各向同性天线辐射球面波，球面面积 $S=4\pi R^{2}$ ；定向天线有增益 $G_{T}$ ，所以距离R处入射到目标的功率密度：

$S_{1}=\frac{P_{av}G_{T}}{4\pi R^{2}}$                            （9-1）

第二步：目标散射总功率

目标受电磁波照射，等效截获面积σ，散射总功率：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

$P_{\sigma }=S_{1}.\sigma =\frac{P_{av}G_{T}\sigma }{4\pi R^{2}}$                    （9-2）

第三步：散射波到达接收天线处的功率密度

目标可视为二次辐射源，散射能量均匀向空间球面扩散，传播距离同样R，接收处散射功率密度：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

$S_{2}=\frac{P_{\sigma }}{4\pi R^{2}}=\frac{P_{av}G_{T}\sigma }{(4\pi R^{2})^{2}}$                   （9-3）

第四步：接收机实际收到功率

接收天线捕获功率=散射功率密度✖️接收天线有效面积 $A_{er}$ 。

接收天线有效面积为：

$A_{er}=\frac{G_{r}\lambda ^{2}}{4\pi }$                       （9-4）

接收到的功率：

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

$P_{r}=S_{2}A_{er}=\frac{P_{\sigma }}{4\pi R^{2}}A_{er}=\frac{P_{av}G_{T}\sigma }{(4\pi R^{2})^{2}}A_{er}=\frac{P_{av}G_{T}G_{r}\lambda ^{2}\sigma }{(4\pi )^{3}R^{4}}$      （9-5）

$P_{r}=KBT$ F.SNR               （9-6）

上式中K为玻尔兹曼常数 ，T为接收机等效热力学温度（室温约 290K），B为接收机匹配带宽（Hz） ，F为噪声系数（无量纲，F≥1，dB 形式FdB​=10lgF）， $SNR_{min}$ 为系统可以接收的最小信噪比。

联立（9-5）式和（9-6）式得到：

$\frac{P_{av}G_{T}G_{r}\lambda ^{2}\sigma }{(4\pi )^{3}R^{4}}=KBTF.SNR_{min}$              （9-7）

（9-7）式可以转换成（9-8）式。

$R^{4}=\frac{P_{av}G_{T}G_{r}\lambda ^{2}\sigma }{(4\pi )^{3}KBTF.SNR_{min}}$                 （9-8）

目标的RCS如下式所示：

$\sigma =dr.2*\pi *R\sigma _{0}$                  （9-9）

$\tau =\frac{1}{B}$                          （9-10）

将（9-9）式代入（9-8）式得到：

$$
R^{3}=\frac{P_{av}\tau G_{T}G_{r}\lambda ^{2}\sigma _{0}.dr}{2(4\pi )^{2}KTF.SNR_{min}}
$$

工作波长λ为0.0032m，单个发射天线的增益 $G_{T0}$ 为23dB,单个接收天线的增益 $G_{r0}$ 为23dB，考虑合成发射天线增益 $G_{T}=G_{T0}+10lg\left(12\right)=33.8dB$ ，考虑合成接收天线增益 $G_{r}=G_{r0}+10lg\left(24\right)=36.8dB$ ，单个通道的发射功率为 $P_{0}=$ 2W，峰值发射功率 $P_{T}=P_{0}*12=24W$ ，雷达的占空比DC=0.3，雷达系统的平均发射功率 $P_{av}=P_{T}*DC$ ，单个通道的 $PRF_{0}=2*V/D$ ，D为天线的直径， $D=\lambda /\theta$ ,整个系统的 $PRF$  = $PRF_{0}*24$ ；单次探测时间 $t=1/PRF$ ;发射脉冲总时间 $\tau =t*DC$ ，等效散射噪声系数为F；T为接收机等效热力学温度； $SNR_{min}$ 为信噪比；K为波尔斯曼常数； $dr为距离分辨率$ ， $\sigma _{0}$ 为单位面积RCS。

雷达的作用距离公式如下：

$$
R=\left[\frac{P_{t}\tau G_{r}G_{t}\lambda ^{2}\sigma _{0}\rho _{r}}{2(4\pi )^{2}SNRkT_{0}F_{n}L}\right]^{1/3}
$$

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

![](https://cdn-mineru.openxlab.org.cn/result/2026-08-28/9f78fd68-a1fb-4e96-8cfb-66bba6d961f1/5e383d1d45b7de4b9fa9143e4e9ea41713e055a9d72ac00614059c40393f341c.jpg)

其中：为雷达作用距离；SNR为信噪比；为雷达峰值发射功率，为雷达发射脉冲宽度， $G_{t}$ 为发射天线增益； $G_{r}$ 为接收天线增益；为波长； $\sigma _{0}$ 为目标雷达散射截面积； $\rho _{r}$ 为距离分辨率； 为玻尔兹曼常数；为环境温度；为噪声系数；为系统损耗。

**表 0-1毫米波雷达参数**

## 13.4 脉宽的设置

在下视成像中，假设目标高度的起伏 $R_{ud}$ 在1.5km以内，c为光速，因此脉宽t满足下面的公式即可满足探测目标区域的要求：

$$
t^{'}=\frac{R_{ud}}{c}=\frac{1500}{300000000}=5.0e^{-06}
$$

探测波束的斜距R为：R=H/cos(θ/2)=5000/cosd(22/2)=5093.6m。

考虑回波斜距的影响，增加 $t^{''}=$ 4.0e<sup>-06</sup>。

$t=t^{'}$ + $t^{''}$ ;

所以系统的接收脉宽为9us。

## 13.5 重频的选择

根据表9-1所示，选择设置雷达重频PRF为66K，则脉冲重复周期15.152e-06约15us，设置发射脉宽为5 us，占空比为33.3%。

当重频选择54K的时候，则脉冲重复周期18.519 us，设周期为19 us，脉宽5 us，脉冲重复周期（19+19）=38us，目标中心回波在2\*5000/300000000=33.3 us，假设探测的范围为5km±2us对应的距离，则对应的距离为起点采样时间为31 us。设置脉冲接收持续时间为9 us，所以接收的窗口时间为31 us \~40 us。