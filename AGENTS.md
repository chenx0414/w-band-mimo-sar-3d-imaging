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
