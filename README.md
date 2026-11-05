# 滑窗非聚焦成像研究

当前从理想单站模型出发，研究同距离单元的滑窗复数求和，以及非聚焦粗图到细图的关系。

**当前研究入口：[直接预求和 PRD](docs/presumming-prd.md) → [12 m／4 m／1 m 滑动直接求和的非聚焦粗图](docs/presumming-unfocused.md)。** 同一距离单元的复数回波滑动求和，得到的 9 条距离像按块中心排列，即为沿航迹—距离非聚焦粗图；不再对这 9 个输出做 BP。书中名义方位分辨率约 2 m，输出采样间隔为 1 m，两者分开报告；与同一段 12 m 原始数据 Full BP 聚焦图对照。

此前偏差路线的推导、脚本、图表和复数缓存已移入[外置归档](docs/research-archive.md)。当前已验证粗图；后续从保留下来的复数信息重新推导细图，不把 Full BP 参考当作粗图恢复结果。未启动新论文写作。

既有研究保留在[核心论文草稿](docs/paper.md)，其仿真入口和结果不代表新方向已实现。

| 文件 | 用途 |
|---|---|
| [docs/presumming-prd.md](docs/presumming-prd.md) | 当前研究约定与下一步顺序 |
| [docs/presumming-unfocused.md](docs/presumming-unfocused.md) | 当前基线的公式、来源和验证结果 |
| [src/presumming_unfocused.m](src/presumming_unfocused.m) | 当前唯一实验入口；图和指标在 `output/presumming-unfocused/` |
| [docs/paper.md](docs/paper.md) | 既有研究核心稿，作为独立历史材料保留 |
| [src/cascade_imaging.m](src/cascade_imaging.m) | MATLAB 仿真：设计规则、共享数据基线、模型误差、扩展场景与三维重建 |
| [src/public_sar_3d.m](src/public_sar_3d.m) | 公开相干数据的实际压缩与三维成像 |
| [tools/draw_overview.py](tools/draw_overview.py) | 图 1 原理总览的矢量绘图脚本；[SVG](output/overview/fig01_overview.svg)／[PDF](output/overview/fig01_overview.pdf) |
| [docs/public-data-source.md](docs/public-data-source.md) | 公开数据来源、获取方式与采集参数 |
| `output/cascade/`、`output/public-data/` | 可重生成的论文图、指标和执行记录 |
| `references/` | 原始雷达技术方案和链路预算，保留原文件及文字提取版 |

## 运行

当前滑动直接求和非聚焦粗图实验：

```sh
cd src
matlab -batch "presumming_unfocused"
```

图和指标在 `output/presumming-unfocused/`，完整复数结果在 `/Volumes/wangsr/w-band-sar-study/simulation/presumming-unfocused/`。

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
