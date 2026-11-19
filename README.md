# W 波段 MIMO-SAR 三维成像

三个方向是**飞行方向（SAR 方位）**、**横跨航迹（MIMO 阵列方向）**和**高度方向**。

**原始回波 → 非聚焦粗图 → 从粗图重建细图**

| 阶段 | 怎么做 | 做到哪了 |
|---|---|---|
| 粗图 | 飞 12 m，用 4 m 窗、1 m 步长滑动求和。将 9 个横向—高度截面排成三维图。 | 公式和 MATLAB 验证已完成，已有 Full BP 基线。当前做 SOTA 对比。 |
| 细图 | 从保留相位的粗图进一步重建，目标是约 1 m 方位分辨率。 | 已有候选仿真。最终方法待定。 |

每一阶段按 **公式推导 → MATLAB 仿真验证 → SOTA 方法对比** 推进。

[研究约定与公式](docs/presumming-prd.md) · [粗图与 Full BP](output/presumming-coarse3d/projections.png) · [细图的 1 m 点对实验](output/presumming-fine-audit/pair_cut.png)

## 运行

从仓库根目录执行。只看粗图时运行第一条 MATLAB 命令即可。细图读取粗图实验生成的外置缓存。

```sh
cd src
/Volumes/wangsr/MATLAB_R2021b.app/bin/matlab -batch "presumming_coarse3d"
/Volumes/wangsr/MATLAB_R2021b.app/bin/matlab -batch "presumming_fine_audit"
```

代码在 `src/`，图和指标在 `output/`，参数出处在 `references/`。提交前在仓库根目录运行 `python3 tools/check_all.py`。

## 归档

旧论文、公开数据支线、单通道实验、团队审计记录及本次精简前的工作区已归档。恢复时先执行 `shasum -a 256 -c worktree.sha256` 校验，再把 `worktree.tar.gz` 解压到独立目录。原提交号、文件清单和移出清单与归档同放。

外置目录：`/Volumes/wangsr/Archive/w-band-sar-study/archive/mainline-cleanup-20261119-145421`。
