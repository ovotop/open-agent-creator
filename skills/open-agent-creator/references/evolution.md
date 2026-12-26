# agent 自我进化规范

本规范规定经验如何从日常任务的 lesson 采集、升级为 rule、经复现真实场景验证后生效、观察与回滚，以及记录格式、默认阈值与目录约定。全部规则按祈使句执行：照做，不自行变通。

归属判定、指针、指令句、软链与提交纪律沿用 `memory-spec.md`；本规范只补 evolution 记录部分，两处冲突时以 `memory-spec.md` 的既有边界为准。

## 1 归属与存储域

- 沿用 `memory-spec.md` §1 三级判定：设备级不进 evolution；项目级 / 用户级二选一。evolution 记录与其服务的经验同域。
- 项目级 evolution 目录：`<项目>/.pi/agent-memory/<agent>/evolution/`。
- 用户级 evolution 目录：`<用户目录>/.pi/agent/agent-memory/<agent>/evolution/`。
- evolution 记录随所在记忆仓入库，不加入 `.gitignore`（模板 `.gitignore` 仍恰好两行 `scratch.md`、`local/`）。
- evolution 不参与注入：`memory-inject.sh` 与 pi 原生槽只读 `MEMORY.md`。
- `evolution/` 下文件不在 `memory.sh lint` 扫描范围：规则 1（绝对路径 / `~`）只扫 `MEMORY.md` 与被 `](notes/...)` 指针引用的文件，规则 5（指令词）只扫 `MEMORY.md`，规则 7（断链）只扫 `](notes/...)` 指针，三者都不覆盖 `evolution/`；因此 rule 正文可以是祈使句、记录中可引用真实路径；但 `MEMORY.md` 里的指针摘要仍受既有规则约束（含规则 1 与规则 5），被 `](notes/...)` 指针引用的文件仍受规则 1 约束。

## 2 目录与文件

`<记忆根>` 指项目级或用户级任一记忆根（见第 1 节），其下 `evolution/` 的布局固定为：

```
<记忆根>/
  MEMORY.md
  scratch.md
  local/
  notes/
  evolution/
    config.md                  # 可选；覆盖默认阈值
    lessons/L-<日期>-<短名>.md
    rules/R-<短名>.md
    replays/V-<短名>.md
```

- `evolution/lessons/` 存 lesson 记录，文件名 `L-<日期>-<短名>.md`，示例路径 `<记忆根>/evolution/lessons/L-<日期>-<短名>.md`。
- `evolution/rules/` 存 rule 记录，文件名 `R-<短名>.md`，示例路径 `<记忆根>/evolution/rules/R-<短名>.md`。
- `evolution/replays/` 存 replay 记录，文件名 `V-<短名>.md`，示例路径 `<记忆根>/evolution/replays/V-<短名>.md`。
- `evolution/config.md` 可选，示例路径 `<记忆根>/evolution/config.md`；缺失或缺失键时用默认值。
- 所有路径示例用 `<项目>` / `<用户目录>` / `<记忆根>` 占位，不写绝对路径或以 `~` 开头的路径。

### `MEMORY.md` 里的指针

- `MEMORY.md` 只允许出现指向 `evolution/rules/` 的指针与一句话摘要，示例：`- [自我进化规则](evolution/rules/R-<短名>.md) — 一句话摘要`。
- `evolution/rules/R-*.md` 是 `MEMORY.md` 的合法指针目标：这是 `memory-spec.md` §5「展开内容放在 `notes/`」的显式例外。
- 既有 `memory.sh lint` 规则 7 只扫描 `](notes/...)` 指针，不检查 evolution 指针断链（已知边界）。
- rule 正文与指令性语句不得写进 `MEMORY.md`：`MEMORY.md` 中出现「必须」「禁止」「你应该」这类指令性语句即不合规（沿用 `memory-spec.md` §5），只留指针与不含指令性语句的摘要。

## 3 记录格式

lesson、rule、replay 统一为「YAML 风格 frontmatter + Markdown 正文」的单文件记录，frontmatter 字段一行一个 `key: value`；模板放 `templates/evolution/`。config 只有键值行。

### lesson（`templates/evolution/lesson.md`）

