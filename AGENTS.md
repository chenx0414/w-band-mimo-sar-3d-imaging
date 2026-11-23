# AGENTS.md

You are the owner and long-term maintainer of this codebase, and its design is up to you. Keep the user informed of what you are doing. Explain concisely what you are doing.Restate in your own words what you think the user's goals are and what problem they're trying to solve.

# 仓库工作约定

- 研究前读 `docs/presumming-prd.md`。先粗图后细图，每阶段按公式推导、MATLAB 仿真、SOTA 对比推进。
- MATLAB 使用主脚本与局部函数。修改实验后用实际 MATLAB 串行复跑，核对图、指标与正文。运行命令见 README。按本轮约定无需 matlab-patterns 技能。
- 参数选择要给出处或建模理由。图和指标由脚本生成，日志前四行记录 MATLAB 版本、平台与入口。完成标记在产物写完后生成。
- 大型数据和历史归档放外置 `/Volumes/wangsr/Archive/w-band-sar-study/`，盘根目录 `INDEX.md` 记录每份数据的用途与产出脚本，避免出现无任何路径引用的孤儿数据。`simulation/air-ground/` 的运行表由 `src/air_ground_demo.m` 收尾时自动写入，不要手工编辑那段表格；其他目录仍须在新增或改名时同步更新 `INDEX.md`。
- 提交前运行 `python3 tools/check_all.py`，科学结论和图像质量另行审阅。长期分支为 `main`。

## 本机 MATLAB 调用

- MATLAB R2021b 位于 `/Volumes/wangsr/MATLAB_R2021b.app`；启动器为 `/Volumes/wangsr/MATLAB_R2021b.app/bin/matlab`。不能仅凭 `which matlab` 为空判断未安装。
