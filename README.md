# 滑窗非聚焦成像研究

当前研究同距离单元的滑窗复数求和。三维粗图与公开数据基线已完成；粗图到细图正在核验，尚未验收通用 1 m 三维恢复。

**当前研究入口：[直接预求和 PRD](docs/presumming-prd.md) → [12 m／4 m／1 m 滑动直接求和的非聚焦粗图](docs/presumming-unfocused.md)。** 同一距离单元的复数回波滑动求和，得到的 9 条距离像按块中心排列，即为沿航迹—距离非聚焦粗图；不再对这 9 个输出做 BP。书中名义方位分辨率约 2 m，输出采样间隔为 1 m，两者分开报告；与同一段 12 m 原始数据 Full BP 聚焦图对照。

三维扩展见[公式与仿真记录](docs/presumming-3d.md)：各收发通道分别滑窗求和，在每个窗口中心做横向—高度截面成像，再排列九个截面。Full BP 是同一批原始数据的独立对照。

公开数据分开验证两个方面：[3DRIED 室内机械扫描](docs/public-coarse3d.md)用于真实三维粗图与 Full BP 对照；[SHARAD 轨道下视原始回波](docs/public-nadir-sharad.md)用于真实近下视的沿轨—距离二维对照。它们各用自身波长、距离和孔径，不能合并宣称已经验证机载下视 MIMO 三维。该类数据的获取缺口见[公开数据核查](docs/nadir-data-search.md)。

2026-11-16 团队细图候选经[独立审计](docs/fine-team-audit.md)后完整归档，保留修正复跑的[按列方位细化实验](docs/presumming-fine-audit.md)和 [3DRIED 单切片核验](docs/public-fine-audit.md)。原候选的最优参数、通用 1 m 恢复与论文结论未获采纳。此前偏差路线见[历史归档](docs/research-archive.md)。

既有研究保留在[核心论文草稿](docs/paper.md)，其仿真入口和结果不代表新方向已实现。

| 文件 | 用途 |
|---|---|
| [docs/presumming-prd.md](docs/presumming-prd.md) | 当前研究约定与下一步顺序 |
| [docs/presumming-unfocused.md](docs/presumming-unfocused.md) | 当前基线的公式、来源和验证结果 |
| [src/presumming_unfocused.m](src/presumming_unfocused.m) | 已确认的单通道二维基线；图和指标在 `output/presumming-unfocused/` |
| [src/presumming_coarse3d.m](src/presumming_coarse3d.m) | 完整 24 发／24 收三维粗图与同网格 Full BP；含数据量与计算量 |
| [src/public_coarse3d.m](src/public_coarse3d.m) | 3DRIED 实测三维：按书中条件设窗，与同输入 Full BP 对比 |
| [src/public_nadir_sharad.m](src/public_nadir_sharad.m) | SHARAD 实测近下视二维：同距离单元滑窗复数平均与球面 BP |
| [src/presumming_fine_audit.m](src/presumming_fine_audit.m) | 细图最小核验：精确算子、有限模型反例、已知两点拟合、粗图体积逐列反演 |
| [src/public_fine_audit.m](src/public_fine_audit.m) | 3DRIED 原粗图单切片的算子一致性与反演核验 |
| [docs/paper.md](docs/paper.md) | 既有研究核心稿，作为独立历史材料保留 |
| [src/cascade_imaging.m](src/cascade_imaging.m) | MATLAB 仿真：设计规则、共享数据基线、模型误差、扩展场景与三维重建 |
| [src/public_sar_3d.m](src/public_sar_3d.m) | 公开相干数据的实际压缩与三维成像 |
| [tools/draw_overview.py](tools/draw_overview.py) | 图 1 原理总览的矢量绘图脚本；[SVG](output/overview/fig01_overview.svg)／[PDF](output/overview/fig01_overview.pdf) |
| [docs/public-data-source.md](docs/public-data-source.md) | 公开数据来源、获取方式与采集参数 |
| `output/cascade/`、`output/public-data/` | 可重生成的论文图、指标和执行记录 |
| `references/` | 原始雷达技术方案和链路预算，保留原文件及文字提取版 |

## 运行

当前三维粗图实验（理想同步阵列、12／4／1 m）：

```sh
cd src
matlab -batch "presumming_coarse3d"
```

图和指标在 `output/presumming-coarse3d/`，完整复数结果在外置 `simulation/presumming-coarse3d/`。单通道基线仍可运行 `presumming_unfocused`，其已有结果保留。

细图审计实验依赖已有外置基线缓存，进入 `src` 后串行运行 `matlab -batch "presumming_fine_audit"` 和 `matlab -batch "public_fine_audit"`。结果分别在 `output/presumming-fine-audit/` 和 `output/public-fine-audit/`；缺少缓存时先运行对应粗图基线。

当前公开数据实验，先在仓库根目录下载／核验原始数据，再进入 `src` 运行：

```sh
python3 tools/fetch_public_sar.py
python3 tools/fetch_public_nadir.py
cd src
matlab -batch "public_coarse3d"
matlab -batch "public_nadir_sharad"
```

结果分别在 `output/public-coarse3d/`、`output/public-nadir-sharad/`；复数缓存位于外置卷 `results/` 下的同名目录。SHARAD 的固定样本清单与校验值保存在 [tools/sharad-sample.json](tools/sharad-sample.json)。

以下为既有实验入口。

MATLAB R2021b 或更新版本。仿真入口：

```sh
cd src
matlab -batch "cascade_imaging"
```

公开数据的获取命令及所需容量见[数据来源说明](docs/public-data-source.md)。数据就绪后：

```sh
cd src
matlab -batch "public_sar_3d"
```

提交前检查：

```sh
python3 tools/check_all.py
```

大型数据默认放在 `/Volumes/wangsr/w-band-sar-study/`，按 `datasets/`（原始回波）、`simulation/`（仿真体）、`results/`（实测重建体）、`archive/`（历史快照）分目录存储。仓库保留可复现代码和体积较小的结果。

## 清理与恢复

2026-11-05 归档此前偏差路线，保留已确认的非聚焦基线作为重新研究起点。[本次清单与恢复说明](docs/research-archive.md)。

2026-10-29 将旧研究路线、重复论文、阶段汇报、旧仿真入口和配套检查器从工作区移除。清理前的 **510 个文件**（含未提交及忽略文件）已逐一校验归档，完整 Git 历史另存为 bundle。

归档目录：`/Volumes/wangsr/w-band-sar-study/archive/repository-before-reset-20261029-170819/`。

- `worktree.tar.gz`：清理前工作区；恢复时解压到单独目录。
- `worktree-manifest.json`：原路径、大小与 SHA-256。
- `history.bundle`：完整 Git 历史。
- `removed-from-working-tree.json`：本次移除的 412 个文件。
- `git-status.txt`、`git-diff.patch`、`git-diff-cached.patch`：清理前版本状态。

原始技术方案和链路预算仍保留在 `references/`；旧论证的历史副本留在外置归档中。
