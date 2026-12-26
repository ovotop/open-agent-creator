# agent 自我进化流程：设计

> 日期：2026-12-27 ｜ 状态：待批准 ｜ change：`agent-self-evolution`
> 上游事实：`.omo/handoff/handoff-omwf-agent-memory-2026-12-26.handoff.md` §4（本机，不入库）+ 2026-12-27 会话 brainstorming
> 前置交付：C1a（记忆规范与三端矩阵）、C1b（`memory.sh` / `link.sh`）、C3（`link.sh lint` 与脚本质量门）、`agent-memory-adapters`（三端记忆注入）

## 意图与为什么

`open-agent-creator` 目前交付了记忆规范、三端渲染/注入与可移植性 lint，但**经验如何变成规则**仍没有流程：日常任务里走过的弯路、验证过的最佳实践，只停在零散记录或人的记忆里，无法积累、验证、升级为可复用的规则，也无法在规则变坏时回滚。`SKILL.md:86` 的待办 `自我进化流程（lesson → rule → eval → gate）` 是 C4 的范围。

用户 2026-12-27 给出的定义与例子：

- **mify 模型配置**：最初目标只是快捷完成配置；掌握限额机制与模型价格查询接口后，可升级为「根据剩余限额状况自动决策模型策略」；mify 规则改动后，也知道复用已有工具完成新模型配置。
- **handoff**：最初只规定了写在什么位置、如何命名；后续可升级为利用 handoff 串联历史会话、渐进式加载链接到前面会话某一点的详情；状态与管理方式也能继续迭代。
- **协调 agent**：把任务复杂度、消耗时间、消耗 token 作为调度与子 agent 效率的 ROI 指标——ROI 好记最佳实践，ROI 差记避坑指南，同类 lesson 积累到一定程度升级调度流程、原则、规则。

用户选定 **方案 A**：本次交付「通用规范 + 最小校验」，**复现真实场景验证**（把做过的事再做一遍，看是否变好）作为 eval 环节写进流程；具体项目（mify 配置 / handoff / 协调 agent）等方案定稿后各留 handoff 落地（见「后续落地」）。

## 目标

- 新增 `references/evolution.md`：定义 lesson → rule → 复现验证（replay）→ 生效门 → 观察/回滚 → 提交的完整流程、记录格式、默认阈值与目录约定。
- 新增 `templates/evolution/` 四个模板：`lesson.md`、`rule.md`、`replay.md`、`config.md`，字段与规范一一对应。
- evolution 记录放在记忆域内的 `<记忆根>/evolution/`，随记忆仓入库；写入并入会话内提交点（lesson-only 变更也随 `mem(<agent>): <一句话>` 提交），`memory.sh sync` 既有暂存/脏检查不覆盖 `evolution/`（已知边界，不在本 change 改脚本）；`MEMORY.md` 只留指针与不含指令词的摘要。
- 文档与入口同步：`SKILL.md` 勾选自我进化待办并补摘要与目录；`references/README.md` 改为列出实际交付的参考文件；`references/memory-spec.md` §4 目录树同步 `evolution/` 并指向 `evolution.md`；openspec 新增 capability `agent-evolution`（Purpose + Requirements/Scenarios 覆盖本契约 SC1–SC7）。
- 修复归档遗留的基线失败：`tests/test_ac47.sh` 的已归档 delta 路径引用与「自我进化待办未勾选」断言同步更新，使 `bash tests/run.sh` 恢复 48/48 全绿。

## 非目标

- 不新增运行时校验脚本或命令（不改 `memory.sh` / `link.sh` / `memory-inject.sh`，不在 `scripts/` 增文件）；gate 是流程决策点，不是 lint 工具。
- 不实现自动跑复现评测：不自动调模型、不需要网络或模型凭据；`open-skill-ab-eval` 只在规范里作为可选评测方法被引用。
- 不修改 agent 定义（`agents/*.md`）、不改 `templates/agent/memory-body.md` 与 `templates/agent/*`、不改 `link.sh lint` 规则集与 main spec `agent-memory` 既有 Requirement。
- 不修改 `tests/quality.sh` / `tests/coverage.sh` / `tests/mutation.sh`；不改除 `tests/test_ac47.sh` 外的既有测试断言；不新增 `tests/test_ac*.sh`（本 change 用 structural 检查脚本验证）。
- 不把流程落地到具体项目（mify 配置 / handoff / 协调 agent）：本 change 定稿后另留 handoff，不在本仓文件范围内。
- 不执行 `git push`。

