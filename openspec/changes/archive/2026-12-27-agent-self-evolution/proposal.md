# Proposal: agent-self-evolution

## Why

`open-agent-creator` 已交付记忆规范、三端渲染/注入与可移植性 lint，但「经验如何变成规则」没有流程：日常任务里的弯路与最佳实践只停留在零散记录或人的记忆里，无法积累、复现验证、升级为规则，也无法在规则变坏时回滚。`skills/open-agent-creator/SKILL.md:86` 的待办「自我进化流程（lesson → rule → eval → gate）」尚未实现。本 change 按用户选定的方案 A 交付通用规范与模板，把 lesson 采集、阈值升级、复现真实场景验证、生效观察与回滚写成可执行的流程判据，记录放 `<记忆根>/evolution/` 且 `MEMORY.md` 只留指针；不新增运行时校验脚本。

本 change 为 single change：规范、模板、文档/入口同步、新 capability spec 与 structural 检查脚本同属「自我进化流程规范 + 最小校验」一个交付单元；拆开会出现规范与模板/入口不一致的半成品。具体项目落地（mify / handoff / 协调 agent）不在本 change，留待归档后以 handoff 分发。

## What Changes

- 新增 `skills/open-agent-creator/references/evolution.md`：定义三级判定与落域、`<记忆根>/evolution/{lessons,rules,replays}/` 与可选 `config.md` 目录约定、lesson/rule/replay 记录格式、采集 → 阈值升级 → 复现真实场景验证 → 生效门 → 观察/回滚 → 提交的流程、默认阈值（`promotion_min_lessons` 2、`observation_runs` 3，可由 `config.md` 覆盖）、gate 边界（流程决策点，不新增运行时校验脚本），以及 `evolution/` 提交归属（并入会话内提交点；`memory.sh sync` 不自动暂存/提交 `evolution/`）与 `evolution/rules/` 指针合法性/既有 lint 边界。
- 新增 `skills/open-agent-creator/templates/evolution/{lesson,rule,replay,config}.md` 四个模板，字段与规范一一对应，路径示例一律用 `<项目>` / `<用户目录>` / `<记忆根>` 占位。
- 更新 `skills/open-agent-creator/references/memory-spec.md` §4 目录树：补 `evolution/` 子目录并指向 `evolution.md`，声明会话内提交点触发集显式包含 `evolution/`（扩展 §6 触发集）与 `evolution/rules/R-*.md` 为 `MEMORY.md` 合法指针目标（§5 显式例外，既有 lint 规则 7 只扫 `](notes/...)` 不检查其断链）；其它章节原文不变。
- 更新 `skills/open-agent-creator/references/README.md`：去掉「框架占位」与不存在的计划文件，列出实际交付的 `memory-spec.md`、`three-end-matrix.md`、`evolution.md`。
- 更新 `skills/open-agent-creator/SKILL.md`：`这个 skill 负责什么` 补自我进化摘要并指向 `references/evolution.md` 与 `templates/evolution/`；勾选 `- [x] 自我进化流程（lesson → rule → eval → gate）`；目录树补 `references/evolution.md` 与 `templates/evolution/`。
- 更新 `tests/test_ac47.sh`：`DELTA_SPEC` 改指归档副本 `openspec/changes/archive/2026-12-26-agent-memory-adapters/specs/agent-memory/spec.md`，把 `- [ ] 自我进化流程` 断言改为 `- [x] 自我进化流程`；其它断言不动。
- 新增 openspec capability `agent-evolution`：本 change delta `openspec/changes/agent-self-evolution/specs/agent-evolution/spec.md`（Purpose + 7 个 Requirement/Scenario 覆盖 SC1–SC7），archive 合并为 `openspec/specs/agent-evolution/spec.md`。
- 新增 structural 验证脚本 `openspec/changes/agent-self-evolution/checks/ac1.sh`–`ac7.sh` 与 `checks/run_all.sh`（逐 SC 断言；`ac6.sh` 运行 `bash tests/run.sh` 断言 48/48 基线）。

## Capabilities

### New Capabilities

- `agent-evolution`: 定义 agent 自我进化流程——lesson 采集（弯路/最佳实践与 ROI 指标）、阈值升级为规则、复现真实场景验证、生效观察与回滚、提交与 gate 边界，以及入口/规范文档同步。

### Modified Capabilities

（无）

## Impact

- 不新增运行时校验脚本或命令（不改 `memory.sh` / `link.sh` / `memory-inject.sh`，不在 `scripts/` 增文件）；gate 是流程决策点，不是 lint 工具。
- 不实现自动跑复现评测：不自动调模型、不需要网络或模型凭据；`open-skill-ab-eval` 仅在规范中作为可选评测方法被引用。
- 不修改 agent 定义（`agents/*.md`）、`templates/agent/memory-body.md` 与其它 `templates/agent/*`、`link.sh lint` 规则集与 main spec `agent-memory` 既有 Requirement。
- 不修改 `tests/quality.sh` / `tests/coverage.sh` / `tests/mutation.sh`；不改除 `tests/test_ac47.sh` 外的既有测试断言；不新增 `tests/test_ac*.sh`；不把流程落地到具体项目（mify / handoff / 协调 agent）；不执行 `git push`。
- 验收摘要：`bash openspec/changes/agent-self-evolution/checks/run_all.sh` 全过（7 个检查脚本逐条覆盖 7 条 Success Criteria，其中 `ac6.sh` 运行 `bash tests/run.sh` 断言 48/48）。
