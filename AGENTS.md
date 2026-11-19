# 仓库工作约定

## 当前研究

- 开展当前研究前读 `docs/presumming-prd.md`；单通道基线见 `docs/presumming-unfocused.md`，三维推导与验证见 `docs/presumming-3d.md`。先推导预测，再做对应仿真。
- 三维粗图入口为 `src/presumming_coarse3d.m`，结果在 `output/presumming-coarse3d/`；保留 `src/presumming_unfocused.m` 单通道基线。同距离单元滑窗复数求和后，阵列／距离处理得到各块中心截面，再排列为三维粗图。
- 研究细图前读 `docs/fine-team-audit.md` 与 `docs/presumming-fine-audit.md`。用户已授权细图研究；团队候选原件归档，当前只采纳独立复核的受限实验。仿真入口 `src/presumming_fine_audit.m`；实测入口 `src/public_fine_audit.m`。通用 1 m 三维细图尚未验收。
- `docs/paper.md`、`src/cascade_imaging.m` 和 `src/public_sar_3d.m` 属于既有独立研究，按需参考，不定义当前研究路线。
- 编写 MATLAB 使用一个主脚本和局部函数；本轮工作按用户要求无需使用 matlab-patterns 技能。
- 原始技术资料在 `references/`；它们是输入资料，论文中的参数选择应给出明确出处或建模理由。

## 执行与交付

- 优先实际运行 MATLAB：`cd src && matlab -batch "presumming_coarse3d"`。本机安装位于外置卷 `/Volumes/wangsr/MATLAB_R2021b.app`。
- 运行记录前四行包含 `执行：MATLAB R<版本> · <平台> · src/<脚本>.m`。使用其他实现时记录实际执行环境。
- 图和统计量由脚本生成。修改算法后重新运行对应实验，并核对图、指标与正文。
- 两个细图审计入口共用外置 `simulation/fine-audit.lock` 原子目录锁；串行运行。完成标记置于图表、指标与产物哈希全部写出之后。
- 大型数据、体数据缓存和归档放在 `/Volumes/wangsr/w-band-sar-study/`；仓库保留下载工具、数据来源、参数、摘要指标和论文图。
- 提交前执行 `python3 tools/check_all.py`。检查器只检查文件、引用及运行产物完整性；科学论证和图像质量另行审阅。

## 版本与任务

- 长期分支为 `main`，工作直接提交到 `main`。确需并行改写同一文件时使用短期分支，合并后删除。
- GitHub 任务仓库为 `chenx0414/w-band-mimo-sar-3d-imaging`。任务操作见 `docs/agents/issue-tracker.md`，标签见 `docs/agents/triage-labels.md`。
- 2026-11-05 此前偏差路线已归档，恢复入口见 `docs/research-archive.md`；2026-10-29 归档见 README。需要追溯时从归档读取，当前约定以 PRD 为准。