## 反目标（技术上跑通也算失败）

- lesson / rule / replay 记录落进 `MEMORY.md` 注入内容，挤占 200 行 / 16KB 额度，或让 `MEMORY.md` 出现指令性语句（必须/禁止/你应该）。
- rule 未经复现验证（或显式豁免）就置为 `active` 并改动 target；或出现回归却没有回滚路径/状态。
- 规范与模板字段不一致（规范要求必填、模板缺失，或状态枚举不匹配），或示例路径写成绝对路径 / `~` 开头。
- 新增运行时脚本或改动既有脚本行为（违反「gate 是流程决策点」边界）。
- 既有 `bash tests/run.sh` 仍失败（含 `tests/test_ac47.sh`），或破坏 `link.sh` / `memory.sh` 既有行为。

## 约束（实测与观测事实，不要再推翻）

1. **既有记忆规范**（`references/memory-spec.md`）：§1 三级判定（设备级不进 `MEMORY.md`；换仓库不成立 → 项目级；否则用户级）；§3 唯一注入槽只给项目级；§4 项目根解析与目录树、命名对齐；§5 写入两段（scratch.md → 归并 `MEMORY.md`）、`MEMORY.md` 薄索引且禁止指令性语句；§8 软链政策不变。本次只在其 §4 目录树补 `evolution/` 并指向 `evolution.md`，其余章节不变。
2. **存储域**：项目级 `<项目>/.pi/agent-memory/<agent>/`（位于项目仓库内，随项目仓 commit/PR）；用户级 `<用户目录>/.pi/agent/agent-memory/<agent>/`（每个 agent 一个独立 git 工作副本）。模板 `.gitignore` 恰好两行 `scratch.md`、`local/`；evolution 记录随记忆仓入库，不加入忽略。
3. **`memory.sh lint` 既有 8 类检查与扫描范围**：规则 2 只查 `MEMORY.md` 首行 `---`；规则 3 只查 `MEMORY.md` 200 行/16KB；规则 5 只扫描 `MEMORY.md` 的指令词；规则 1（绝对路径/`~`）与规则 7（断链）只覆盖 `MEMORY.md` 与被 `](notes/...)` 指针引用的文件。`evolution/` 下文件不在其扫描范围——rule 正文可以是祈使句、记录中可引用真实路径，但 `MEMORY.md` 里的指针摘要仍受既有规则约束（不得含指令词）。另：`memory.sh sync` 的脏检查与 `git add` 只覆盖 `MEMORY.md` 与 `notes/*`（`memory.sh:373,439-444`），`evolution/` 不会被 sync 自动暂存/提交；`memory-spec.md` §6 只定义两个提交点且触发集为 `MEMORY.md`/`notes/*`。本 change 不改 `memory.sh`，须在规范里明确 `evolution/` 的提交归属与 sync 边界。
4. **`references/README.md` 现状陈旧**：仍写「当前为框架占位，待实现内容」并列出 5 个计划文件（`init-contract.md`、`portability-lint.md` 从未作为独立文件存在；`memory-spec.md`、`three-end-matrix.md` 已交付）。本 change 改写为列出实际交付的三个参考文件。
5. **测试基线现状（2026-12-27 实测）**：`bash tests/run.sh` = 47/48。`tests/test_ac47.sh:12` 的 `DELTA_SPEC` 指向已归档的 `openspec/changes/agent-memory-adapters/specs/agent-memory/spec.md`（不存在；归档副本在 `openspec/changes/archive/2026-12-26-agent-memory-adapters/specs/agent-memory/spec.md`，已确认含 `### Requirement: 三端记忆注入适配器` 与 `#### Scenario: 模板与文档同步`）；`tests/test_ac47.sh:160` 断言 `SKILL.md` 保持 `- [ ] 自我进化流程`（本 change 勾选后必然失败）。`tests/test_ac47.sh` 只引用这两个点，其它断言（`- [x] 调研...`、memory-spec §3/§8/§9 等）不受本 change 影响。`bash tests/run.sh` 使用 `tests/lib.sh` 的临时 `HOME` 隔离，运行后仓库工作区保持干净（实测 `git status --porcelain` 无新增变更）。
6. **仓库脚本与测试约定**：脚本为单文件 bash + 内嵌 python3 heredoc，零第三方依赖。structural 验证由 `openspec/changes/<change>/checks/ac<N>.sh` 逐 Scenario 断言 + `checks/run_all.sh` 聚合；检查脚本必须幂等、对仓库只读、可从仓库根直接 `bash <路径>` 运行。`verification: structural` 必须显式提供 `verification_command`。
7. **环境**：本机 bash / git / python3 可用；本 change 不需要 node、网络或真实 harness 进程。`.omwf/cfg.yaml` 为 `version: 1`；openspec CLI 可用。
8. **既有模板/规范占位符约束**（main spec `agent-memory` 的「示例路径的写法」场景）：规范或模板中的路径示例必须用占位符表达（如 `<项目>`、`<用户目录>`），不出现绝对路径或以用户目录缩写开头的路径。

