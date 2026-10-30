# 子孔径数据压缩与三维 SAR 成像

从双基地 TDM-MIMO 回波出发，研究相邻采集周期的数据压缩、压缩域匹配与三维成像之间的关系。

**阅读入口：[核心论文草稿](docs/paper.md)。** 系统建模、公式推导、仿真结果和参考文献统一在这份文档中。

| 文件 | 用途 |
|---|---|
| [docs/paper.md](docs/paper.md) | 核心稿 |
| [src/cascade_imaging.m](src/cascade_imaging.m) | MATLAB 仿真：设计规则、共享数据基线、模型误差、扩展场景与三维重建 |
| [src/public_sar_3d.m](src/public_sar_3d.m) | 公开相干数据的实际压缩与三维成像 |
| [tools/draw_overview.py](tools/draw_overview.py) | 图 1 原理总览的矢量绘图脚本；[SVG](output/overview/fig01_overview.svg)／[PDF](output/overview/fig01_overview.pdf) |
| [docs/public-data-source.md](docs/public-data-source.md) | 公开数据来源、获取方式与采集参数 |
| `output/cascade/`、`output/public-data/` | 可重生成的论文图、指标和执行记录 |
| `references/` | 原始雷达技术方案和链路预算，保留原文件及文字提取版 |

## 运行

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

2026-10-29 将旧研究路线、重复论文、阶段汇报、旧仿真入口和配套检查器从工作区移除。清理前的 **510 个文件**（含未提交及忽略文件）已逐一校验归档，完整 Git 历史另存为 bundle。

归档目录：`/Volumes/wangsr/w-band-sar-study/archive/repository-before-reset-20261029-170819/`。

- `worktree.tar.gz`：清理前工作区；恢复时解压到单独目录。
- `worktree-manifest.json`：原路径、大小与 SHA-256。
- `history.bundle`：完整 Git 历史。
- `removed-from-working-tree.json`：本次移除的 412 个文件。
- `git-status.txt`、`git-diff.patch`、`git-diff-cached.patch`：清理前版本状态。

原始技术方案和链路预算仍保留在 `references/`；旧论证的历史副本留在外置归档中。
