# agent-evolution Specification

## Purpose
定义 agent 自我进化流程：从日常任务采集 lesson（弯路 / 最佳实践与 ROI 指标）、按阈值升级为规则、用复现真实场景验证、生效后观察与回滚，使 agent 的流程与规则可追溯、可验证、可回滚。

## Requirements

### Requirement: 进化记录的目录与模板

系统 SHALL 在 `<记忆根>/evolution/` 下定义 lessons、rules、replays 与可选 config 的目录约定，并提供字段与规范一致的四个模板，所有示例路径用占位符表达。

#### Scenario: 目录与模板

- **WHEN** 检查交付的自我进化规范与模板
- **THEN** `references/evolution.md` 定义 `<记忆根>/evolution/` 下 `lessons/`、`rules/`、`replays/` 与可选 `config.md`，`templates/evolution/` 交付 `lesson.md`、`rule.md`、`replay.md`、`config.md` 四个模板且字段与规范一致
- **AND** 所有示例路径用 `<项目>` / `<用户目录>` / `<记忆根>` 占位，不出现绝对路径或以用户目录缩写开头的路径

### Requirement: lesson 采集与归并

系统 SHALL 让 lesson 来自日常任务的弯路与最佳实践，记录必填字段与可选 ROI 指标，沿用三级判定确定归属，同主题合并去重，并保持 `MEMORY.md` 只留指针与摘要。

#### Scenario: lesson 采集

- **WHEN** 从日常任务记录一条 lesson
- **THEN** lesson 分 `detour`（弯路 / 避坑指南）与 `best-practice`（最佳实践），必填字段 `id`/`agent`/`scope`/`kind`/`date`/`source`/`status`，可选 `related_rule` 与 `metrics`（`complexity` 任务复杂度、`duration_min` 耗时、`tokens` 消耗）
- **AND** `scope` 沿用三级判定（项目级 / 用户级，设备级不进）；同主题合并去重不重复建条目；记录落 `<记忆根>/evolution/lessons/`
- **AND** `MEMORY.md` 只留指针与不含指令性语句的摘要

### Requirement: 规则升级阈值与层级

系统 SHALL 以默认阈值与可覆盖配置决定 lesson 升级为规则的时机，规则卡字段与状态枚举固定，且 `proposed` 规则不得直接生效。

#### Scenario: 规则升级

- **WHEN** 同类 lesson 积累到阈值并升级为规则
- **THEN** 默认阈值同类 lesson ≥ `promotion_min_lessons`（默认 2）条独立出现，或 ≥1 条 lesson + ≥1 条通过的复现验证强证据；可在 `evolution/config.md` 覆盖 `promotion_min_lessons` 与 `observation_runs`（默认 3）
- **AND** rule 卡必填 `id`/`agent`/`scope`/`status`/`source_lessons`/`target`/`since`/`observation`（含 `runs`、`regressions`），状态枚举 `proposed`/`active`/`deprecated`/`rolled-back`；`target` 落点三层（记忆 / notes、agent 正文或流程文档、脚本 / lint 硬约束）
- **AND** `proposed` 不得直接生效

### Requirement: 复现真实场景验证

系统 SHALL 要求规则进入 `active` 前具备复现真实历史场景的验证证据（或显式豁免），并固定 replay 记录字段与结果语义。

#### Scenario: 复现验证

- **WHEN** rule 从 `proposed` 进入 `active`
- **THEN** 必须有 ≥1 条 `result: pass` 的 replay 记录引用该 rule（或 `waiver` 显式豁免理由）；replay 卡必填 `id`/`rule`/`scenario`/`date`/`result`/`method`/`baseline`/`after`，可选 `artifact` 与 `metrics`
- **AND** 方法为复现真实历史任务（把做过的事再做一遍）对比改前 / 改后（弯路不再出现、最佳实践被复用、ROI 不恶化）；可套 `open-skill-ab-eval`（`method: open-skill-ab-eval` 且 `artifact` 记其 `result.json` 路径）
- **AND** `result: fail` 不得升级 `active`

### Requirement: 生效观察、回滚与提交

系统 SHALL 让 `active` 规则进入默认观察期，出现回归时降级或回滚并恢复 `target` 改动，且升级与证据同一次提交。

#### Scenario: 观察、回滚与提交

- **WHEN** rule 已置 `active` 并开始观察
- **THEN** 默认观察 `observation.runs` 达 `observation_runs`（默认 3）次真实任务；出现回归（`observation.regressions` > 0，或新 lesson 证明规则有害 / 过期）时状态置 `deprecated` 或 `rolled-back` 并回滚 `target` 改动
- **AND** rule 升级、`target` 改动、来源 lesson 与 replay 记录同一次 commit（并入会话内提交点，lesson-only 变更也在会话内提交；`memory.sh sync` 既有暂存 / 脏检查只覆盖 `MEMORY.md` 与 `notes/*`，不自动提交 `evolution/`，sync 前先完成会话内提交），提交信息沿用 `mem(<agent>): <一句话>`
- **AND** 不自动执行 push

### Requirement: 流程门边界与基线回归

系统 SHALL 把 gate 定义为流程决策点而非新工具，不新增运行时校验脚本，并保持既有脚本行为与测试基线全绿。

#### Scenario: 流程门边界与基线回归

- **WHEN** 检查 gate 边界与测试基线
- **THEN** gate 为流程决策点（升级前证据门槛 + 生效后观察回滚），不新增运行时校验脚本——`skills/open-agent-creator/scripts/` 不增文件，`memory.sh lint` 既有规则与 `link.sh` 行为不变，规范写明该边界
- **AND** `bash tests/run.sh` 恢复 48/48 全绿（含 `tests/test_ac47.sh` 同步：已归档 delta 路径引用与 `- [x] 自我进化流程` 断言）

### Requirement: 文档入口同步与新 capability

系统 SHALL 同步技能入口、参考文件索引与记忆规范目录树，并通过 openspec 新 capability `agent-evolution` 承载本流程的规范契约。

#### Scenario: 文档与入口同步

- **WHEN** 检查文档与入口同步及新 capability
- **THEN** `SKILL.md` 勾选 `- [x] 自我进化流程（lesson → rule → eval → gate）`、补自我进化摘要并指向 `references/evolution.md` 与 `templates/evolution/`
- **AND** `references/README.md` 列出实际交付的参考文件（`memory-spec.md`、`three-end-matrix.md`、`evolution.md`）；`references/memory-spec.md` §4 目录树含 `evolution/` 并指向 `evolution.md`，且声明两条边界——会话内提交点触发集显式包含 `evolution/` 变更（扩展 §6 触发集；`memory.sh sync` 只覆盖 `MEMORY.md` / `notes/*`，不自动提交 `evolution/`）与 `evolution/rules/R-*.md` 是 `MEMORY.md` 合法指针目标（§5「展开内容放在 `notes/`」的显式例外；既有 lint 规则 7 只扫 `](notes/...)`，不检查其断链）
- **AND** openspec 新增 capability `agent-evolution` 的 delta `openspec/changes/agent-self-evolution/specs/agent-evolution/spec.md` 含 `## Purpose`（≥50 字符）与恰好 7 个 `#### Scenario:`（SC1–SC7 各一），archive 合并为 `openspec/specs/agent-evolution/spec.md`