## 方案

### 1. 目录与存储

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

- `<记忆根>` = 项目级 `<项目>/.pi/agent-memory/<agent>/` 或用户级 `<用户目录>/.pi/agent/agent-memory/<agent>/`；evolution 记录与其服务的经验同域（沿用 `memory-spec.md` §1 三级判定：设备级不进；项目级/用户级二选一）。
- evolution 记录随所在记忆仓入库（不被 `.gitignore` 忽略）；写入并入会话内提交点——lesson/rule/replay 或 `target` 的任一变更与同批记忆变更一起提交，提交信息 `mem(<agent>): <一句话>`；lesson-only 变更同样在会话内提交，不新增独立提交点。项目级随项目仓 commit/PR review，用户级随独立记忆仓在会话内 commit。
- **sync 边界（已知）**：`memory.sh sync` 的脏检查与 `git add` 只覆盖 `MEMORY.md` 与 `notes/*`，不自动暂存/提交 `evolution/` 变更；用户级记忆仓在 `memory.sh sync` 前应先在会话内提交 `evolution/` 变更（本 change 不改 `memory.sh`）。
- `MEMORY.md` 只允许出现指向 `evolution/rules/` 的指针与一句话摘要（示例：`- [自我进化规则](evolution/rules/R-<短名>.md) — 一句话摘要`），不得把 rule 正文或指令性语句写进 `MEMORY.md`；`evolution/rules/R-*.md` 是 `MEMORY.md` 的合法指针目标，但既有 `memory.sh lint` 规则 7 只扫描 `](notes/...)` 指针，不检查 evolution 指针断链（已知边界，本 change 不改 `memory.sh`，规范里写明）。
- `evolution/` 不参与注入（`memory-inject.sh` 与 pi 原生槽只读 `MEMORY.md`）；既有 `memory.sh lint` / `link.sh` 行为与规则不变。

### 2. 记录格式与模板

统一为「YAML 风格 frontmatter 字段 + Markdown 正文」的单文件记录，模板放 `templates/evolution/`，所有路径示例用占位符（`<项目>` / `<用户目录>` / `<记忆根>`），不写绝对路径或 `~` 开头路径。

**Lesson（`templates/evolution/lesson.md` → `lessons/L-<日期>-<短名>.md`）**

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
| `metrics` | 否 | `complexity`（任务复杂度：低/中/高）、`duration_min`（耗时，分钟）、`tokens`（消耗 token） |

正文含三节：`## 发生了什么`、`## 弯路或最佳实践`、`## 候选规则`。

**Rule（`templates/evolution/rule.md` → `rules/R-<短名>.md`）**

| 字段 | 必填 | 取值 / 说明 |
|---|---|---|
| `id` | 是 | `R-<短名>` |
| `agent` | 是 | agent 名 |
| `scope` | 是 | `project` 或 `user` |
| `status` | 是 | `proposed` / `active` / `deprecated` / `rolled-back` |
| `source_lessons` | 是 | 来源 lesson id 列表 |
| `replay_evidence` | active 时必填（除非 `waiver`） | 通过的 replay 记录 id 列表 |
| `waiver` | 否 | 显式豁免理由（无 replay 时唯一合法出路） |
| `target` | 是 | 规则落点：记忆/notes、agent 正文或流程文档、脚本/lint 硬约束（写明具体位置） |
| `since` | 是 | 生效日期 `YYYY-MM-DD` |
| `observation` | 是 | `runs`（生效后已观察真实任务数）与 `regressions`（回归次数），初始 `runs: 0`、`regressions: 0` |

正文含三节：`## 规则`（祈使句）、`## 为什么`、`## 生效与回滚`。

