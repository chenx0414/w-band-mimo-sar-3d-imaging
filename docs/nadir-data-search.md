# 公开下视原始回波：核查记录

核查日期：2026-11-09。用途是同一输入的滑窗非聚焦粗图与 Full BP 对照；单通道二维结果不能替代机载多通道三维验证。

| 候选 | 实际可获得内容 | 本轮判断 |
|---|---|---|
| [NASA PDS / SHARAD EDR](https://pds-geosciences.wustl.edu/missions/mro/sharad.htm) | 火星轨道下视雷达的原始电压、逐记录接收时窗、三维轨迹、温度及标定 chirp，直接下载 | 已完成[二维实测处理](public-nadir-sharad.md)。单天线；已有星上预求和，不是地球机载阵列数据 |
| [INGV / UNISA AI4DITE](https://zenodo.org/records/18769571) | DJI M600 Pro 约 1 m 离地的 20–140 MHz GPR；3 个场地 SEG-Y 原始有符号波形及测线地理文件 | 3 个压缩包已下载并核对官方 MD5。轨迹及物理时间元数据仍不够，暂不用于定量 BP |
| [CReSIS / Open Polar Radar](https://data.cresis.ku.edu/) | 真正机载极地下视系统；公开目录主要为 L1B 回波强度图等产品，官网说明 raw 需按季节／航线申请 | 更接近机载相干阵列需求，但尚未获得可直接重建的多通道原始样本。未发送申请邮件 |
| [IMEC：3D Radar Imaging from the UAV Nadir](https://arxiv.org/html/2609.04848v1) | 60 GHz、3 Tx × 4 Rx、DJI M300 向下安装的真实实验；论文及演示材料公开 | 几何最接近，但核查论文和机构页面未找到原始数据下载地址，不能把论文点云当原始回波 |

## 已取得的数据

缓存根目录为 `/Volumes/wangsr/w-band-sar-study/datasets/nadir-search/`。

SHARAD 必要样本的复现下载命令：仓库根目录执行 `python3 tools/fetch_public_nadir.py`；文件清单及 SHA256 见 `tools/sharad-sample.json`。

**SHARAD**：选取 [E_0168901_002_SS19_700_A](https://pds-geosciences.wustl.edu/mro/mro-m-sharad-3-edr-v1/mrosh_0001/data/edr01xxx/edr0168901/e_0168901_002_ss19_700_a.lbl)。science 为 17,230,086 B，aux 为 1,215,117 B；均核验为 4551 条记录。每条 science 是 186 B 头加 3600 个有符号 int8 电压样点。该条目明确为四脉冲星上求和、静态量化、无启用相位补偿；接收时窗及轨迹可解码。物理参数和相位约定另见实测记录。文件、字节数及 SHA256 在外置 `sharad/inspection.json`。这些是下载原始回波，不是 PDS 已聚焦 RDR 或三维 radargram 产品。

**AI4DITE**：Site_1/2/3 压缩包共 21,169,847 B，官方 MD5 依次为 `1ef2eb017193b252d2888ac4985b34ab`、`b38b4962a361ea2deb32ee1eb65d45ab`、`8ce0bed6e48457790b2c746b5d196f03`，均一致。自行解码发现 UAV 分别有 6、2、3 条测线；全部为 SEG-Y format 2 的 int32 有符号采样。Site_2 两条线分别是 702×494 和 668×494。所有 SEG-Y 时间间隔头值为 293，文本头为空；公开文件没有明确时间单位、零时刻及传播速度，不能擅自解释为 293 ps。各 KMZ 高度均为零且贴地显示；Site_1 投影文件只定义 WGS84 平面坐标。文件清单和核查结果在外置 `ai4dite/inventory.json`。

[作者读取代码](https://github.com/dgragnaniello/AI4DITE_GPR_data/blob/main/paired_GPR_dataset.py)将测线平面坐标插值到波形条数，并未提供可直接用于相干三维 BP 的逐采样天线高度、姿态或跨通道相位标定。因此，这批数据可用于真实波形／B-scan 检查；当前不足以完成有物理标尺的三维粗图与 BP 验证。不能将其参数替换为 W 波段 12 m／4 m／1 m。

## 当前可交付边界

2026-11-10 已完成 SHARAD 真实近下视**沿轨—距离二维**对照；另有 [3DRIED 室内机械扫描三维补充](public-coarse3d.md)。机载下视多通道三维 raw、轨迹和标定同时齐全的数据缺口仍保留，两类已有实测不能合并替代该验证。