| 字段 | 必填 | 取值 / 说明 |
|---|---|---|
| `id` | 是 | `L-<日期>-<短名>` |
| `agent` | 是 | agent 名 |
| `scope` | 是 | `project` 或 `user`（设备级不进 evolution） |
| `kind` | 是 | `detour`（走了弯路 / 避坑指南）或 `best-practice`（最佳实践） |
| `date` | 是 | `YYYY-MM-DD` |
| `source` | 是 | 任务 / 会话 / handoff 的可定位引用 |
| `status` | 是 | `open` / `promoted` / `merged` / `dropped` |
| `related_rule` | 否 | 关联的 rule id（已升级或合并时） |
| `metrics` | 否 | `complexity`（任务复杂度：低 / 中 / 高）、`duration_min`（耗时，分钟）、`tokens`（消耗 token） |

正文三节：`## 发生了什么`、`## 弯路或最佳实践`、`## 候选规则`。

### rule（`templates/evolution/rule.md`）

| 字段 | 必填 | 取值 / 说明 |
|---|---|---|
| `id` | 是 | `R-<短名>` |
| `agent` | 是 | agent 名 |
| `scope` | 是 | `project` 或 `user` |
| `status` | 是 | `proposed` / `active` / `deprecated` / `rolled-back` |
| `source_lessons` | 是 | 来源 lesson id 列表 |
| `replay_evidence` | `active` 时必填（除非 `waiver`） | 通过的 replay 记录 id 列表 |
| `waiver` | 否 | 显式豁免理由（无 replay 时唯一合法出路） |
| `target` | 是 | 规则落点，三层之一并写明具体位置：记忆 / `notes/`、agent 正文或流程文档、脚本 / lint 硬约束 |
| `since` | 是 | 生效日期 `YYYY-MM-DD` |
| `observation` | 是 | `runs`（生效后已观察真实任务数）与 `regressions`（回归次数），初始 `runs: 0`、`regressions: 0` |

正文三节：`## 规则`（祈使句）、`## 为什么`、`## 生效与回滚`。

### replay（`templates/evolution/replay.md`）

| 字段 | 必填 | 取值 / 说明 |
|---|---|---|
| `id` | 是 | `V-<短名>` |
| `rule` | 是 | 被验证的 rule id |
| `scenario` | 是 | 被复现的真实历史任务 / 会话 / handoff 的可定位引用 |
| `date` | 是 | `YYYY-MM-DD` |
| `result` | 是 | `pass` 或 `fail` |
| `method` | 是 | `replay`（手工复现对比）或 `open-skill-ab-eval`（复用双跑评测） |
| `artifact` | 否 | 评测产物路径（如 `open-skill-ab-eval` 的 `result.json` 路径） |
| `baseline` | 是 | 改前表现 / 指标 |
| `after` | 是 | 改后表现 / 指标 |
| `metrics` | 否 | 与 lesson 同结构的 ROI 指标（`complexity` / `duration_min` / `tokens`） |

正文三节：`## 复现场景`（把做过的事再做一遍）、`## 改前改后对比`、`## 判据`。

### config（`templates/evolution/config.md`，可选）

| 键 | 默认 | 说明 |
|---|---|---|
| `promotion_min_lessons` | `2` | 同类 lesson 升级为 rule 所需的独立出现条数 |
| `observation_runs` | `3` | `active` 后默认观察的真实任务次数 |

文件缺省或键缺失时用默认值。

## 4 流程

### 4.1 lesson 采集与归并

- 来源是日常任务收尾或会话中发现的弯路 / 最佳实践；用 ROI 指标（任务复杂度、耗时、token）辅助定性。
- 写入 `evolution/lessons/`：走了弯路记 `kind: detour`（避坑指南），验证有效记 `kind: best-practice`。
- 同主题合并去重：同主题已有 lesson 时在原记录补充来源 / 指标或标 `status: merged` 并关联，不重复建条目；被 rule 引用时置 `status: promoted`。
- 草稿阶段仍可先落 `scratch.md`（遵守 `memory-spec.md` §5）；归并时再落 evolution 记录。

### 4.2 规则升级（阈值与层级）