**Replay（`templates/evolution/replay.md` → `replays/V-<短名>.md`）**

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
| `metrics` | 否 | 与 lesson 同结构的 ROI 指标 |

正文含三节：`## 复现场景`（把做过的事再做一遍）、`## 改前改后对比`、`## 判据`。

**Config（`templates/evolution/config.md` → `evolution/config.md`，可选）**：键 `promotion_min_lessons`（默认 `2`）、`observation_runs`（默认 `3`）；缺省文件或缺失键时用默认值。

### 3. lesson 采集与归并

- **来源**：日常任务收尾或会话中发现的弯路 / 最佳实践；可用 ROI 指标（任务复杂度、耗时、token）辅助定性。
- **采集**：写入 `<记忆根>/evolution/lessons/`；走了弯路记 `kind: detour`（避坑指南），验证有效记 `kind: best-practice`。
- **归并去重**：同一主题已有 lesson 时在原记录补充来源/指标或标 `status: merged` 并关联，不重复建条目；归并后 lesson 的 `status` 保持 `open` 直到被 rule 引用（`promoted`）。
- 草稿阶段仍可先落 `scratch.md`（遵守 `memory-spec.md` §5）；归并时再落 evolution 记录。

### 4. 规则升级（阈值与层级）

- **升级阈值**：同类 lesson ≥ `promotion_min_lessons`（默认 2）条独立出现，**或** ≥1 条 lesson + ≥1 条 `result: pass` 的 replay 强证据。
- **规则层级（`target` 落点）**：事实与技巧落记忆 / `notes/`；跨任务的流程/原则落 agent 正文或流程文档；可机械检查的硬约束落脚本 / lint（由规则目标项目决定，本 change 不新增脚本）。
- **状态机**：`proposed`（已立规则、未过验证门）→ `active`（满足阈值 + 复现证据或豁免，已落 target 并进入观察）→ `deprecated`（被新规则取代 / 过期）或 `rolled-back`（观察期回归已回滚）。`proposed` 不得直接生效。
- 规则正文写进 `rules/` 与 `target` 指定位置，不得写进 `MEMORY.md`。

### 5. 复现验证（eval / replay）

- **触发**：rule 从 `proposed` 进入 `active` 前。
- **方法**：把做过的事再做一遍——复现真实历史任务/场景，对比改前（baseline）与改后（after）：原先的弯路不再出现 / 最佳实践被复用 / ROI（复杂度、耗时、token）不恶化。
- **证据**：≥1 条 `result: pass` 的 replay 记录引用该 rule，写进 `replay_evidence`；无 replay 时必须写 `waiver` 显式理由。
- **可选复用**：`method: open-skill-ab-eval` 时把双跑评测的 `result.json` 路径记入 `artifact`；轻量场景用 `method: replay` 按模板记录。不自动调模型/凭据，不阻塞日常会话。
- `result: fail` 时 rule 不得升级 `active`（回到 `proposed`，按新 lesson 继续积累）。

### 6. 生效、观察、回滚与提交

- **观察期**：`active` 后记录 `observation.runs`，默认达到 `observation_runs`（3）次真实任务；期间每次任务后用新 lesson / 更新 `observation` 记录实际效果。
- **回滚触发**：`observation.regressions` > 0，或新 lesson 证明该规则有害/过期 → 状态置 `deprecated` 或 `rolled-back`，回滚 `target` 改动（git revert 或恢复原文件），原因写回关联 lesson。
- **提交纪律**：rule 升级、`target` 改动、来源 lesson 与 replay 记录放同一次 commit（并入会话内提交点，不新增第三提交点）；提交信息沿用记忆纪律 `mem(<agent>): <一句话>`（项目级随项目仓 PR review）；`push` 永远不自动执行（沿用 `memory-spec.md` §6）；`memory.sh sync` 不自动暂存/提交 `evolution/` 变更（已知边界，sync 前先完成会话内提交）。

### 7. gate 的边界（不新增运行时校验脚本）

- gate 是**流程决策点**，不是新工具：进入条件 = 升级阈值 + 复现证据（或显式豁免）；退出条件 = 观察期回归则降级/回滚并恢复 target。
- 本 change 不新增 `scripts/` 下任何脚本，不改 `memory.sh lint` / `link.sh` 行为；机械校验留在既有边界（commit/PR 评审或 agent 自查记录字段），等真出现「无证据就升级」再考虑加检查。
- 规范明确写出该边界，避免后续把流程 gate 误实现成填表式 lint。

