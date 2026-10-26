## Agent skills

### Issue tracker

Issues live as GitHub issues on `chenx0414/w-band-mimo-sar-3d-imaging`, via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

The five canonical triage roles, each label string equal to its role name (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: one `GLOSSARY.md` + `docs/adr/` at the repo root. See `docs/agents/domain.md`.

## 版本管理

- **单线**：本仓库只有一个长期分支 `main`。**每张票直接提交到 `main`**。
- **不要保留长期的集成分支**（`integration/*`）：它会在默认分支之外形成第二条真相，且反复被重建。
- **例外**：某次工作**确实**需要并行写入同一仓库时，可开短命的 `ticket/*` 或 `t<N>/*` 分支（或 worktree），**合并后立即删除**。

> 依据：spec #20 的执行期曾四次重建 `integration/spec-20`，每次都让 `main` 落后若干个提交、需要人工快进。单线是这个仓库的最小摩擦解。

## 仓库闸门

- **提交前跑** `python tools/check_all.py`（已挂 pre-commit；急用 `git commit --no-verify`）。闸门**只收机械可判的检查** —— 判断题（口径措辞、叙事一致性、图好不好看）归 `/code-review`，不进闸门。
- **冻结常量**在 `docs/constants.json`：改值必须同时改它，否则闸门会拦。
- **MATLAB 可用**：`cd src && matlab -batch "<脚本名不带 .m>"`（`matlab` 入口 `~/.local/bin/matlab` → 实装 `/Volumes/wangsr/MATLAB_R2021b.app`）。
  跑得通就优先真跑；**依赖 `/Volumes/wangsr` 保持挂载**，掉盘时退回 `tools/t*_mirror.py` 并在日志里写明。
- **执行凭据**：`#34` 起的交付运行日志，前 4 行必须有一行 `执行：<MATLAB|Octave|Python镜像|未执行|未登记> · <平台> · <脚本>`。
  MATLAB 跑的就写 `执行：MATLAB R<版本> · macOS · src/<脚本>.m`；只能用镜像时写 `执行：Python镜像 …（对应 .m 未在本机跑）`。
  闸门**只验「说清楚了」，不验「跑没跑」**：MATLAB 在挂载卷上，把「跑没跑」做成红会假阳性，而假阳性会被绕过。
- 每次「已修 / 已改」的声称，**紧跟一次带输出的命令**。
- **跨票引用数值**必须带口径三元组（段长 / 单边或峰峰 / PRF 或率），倍数还要分别写分子分母的口径 ——
  见 `docs/adr/0009` §6。判定归 `/code-review` 的 Standards 轴（看到 `N×` 就回问三元组），不进闸门。

## 导航

| 想找什么 | 去哪 |
|---|---|
| 决策与判据（唯一权威） | `docs/adr/` + `GLOSSARY.md` |
| 当前执行线（组会 2026-10-20 后） | GitHub issue #29 + `docs/adr/0008` / `0009` |
| 实跑读数与原型说明 | `output/simulation_output_matlab_v4/*.md` |
| 论文（口径页 / 终稿 / 通稿核对） | `output/论文/`，入口 `README.md` |
| HTML 产物的观看顺序 | `output/show-me/阅读地图.html` |
| 任务与票 | GitHub issues（`gh issue list`） |
