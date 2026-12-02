# W 波段 MIMO-SAR 三维成像

三个方向是**飞行方向（SAR 方位）**、**横跨航迹（MIMO 阵列方向）**和**高度方向**。

机上按通道、频点累加复数回波，每飞 1 m 用最近 4 m 的累加结果形成一张预览截面。存档可选 4 m 重叠窗和或约 0.5 m 的独立短块和。地面程序从存档直接重建三维细图。

| 环节 | 当前实现 |
|---|---|
| 机上求和 | MATLAB 定点重放与单通道 SystemVerilog 求和核，支持连续输入、反压和尾块 |
| 逐窗预览 | 距离 FFT、跨航迹阵列成像、逐窗复数截面，可在重放过程中逐张显示 |
| 地面细图 | 读取独立通道窗和文件，按窗口内相位和窗口间相关性聚焦，目标个数未知 |
| 质量对照 | 同场景原始 Full BP、相同支持长度的 DPSS 加权粗图，以及已归档的仅粗图反演基线 |

[机地原型、格式与实测结果](docs/air-ground.md) · [三维模型与研究约定](docs/presumming-prd.md) · [相似工作与创新性](docs/related-work.md) · [成像算法思想盘点](docs/algorithm-survey.md) · [自聚焦文献精读](docs/autofocus-reading.md) · [误差的一维模型](docs/error-model.md) · [误差阶段里程碑](docs/milestone-error-phase.md) · [惯导姿态数据](docs/imu-data.md) · [零场景依赖](docs/truth-free.md) · [位姿模块手册](docs/osn-nav-500.md) · [需求对照](docs/requirements.md) · [参数 schema](docs/parameters.md) · [引入误差的框架](docs/error-framework.md) · [点对剖面](output/air-ground/profiles.png)

## 运行

从仓库根目录进入 `src`，按顺序运行。粗图缓存已在外置盘时可直接运行第二条 MATLAB 命令。独立地面解码器只需要一对同目录的 JSON 和 BIN 文件。

```sh
cd src
/Volumes/wangsr/MATLAB_R2021b.app/bin/matlab -batch "presumming_coarse3d"
/Volumes/wangsr/MATLAB_R2021b.app/bin/matlab -batch "air_ground_demo"
```

在带桌面的 MATLAB 会话中执行 `setenv('SAR_LIVE_PREVIEW','1'); air_ground_demo` 可看五点场景的逐窗预览。

从 `src` 中独立重建最新的一份五点短块产品：

```matlab
runinfo = jsondecode(fileread('../output/air-ground/metrics.json'));
file = fullfile(runinfo.external_run,'five_short.json');
[volume,x,y,h] = ground_from_sums(file);
```

用 Icarus Verilog 和 Yosys 在仓库根目录验证求和核并生成 UltraScale 综合单元表。

```sh
sh tools/verify_rtl.sh
```

每轮机地实验在外置盘 `simulation/air-ground/` 创建独立目录，保留复数成像结果、两种存档和实验报告。仓库仅发布图表、指标和日志。

运行目录的生命周期由脚本管理，无需手工干预：

- **复用**：若某目录记录的缓存哈希与几何指纹都与当前一致，就在原目录重算，不再新建。产物齐备且源码未变时直接重发布，跳过重算。
- **清理**：收尾时删除陈旧目录，默认保留最近两次加当前一次。`SAR_KEEP_RUNS` 改保留数，设 0 关闭删除。被删目录同时从盘根 `INDEX.md` 的运行表移除。
- **强制重算**：`SAR_FORCE_RERUN=1` 跳过重发布检查。

收尾时脚本自动把本次运行登记到盘根 `INDEX.md`；索引缺失或不可写时只记录 `INDEX_SKIP`，不影响已发布的实验结果。提交前运行 `python3 tools/check_all.py`。

## 归档

旧论文、公开数据支线、单通道实验、团队审计记录及本次精简前的工作区已归档。恢复时先执行 `shasum -a 256 -c worktree.sha256` 校验，再把 `worktree.tar.gz` 解压到独立目录。原提交号、文件清单和移出清单与归档同放。

外置目录：`/Volumes/wangsr/Archive/w-band-sar-study/archive/mainline-cleanup-20261119-145421`。

外置盘上其余数据（公开数据集、公开数据实验结果、支线实验、其余三份归档）的用途、产出脚本和对应仓库产物见盘根目录的 `INDEX.md`。仓库不复刻该文件：它盘点的是仓库以外的内容，跟随磁盘一起搬动。
