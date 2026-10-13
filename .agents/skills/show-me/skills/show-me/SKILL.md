---
name: show-me
description: Help the user understand the current topic visually with concise diagrams, code-shape sketches, and focused HTML artifacts.
disable-model-invocation: true
---

Help the user understand the current topic of conversation visually. Skip the preamble and keep prose brief. Pick the smallest view that makes the key point clear.

- Show logic or an algorithm as pseudocode:

```text
on(save)
  if content is unchanged
    return cached result
  write new content
  return fresh result
```

- Show runtime control flow as a call tree:

```text
submitForm
  createSession
    persistPrompt
    launchAgent
  navigateToSession
```

- Show UI structure as a component tree, including state and module boundaries that matter:

```tsx
<SessionPage> (apps/example/src/routes/session.tsx)
  useSessionEvents()
  <SessionToolbar>
    <RunSkillButton> (packages/ui)
```

- Show file responsibility or a broad refactor as a shallow file tree:

```text
src/
├── commands/       # parses user actions
├── sessions/       # owns session state
└── transport/      # sends API requests
```

- Show component interaction, control flow, or data flow with Mermaid:

```mermaid
sequenceDiagram
    participant User
    participant UI
    participant Daemon
    User->>UI: choose command
    UI->>Daemon: send expanded prompt
    Daemon-->>UI: stream result
```

- Use `diff` when the point is what changes and the surrounding shape already exists. Match the diff shape to the topic.

For a component change:

```diff
 <SessionPage>
   useSessionEvents()
   <SessionToolbar>
+    <RunSkillButton />
   <SessionTimeline>
+    <SkillResultCard />
```

For a file-layout change:

```diff
 src/
 ├── commands/
+│   └── show-me.ts       # expands the slash command
 ├── sessions/
-└── transport.ts
+└── transport/
+    ├── client.ts
+    └── stream.ts
```

For a call-tree or call-stack change:

```diff
 submitForm
   createSession
     persistPrompt
+    expandSkillMention
     launchAgent
-  navigateToSession
+  navigateToSession
+    subscribeToEvents
```

For a state or control-flow change:

```diff
 on(save)
-  write content
+  if content is unchanged
+    return cached result
+  write new content
+  invalidate cache
```

- Show the whole block when most of it is new, when omitted context would hide ownership or order, or when the user needs a copyable target shape:

```ts
function expandSkill(command: string): string {
  const skillName = command.slice(1)
  return `use the ${skillName} skill`
}
```

- For a visual UI, layout, state comparison, or concept too dense for Mermaid, write one focused HTML file — a diagram, an infographic, or a short slide deck, whichever fits the point. Match the product's colors, type, spacing, and components; use real labels and data; support desktop and mobile. Then open it for the user:

```
Bash(open path/to/show-me-{description}.html)
```

- 需要给人口头汇报时，用翻页幻灯片形态（参考 `output/show-me/阶段进展汇报_模板.html`）而不是长文：每页固定为「kicker 页码/主题 → 科学问题式标题 → `.lead` 一句话结论 → 定义框/图表/卡片 → `.takeaway`」；配套目录、连续阅读、打印主汇报、点图放大。一页只放一张全宽图，并用逐页 `max-height` 把图压到与标题、结论同屏。
- 同一组数据要同时出「长文」与「汇报」两份 HTML 时，把 SVG 绘制与 CSV 装载抽成共享模块，两份仅各自保留版式模板与取数逻辑，避免图的数值分叉。

### guidance

- 公式用原生 MathML 时，Chrome 会把 `<mo>` 里的 `(` `)` `|` `[` `]` 当成可拉伸围栏，自动撑到整行高度（旁边有分式、`∑` 上下标时尤其夸张）。函数参数、绝对值、小组合一律写成 `<mo stretchy="false">(</mo>`；用 `U+2223`/`U+2758` 替代竖线**无效**（这些字符本身就高）。`∑` `∫` 保持默认可拉伸。
- SVG 图表里用空数组表示「不画这些刻度」时，不要写 `ticks or default_ticks`（空列表是 falsy，会静默回退成默认刻度，与行标签重叠）；用显式的 `is not None` 判断。
- 自包含 HTML 报告的内联 SVG 图，生成前先抽稀数据点（如 `thin()` 只保留可见区间 + 限幅），否则一条 20k 点曲线就能把文件撑到 MB 级。
- 产物超过十来份、散在多个目录时，做一张**可再生的阅读地图**当入口页：文件大小/时间戳/相对链接由生成器实测（`os.path.relpath` 现算，移动文件后重跑即自愈），只把「看点/时长/状态」写在数据里；同时单列一节「**别直接打开**」（别人的参考样本、含 `{{占位符}}` 的生成器模板），并附一张**勘误表**（旧产物里已过时或被更正的数值 → 以新值为准）。状态标签用「现行/历史/参考样本/生成器模板」四档，允许按状态过滤。

Place each visual next to the short text it supports. Keep only the calls, files, props, states, and boundaries needed to answer the user's current question or the options to resolve the current discussion point.

You may use one of these, you may use several, it is unlikely you will use all of them. Use your judgement and don't overwhelm the user.
