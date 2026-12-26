---
change_name: agent-self-evolution
design_doc: docs/superpowers/specs/2026-12-27-agent-self-evolution-design.md
spec_impact: openspec
verification: structural
verification_command: bash openspec/changes/agent-self-evolution/checks/run_all.sh
tier: M
tier_source: heuristic
behavior_change: true
scope_file_count: 18
scenario_count: 7
handoff: .omo/handoff/handoff-omwf-agent-memory-2026-12-26.handoff.md
handoff_brainstorming: none
visible_decisions: "意图与为什么 | no decision — 转述用户 2026-12-27 对自我进化的定义与三个例子（mify 配置/handoff/协调 agent ROI）; 目标 | no decision — 由意图与方案直接推导; 非目标 | no decision — 范围边界与排除项; 反目标（技术上跑通也算失败） | no decision — 失败定义; 约束（实测与观测事实，不要再推翻） | no decision — 仓库源码/文档与测试基线实测事实; 方案 | Q1 交付形态（已定：用户选 A 规范+最小校验，B 复现真实场景作为 eval 环节，C 跨项目落地留待方案定稿后以 handoff 分发（见 Q6））; 方案 | Q2 记录存储位置（已定：用户选甲 `<记忆根>/evolution/`，MEMORY.md 只留指针）; 方案 | Q3 gate 形态（已定：流程决策点，不新增运行时校验脚本；用户 2026-12-27 质疑后撤回 lint 脚本方案）; 方案 | Q4 阈值与覆盖（已定：同类 lesson ≥2 或 1 条+复现证据，观察默认 3 次，evolution/config.md 可覆盖，用户接受默认）; 方案 | Q5 文档与 spec 同步范围（已定：SKILL/README/memory-spec §4 + 新 capability agent-evolution + test_ac47 断言同步）; 曾考虑的方案 | no decision — 落选记录，保留理由; 后续落地 | Q6 方案定稿后为 mify 配置/handoff/协调 agent 各留 handoff（已定：本 change 归档后执行，不在本 change 文件范围）; 验证方式 | no decision — structural，7 条 SC 对应 checks/ac1–ac7 + run_all; 交付物 | no decision — 由方案直接推导; 留给实现者的判断 | no decision — 显式留给实现者; 拆分决定 | no decision — single change，理由见正文"
approved_at: 2026-12-27T01:14:55+08:00
approval_token: "approve agent-self-evolution"
design_doc_sha256: 7574ca659680c1bfd132cdbd3666203e5b1f7d4bf7a4a306aef88597e854ca51
---

## Problem Statement

`open-agent-creator` 已交付记忆规范、三端渲染/注入与可移植性 lint，但「经验如何变成规则」没有流程：日常任务里的弯路与最佳实践只停留在零散记录或人的记忆里，无法积累、复现验证、升级为规则，也无法在规则变坏时回滚。`skills/open-agent-creator/SKILL.md:86` 的待办「自我进化流程（lesson → rule → eval → gate）」尚未实现。本 change 按用户选定的方案 A 交付通用规范（`references/evolution.md`）与模板（`templates/evolution/`），把 lesson 采集、阈值升级、复现真实场景验证、生效观察与回滚写成可执行的流程判据；记录放 `<记忆根>/evolution/`，`MEMORY.md` 只留指针；不新增运行时校验脚本。同时同步既有文档/入口、新增 openspec capability `agent-evolution`，并修复归档遗留的 `tests/test_ac47.sh` 两处断言使基线恢复 48/48。

## Scope

- skills/open-agent-creator/references/evolution.md
- skills/open-agent-creator/templates/evolution/lesson.md
- skills/open-agent-creator/templates/evolution/rule.md
- skills/open-agent-creator/templates/evolution/replay.md
- skills/open-agent-creator/templates/evolution/config.md
- skills/open-agent-creator/references/memory-spec.md
- skills/open-agent-creator/references/README.md
- skills/open-agent-creator/SKILL.md
- tests/test_ac47.sh
- openspec/changes/agent-self-evolution/specs/agent-evolution/spec.md
- openspec/changes/agent-self-evolution/checks/ac1.sh
- openspec/changes/agent-self-evolution/checks/ac2.sh
- openspec/changes/agent-self-evolution/checks/ac3.sh
- openspec/changes/agent-self-evolution/checks/ac4.sh
- openspec/changes/agent-self-evolution/checks/ac5.sh
- openspec/changes/agent-self-evolution/checks/ac6.sh
- openspec/changes/agent-self-evolution/checks/ac7.sh
- openspec/changes/agent-self-evolution/checks/run_all.sh

## Non-Goals

- 不新增运行时校验脚本或命令（不改 `memory.sh` / `link.sh` / `memory-inject.sh`，不在 `scripts/` 增文件）；gate 是流程决策点，不是 lint 工具。
- 不实现自动跑复现评测：不自动调模型、不需要网络或模型凭据；`open-skill-ab-eval` 仅在规范中作为可选评测方法被引用。
- 不修改 agent 定义（`agents/*.md`）、`templates/agent/memory-body.md` 与其它 `templates/agent/*`、`link.sh lint` 规则集与 main spec `agent-memory` 既有 Requirement。
- 不修改 `tests/quality.sh` / `tests/coverage.sh` / `tests/mutation.sh`；不改除 `tests/test_ac47.sh` 外的既有测试断言；不新增 `tests/test_ac*.sh`（本 change 用 structural 检查脚本验证）。
- 不把流程落地到具体项目（mify 配置 / handoff / 协调 agent）：本 change 归档后另留 handoff，不在本 change 文件范围。
- 不执行 `git push`。

