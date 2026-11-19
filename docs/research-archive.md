# 偏差路线归档与恢复

日期：2026-11-05。按用户要求，先完整归档，再将此前偏差路线移出当前工作区。当前研究入口为[PRD](presumming-prd.md)和[非聚焦基线](presumming-unfocused.md)。

归档目录：`/Volumes/wangsr/Archive/w-band-sar-study/archive/presumming-routes-20261105-151904`。

[归档说明与恢复方法](</Volumes/wangsr/Archive/w-band-sar-study/archive/presumming-routes-20261105-151904/README.md>) · [全部文件校验清单](</Volumes/wangsr/Archive/w-band-sar-study/archive/presumming-routes-20261105-151904/manifest.json>) · [实际移出清单](</Volumes/wangsr/Archive/w-band-sar-study/archive/presumming-routes-20261105-151904/removed-files.json>)。

## 已移出的旧路线

| 内容 | 归档中的位置 |
|---|---|
| 旧阶段推导、来源记录和 8 m／4 m 单段／额外九输出 BP 记录 | `worktree/docs/presumming-derivation.md`、`presumming-sources.md`、`presumming-results.md`、`presumming-nadir.md`、`presumming-nine.md` |
| 四个旧入口 | `worktree/src/presumming_checks.m`、`presumming_imaging.m`、`presumming_nadir.m`、`presumming_nine.m` |
| 对应图表和运行记录 | `worktree/output/presumming-stage0/`、`presumming/`、`presumming-nadir/`、`presumming-nine/` |
| 三组旧复数缓存和控制台日志 | `simulation/presumming/`、`presumming-nadir/`、`presumming-nine/` 及对应日志 |

另保存清理前科学工作区快照、原 PRD、README、AGENTS、检查器，以及已验证的 Git 历史 bundle 和未提交差异。快照共 **155 个文件**；实际移出 **48 个仓库文件及 9 个外置缓存／日志文件**。全部复制后逐项校验 SHA-256，移出前再次核对。

校验清单本身的 SHA-256：`8b839d67e89344deecade9b0e2a02bb0ccd0fe1b7588dde6b74863bd33ef453a`。

## 当前保留

当前新方向保留一份简洁 PRD、一份公式与结果记录、一个 `presumming_unfocused.m` 脚本及其输出。其算法和已运行结果没有改动。原始技术资料、既有核心稿／公开数据研究及用户的技能目录保留；历史研究不作为当前需求入口。

恢复时先复制到独立目录，避免覆盖当前基线。旧脚本中的绝对缓存路径与现归档路径的对应关系见外置归档说明。