### 8. 文档与 spec 同步

- 新增 `references/evolution.md`：三级判定与落域、目录与文件、记录格式（三个记录 + 可选 config）、流程（采集 → 升级 → 复现 → 生效门 → 观察/回滚 → 提交）、gate 边界、与 `memory-spec.md` 的关系（指针/指令句/软链/提交纪律沿用；明写 `evolution/` 记录并入会话内提交点且 `memory.sh sync` 不自动暂存/提交 `evolution/` 的已知边界，以及 `evolution/rules/R-*.md` 作为 `MEMORY.md` 合法指针目标但不在 lint 断链扫描范围）。
- 更新 `references/memory-spec.md` §4 目录树：在 `<agent>/` 下补 `evolution/` 子目录并加一段指向 `references/evolution.md`，同时声明两条边界：(a) 会话内提交点的触发集显式包含 `evolution/` 变更（扩展 §6 触发集；`memory.sh sync` 的脏检查/暂存只覆盖 `MEMORY.md` 与 `notes/*`，不自动提交 `evolution/`）；(b) `evolution/rules/R-*.md` 是 `MEMORY.md` 的合法指针目标（§5「展开内容放在 `notes/`」的显式例外），既有 lint 规则 7 只扫描 `](notes/...)` 不检查其断链。其它章节（§3 唯一注入槽、§5 写入两段、§6 提交与冲突、§8 软链政策、§9 适配）原文不变。
- 重写 `references/README.md`：去掉「框架占位」与不存在的计划文件，列出实际交付的 `memory-spec.md`、`three-end-matrix.md`、`evolution.md`（各一句话职责）。
- 更新 `skills/open-agent-creator/SKILL.md`：`这个 skill 负责什么` 补第 6 条自我进化摘要并指向规范/模板；勾选 `- [x] 自我进化流程（lesson → rule → eval → gate）`；`目录` 树补 `references/evolution.md`、`templates/evolution/`。
- 更新 `tests/test_ac47.sh`：`DELTA_SPEC` 指向归档副本路径 `openspec/changes/archive/2026-12-26-agent-memory-adapters/specs/agent-memory/spec.md`；把 `- [ ] 自我进化流程` 断言改为 `- [x] 自我进化流程` 并同步注释。其它断言不动。
- openspec 新增 capability `agent-evolution`：propose 生成 delta `openspec/changes/agent-self-evolution/specs/agent-evolution/spec.md`（`## Purpose` ≥50 字符 + Requirements 下恰好 7 个 `#### Scenario:`，SC1–SC7 各一），archive 合并为 `openspec/specs/agent-evolution/spec.md`。

## 曾考虑的方案

- **交付形态**：B 端到端自动化（自动收集 lesson、调模型双跑、写 gate、回滚）——依赖模型/凭据/时长且不确定，跨 `open-skill-ab-eval` 仓，容易变名义闭环，落选；C 先实现 omwf 的 `skill-eval` profile——跨仓库需独立 change，推迟 C4，落选；选 **A 规范 + 最小校验**，B 的复现方法作为 eval 环节写进规范。
- **记录存储位置**：乙全部塞进 `MEMORY.md` / `notes/` 特殊条目——200 行/16KB 硬顶且被注入，规则正文多为祈使句会触发 lint 规则 5，落选；选 **甲 `<记忆根>/evolution/` 结构目录**，`MEMORY.md` 只留指针。
- **gate 形态**：`evolution.sh lint` 查记录格式/链接/eval 存在——无法判断规则对错、易变填表仪式，且本仓无证据表明必要，撤回；选**流程决策点**（进入/退出条件写进规范），不新增脚本。
- **阈值**：写死不可改——不同项目节奏不同，落选；选**默认值 + `evolution/config.md` 可覆盖**（默认 2 条 / 观察 3 次）。
- **eval 形态**：仅允许 `open-skill-ab-eval`——轻量场景成本过高，落选；选**复现记录契约 + 可选复用 `open-skill-ab-eval`**。

## 后续落地

本 change 归档后，为以下项目各留一份 handoff 应用本规范（不在本 change 文件范围）：mify 模型配置、handoff 机制、协调 / 调度 agent。handoff 内容引用 `references/evolution.md` 与模板，并给出各自的 lesson 采集入口、首批 lesson/rule 候选与复现场景建议。

## 验证方式

