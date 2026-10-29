# 仓库工作约定

## 当前研究

- 科学内容集中在 `docs/paper.md`：系统模型、推导、实验和参考文献在同一篇稿件中维护。
- 仿真入口为 `src/cascade_imaging.m`；公开数据成像入口为 `src/public_sar_3d.m`。参数与实验读数分别以脚本及其生成的 `output/` 文件为准。
- 编写 MATLAB 使用一个主脚本和局部函数；本轮工作按用户要求无需使用 matlab-patterns 技能。
- 原始技术资料在 `references/`；它们是输入资料，论文中的参数选择应给出明确出处或建模理由。

## 执行与交付

- 优先实际运行 MATLAB：`cd src && matlab -batch "cascade_imaging"`。本机安装位于外置卷 `/Volumes/wangsr/MATLAB_R2021b.app`。
- 运行记录前四行包含 `执行：MATLAB R<版本> · <平台> · src/<脚本>.m`。使用其他实现时记录实际执行环境。
- 图和统计量由脚本生成。修改算法后重新运行对应实验，并核对图、指标与正文。
- 大型数据、体数据缓存和归档放在 `/Volumes/wangsr/w-band-sar-study/`；仓库保留下载工具、数据来源、参数、摘要指标和论文图。
- 提交前执行 `python3 tools/check_all.py`。检查器只检查文件、引用及运行产物完整性；科学论证和图像质量另行审阅。

## 版本与任务

- 长期分支为 `main`，工作直接提交到 `main`。确需并行改写同一文件时使用短期分支，合并后删除。
- GitHub 任务仓库为 `chenx0414/w-band-mimo-sar-3d-imaging`。任务操作见 `docs/agents/issue-tracker.md`，标签见 `docs/agents/triage-labels.md`。
- 2026-10-29 清理前的工作区和完整 Git 历史已归档到外置卷；恢复入口见 README。当前科学说明以核心稿为准。