- 默认阈值：同类 lesson ≥ `promotion_min_lessons`（默认 2）条独立出现，**或** ≥1 条 lesson + ≥1 条 `result: pass` 的 replay 强证据。可在 `evolution/config.md` 覆盖 `promotion_min_lessons` 与 `observation_runs`。
- `target` 落点三层：事实与技巧落记忆 / `notes/`；跨任务的流程 / 原则落 agent 正文或流程文档；可机械检查的硬约束落脚本 / lint（由规则目标项目决定，本规范不新增脚本）。
- 状态机：`proposed`（已立规则、未过验证门）→ `active`（满足阈值 + 复现证据或显式豁免，已落 target 并进入观察）→ `deprecated`（被新规则取代 / 过期）或 `rolled-back`（观察期回归已回滚）。
- `proposed` 不得直接生效。

### 4.3 复现真实场景验证（replay）

- 触发时机：rule 从 `proposed` 进入 `active` 前。
- 方法：把做过的事再做一遍——复现真实历史任务 / 场景，对比改前（`baseline`）与改后（`after`）：原先的弯路不再出现 / 最佳实践被复用 / ROI 不恶化。
- 证据：≥1 条 `result: pass` 的 replay 记录引用该 rule，写进 `replay_evidence`；无 replay 时必须写 `waiver` 显式理由。
- 可选复用：`method: open-skill-ab-eval` 时把双跑评测的 `result.json` 路径记入 `artifact`；轻量场景用 `method: replay` 按模板记录。不自动调模型 / 凭据，不阻塞日常会话。
- `result: fail` 时 rule 不得升级 `active`（回到 `proposed`，按新 lesson 继续积累）。

### 4.4 生效、观察与回滚

- `active` 后记录 `observation.runs`，默认观察到 `observation_runs`（默认 3）次真实任务；期间每次任务后用新 lesson 或更新 `observation` 记录实际效果。
- 出现回归（`observation.regressions` > 0，或新 lesson 证明该规则有害 / 过期）时状态置 `deprecated` 或 `rolled-back`，并回滚 `target` 改动（`git revert` 或恢复原文件），原因写回关联 lesson。

### 4.5 提交与同步边界

- rule 升级、`target` 改动、来源 lesson 与 replay 记录放同一次 commit，并入会话内提交点（不新增第三个提交点）；lesson-only 变更同样在会话内提交。
- 提交信息沿用 `mem(<agent>): <一句话>`；项目级随项目仓 commit / PR review，用户级随独立记忆仓在会话内 commit。
- `memory.sh sync` 的脏检查与 `git add` 只覆盖 `MEMORY.md` 与 `notes/*`，不自动暂存 / 提交 `evolution/` 变更；sync 前先在会话内完成 `evolution/` 提交。
- 不自动执行 `git push`（沿用 `memory-spec.md` §6）。

## 5 gate 的边界

- gate 是流程决策点，不是新工具：进入条件 = 升级阈值 + 复现证据（或显式豁免）；退出条件 = 观察期回归则降级 / 回滚并恢复 `target`。
- 不新增运行时校验脚本：`scripts/` 下不增文件，`memory.sh lint` 既有规则与 `link.sh` 行为不变；机械校验留在既有边界（commit / PR 评审或 agent 自查记录字段）。
- 不得把流程 gate 实现成填表式 lint。

## 6 与 `memory-spec.md` 的关系

- 沿用：`memory-spec.md` §1 三级判定、§5 指针与 `MEMORY.md` 禁指令性语句、§6 提交信息与推送只打印不执行、§8 软链政策。
- 扩展：§6 会话内提交点的触发集显式包含 `evolution/` 变更；§5「展开内容放在 `notes/`」对 `evolution/rules/R-*.md` 指针开显式例外。
- 已知边界（不改 `memory.sh`）：`memory.sh sync` 只覆盖 `MEMORY.md` 与 `notes/*`，不自动提交 `evolution/`；`memory.sh lint` 规则 7 只扫 `](notes/...)`，不检查 evolution 指针断链。

## 7 模板

`templates/evolution/` 交付四个模板，字段与第 3 节一一对应：

| 模板 | 落盘文件 | 说明 |
|---|---|---|
| `templates/evolution/lesson.md` | `<记忆根>/evolution/lessons/L-<日期>-<短名>.md` | lesson 记录 |
| `templates/evolution/rule.md` | `<记忆根>/evolution/rules/R-<短名>.md` | rule 记录 |
| `templates/evolution/replay.md` | `<记忆根>/evolution/replays/V-<短名>.md` | replay 记录 |
| `templates/evolution/config.md` | `<记忆根>/evolution/config.md` | 可选阈值配置 |