## Success Criteria

- 目录与模板：`skills/open-agent-creator/references/evolution.md` 定义 `<记忆根>/evolution/` 下 `lessons/`、`rules/`、`replays/` 与可选 `config.md`；`templates/evolution/` 交付 `lesson.md`、`rule.md`、`replay.md`、`config.md` 四个模板，字段与规范一致；所有示例路径用 `<项目>` / `<用户目录>` / `<记忆根>` 占位，不出现绝对路径或以用户目录缩写开头的路径。
- lesson 采集：lesson 来自日常任务，分 `detour`（弯路 / 避坑指南）与 `best-practice`（最佳实践）；必填字段 `id`/`agent`/`scope`/`kind`/`date`/`source`/`status`，可选 `related_rule` 与 `metrics`（`complexity` 任务复杂度、`duration_min` 耗时、`tokens` 消耗）；`scope` 沿用三级判定（项目级/用户级，设备级不进）；同主题合并去重不重复建条目；记录落 `<记忆根>/evolution/lessons/`；`MEMORY.md` 只留指针与不含指令性语句的摘要。
- 规则升级：默认阈值同类 lesson ≥ `promotion_min_lessons`（默认 2）条独立出现，或 ≥1 条 lesson + ≥1 条通过的复现验证强证据；可在 `evolution/config.md` 覆盖 `promotion_min_lessons` 与 `observation_runs`（默认 3）；rule 卡必填 `id`/`agent`/`scope`/`status`/`source_lessons`/`target`/`since`/`observation`（含 `runs`、`regressions`），状态枚举 `proposed`/`active`/`deprecated`/`rolled-back`；`target` 落点三层（记忆/notes、agent 正文或流程文档、脚本/lint 硬约束）；`proposed` 不得直接生效。
- 复现验证：rule 进入 `active` 前必须有 ≥1 条 `result: pass` 的 replay 记录引用该 rule（或 `waiver` 显式豁免理由）；replay 卡必填 `id`/`rule`/`scenario`/`date`/`result`/`method`/`baseline`/`after`，可选 `artifact` 与 `metrics`；方法为复现真实历史任务（把做过的事再做一遍）对比改前/改后（弯路不再出现、最佳实践被复用、ROI 不恶化）；可套 `open-skill-ab-eval`（`method: open-skill-ab-eval` 且 `artifact` 记其 `result.json` 路径）；`result: fail` 不得升级 `active`。
- 观察、回滚与提交：`active` 后默认观察 `observation.runs` 达 `observation_runs`（默认 3）次真实任务；出现回归（`observation.regressions` > 0，或新 lesson 证明规则有害/过期）时状态置 `deprecated` 或 `rolled-back` 并回滚 `target` 改动；rule 升级、`target` 改动、来源 lesson 与 replay 记录同一次 commit（并入会话内提交点，lesson-only 变更也在会话内提交；`memory.sh sync` 既有暂存/脏检查只覆盖 `MEMORY.md` 与 `notes/*`，不自动提交 `evolution/`，sync 前先完成会话内提交），提交信息沿用 `mem(<agent>): <一句话>`；不自动执行 push。
- 流程门边界与基线回归：gate 为流程决策点（升级前证据门槛 + 生效后观察回滚），不新增运行时校验脚本——`skills/open-agent-creator/scripts/` 不增文件，`memory.sh lint` 既有规则与 `link.sh` 行为不变，规范写明该边界；`bash tests/run.sh` 恢复 48/48 全绿（含 `tests/test_ac47.sh` 同步：已归档 delta 路径引用与 `- [x] 自我进化流程` 断言）。
- 文档与入口同步及新 capability：`SKILL.md` 勾选 `- [x] 自我进化流程（lesson → rule → eval → gate）`、补自我进化摘要并指向 `references/evolution.md` 与 `templates/evolution/`；`references/README.md` 列出实际交付的参考文件（`memory-spec.md`、`three-end-matrix.md`、`evolution.md`）；`references/memory-spec.md` §4 目录树含 `evolution/` 并指向 `evolution.md`，且声明两条边界——会话内提交点触发集显式包含 `evolution/` 变更（扩展 §6 触发集；`memory.sh sync` 只覆盖 `MEMORY.md`/`notes/*`，不自动提交 `evolution/`）与 `evolution/rules/R-*.md` 是 `MEMORY.md` 合法指针目标（§5「展开内容放在 `notes/`」的显式例外；既有 lint 规则 7 只扫 `](notes/...)`，不检查其断链）；openspec 新增 capability `agent-evolution` 的 delta `openspec/changes/agent-self-evolution/specs/agent-evolution/spec.md` 含 `## Purpose`（≥50 字符）与恰好 7 个 `#### Scenario:`（SC1–SC7 各一），archive 合并为 `openspec/specs/agent-evolution/spec.md`。

## Split Decision

single change：规范（`references/evolution.md`）、模板、文档/入口同步、新 capability spec 与 structural 检查脚本同属「自我进化流程规范 + 最小校验」一个交付单元；拆开会出现规范与模板/入口不一致的半成品。基线测试 `tests/test_ac47.sh` 的两处归档遗留同步是本 change 勾选待办与恢复回归必需的最小修复，随同一 change 提交；具体项目落地（mify / handoff / 协调 agent）不在本 change，留待归档后以 handoff 分发。