- `verification: structural`，命令 `bash openspec/changes/agent-self-evolution/checks/run_all.sh`（repo 根运行）。
- **SC → 检查脚本映射**：
  - `checks/ac1.sh` → SC1：目录与模板（文件存在、布局、字段、占位符、无绝对路径 / `~` 路径）。
  - `checks/ac2.sh` → SC2：lesson 采集（kind、必填字段与可选指标、scope 三级判定、归并去重、落 lessons/、`MEMORY.md` 只留指针/无指令词）。
  - `checks/ac3.sh` → SC3：规则升级（默认阈值 2/3、config 覆盖键、rule 字段与状态枚举、target 三层、proposed 不生效）。
  - `checks/ac4.sh` → SC4：复现验证（active 前 ≥1 pass replay 或 waiver、replay 字段、method/artifact、fail 不 active、复现真实任务与改前改后对比）。
  - `checks/ac5.sh` → SC5：观察/回滚/提交（默认观察 3 次、regressions 处理、状态 deprecated/rolled-back、同 commit 与 `mem(<agent>): <一句话>`、不自动 push）。
  - `checks/ac6.sh` → SC6：gate 边界与回归（`scripts/` 无新增文件、规范写明不新增运行时脚本与既有 lint 边界、执行 `bash tests/run.sh` 断言 48/48 通过）。
  - `checks/ac7.sh` → SC7：文档与入口同步（`SKILL.md` 勾选/摘要/目录、`README.md` 实际文件表、`memory-spec.md` §4 目录树与指向及其 sync 边界与 evolution 指针合法声明、delta spec `openspec/changes/agent-self-evolution/specs/agent-evolution/spec.md` 含 `## Purpose` 与恰好 7 个 `#### Scenario:`）。
- 检查脚本幂等、对仓库只读、可从仓库根直接 `bash` 执行；断言以文本包含/不包含与文件存在性为主，不依赖网络、node 或真实 harness。
- 回归：`bash tests/run.sh` 48/48（含 `tests/test_ac47.sh` 更新后的断言）；`tests/quality.sh` 不属本 change 改动范围，不新增运行脚本，其覆盖的两脚本行为不变。

## 交付物

- `skills/open-agent-creator/references/evolution.md`（新增规范）
- `skills/open-agent-creator/templates/evolution/lesson.md`、`rule.md`、`replay.md`、`config.md`（新增模板）
- `skills/open-agent-creator/references/memory-spec.md`（§4 目录树补 `evolution/` 与指向）
- `skills/open-agent-creator/references/README.md`（列出实际交付参考文件）
- `skills/open-agent-creator/SKILL.md`（自我进化摘要、待办勾选、目录树）
- `tests/test_ac47.sh`（归档路径引用与 `- [x] 自我进化流程` 断言同步）
- `openspec/changes/agent-self-evolution/specs/agent-evolution/spec.md`（propose 生成的新 capability delta；archive 合并为 `openspec/specs/agent-evolution/spec.md`）
- `openspec/changes/agent-self-evolution/checks/ac1.sh` … `checks/ac7.sh`、`checks/run_all.sh`（structural 验证脚本，由 apply 创建）

## 留给实现者的判断

- 模板 frontmatter 的具体示例值（占位符短名的写法、`metrics` 示例行是否注释掉）与正文小节措辞，只要字段名、必填项、状态/枚举取值与规范一致。
- `evolution.md` 各节的层级与编号细节（章节顺序建议按本设计 §6.1–§6.8），只要流程、阈值、字段、边界判据全部落地。
- `references/README.md` 表格列数/文案，以及 `SKILL.md` 摘要句的措辞（须指向 `references/evolution.md` 与 `templates/evolution/`）。
- 检查脚本断言的具体 grep 词与断言块划分（按 SC 逐一覆盖设计的判据即可）；`checks/run_all.sh` 的聚合顺序与失败输出措辞。
- `memory-spec.md` §4 树中 `evolution/` 的展示层级与指向句措辞（不改变既有 §3/§5/§8/§9 内容）。

## 拆分决定

single change：规范（evolution.md）、模板、文档/入口同步、新 capability spec 与 structural 检查脚本同属「自我进化流程规范 + 最小校验」一个交付单元；拆开会出现规范与模板/入口不一致的半成品。基线测试 `tests/test_ac47.sh` 的两处归档遗留同步是本 change 勾选待办与恢复回归必需的最小修复，随同一 change 提交；具体项目落地（mify / handoff / 协调 agent）不在本 change，留待归档后以 handoff 分发。
