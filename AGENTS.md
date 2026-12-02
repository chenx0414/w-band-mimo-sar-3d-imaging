# AGENTS.md

You are the owner and long-term maintainer of this codebase, and its design is up to you. Keep the user informed of what you are doing. Explain concisely what you are doing.Restate in your own words what you think the user's goals are and what problem they're trying to solve.

# 零场景依赖

这是硬约束，不是偏好。算法只允许依赖两类信息：

1. **回波数据本身**
2. **平台自身的测量**：位置、姿态、高度

**不允许依赖场景真值。** 惯导、GNSS、气压高度计属于第 2 类，它们装在飞机上，飞一圈就有，不需要预先知道地上有什么。目标真值不属于任何一类。

三类真值用法必须分清，代码里不要混：

| 类别 | 用途 | 是否允许 |
|---|---|---|
| `scene` | 造回波、定义被成像的世界 | ✅ 必需 |
| `score` | 事后判对错、算误差 | ✅ 必需 |
| `input` | 喂给估计器或校正器 | ❌ **债务** |

把真值交给估计器的「校正后」结果不是闭环，是自证。`tools/check_truth.py` 对 `src/*.m` 做计数棘轮：允许数只能降不能升。当前 `input` 类债务为 5 处，列在 `docs/truth-free.md`。

# 仓库工作约定

- 研究前读 `docs/presumming-prd.md`。先粗图后细图，每阶段按公式推导、MATLAB 仿真、SOTA 对比推进。
- MATLAB 使用主脚本与局部函数。修改实验后用实际 MATLAB 串行复跑，核对图、指标与正文。运行命令见 README。按本轮约定无需 matlab-patterns 技能。
- 参数选择要给出处或建模理由。图和指标由脚本生成，日志前四行记录 MATLAB 版本、平台与入口。完成标记在产物写完后生成。
- 大型数据和历史归档放外置 `/Volumes/wangsr/Archive/w-band-sar-study/`，盘根目录 `INDEX.md` 记录每份数据的用途与产出脚本，避免出现无任何路径引用的孤儿数据。`simulation/air-ground/` 的运行表由 `src/air_ground_demo.m` 收尾时自动写入，不要手工编辑那段表格；其他目录仍须在新增或改名时同步更新 `INDEX.md`。
- 每个数字先落进 `docs/parameters.md` 的 schema（三类 × 两种），再进脚本。第一类装「设计是什么样的」，第二类装「现实偏离了多少」，第三类是指标。假设被真值替换时改种，并追查依赖它的指标。
- 提交前运行 `python3 tools/check_all.py`，科学结论和图像质量另行审阅。长期分支为 `main`。

## 本机 MATLAB 调用

- MATLAB R2021b 位于 `/Volumes/wangsr/MATLAB_R2021b.app`；启动器为 `/Volumes/wangsr/MATLAB_R2021b.app/bin/matlab`。不能仅凭 `which matlab` 为空判断未安装。
