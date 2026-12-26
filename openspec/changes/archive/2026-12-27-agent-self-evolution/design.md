# agent-self-evolution Design

上游设计文档（唯一真相源，含完整约束与方案）：[`../../../docs/superpowers/specs/2026-12-27-agent-self-evolution-design.md`](../../../docs/superpowers/specs/2026-12-27-agent-self-evolution-design.md)

## Context

`open-agent-creator` 已交付记忆规范、三端渲染/注入与可移植性 lint，但经验如何变成规则没有流程（`SKILL.md:86` 待办）。本 change 按方案 A 交付 `references/evolution.md` 与 `templates/evolution/` 四个模板，定义 lesson → rule → 复现验证 → 生效门 → 观察/回滚 → 提交的流程与默认阈值；记录放 `<记忆根>/evolution/`，`MEMORY.md` 只留指针；不新增运行时校验脚本；同步 `memory-spec.md` §4、`references/README.md`、`SKILL.md`、`tests/test_ac47.sh` 并新增 capability `agent-evolution`。完整问题、约束、方案与验证口径见上游设计文档。

## Goals / Non-Goals

**Goals:**
- 新增 `skills/open-agent-creator/references/evolution.md` 与 `skills/open-agent-creator/templates/evolution/{lesson,rule,replay,config}.md`。
- 更新 `skills/open-agent-creator/references/memory-spec.md` §4、`skills/open-agent-creator/references/README.md`、`skills/open-agent-creator/SKILL.md`。
- 同步 `tests/test_ac47.sh` 的归档路径引用与 `- [x] 自我进化流程` 断言，恢复 `bash tests/run.sh` 48/48。
- 新增 capability `agent-evolution` 的 change delta spec 与 7 个 structural 检查脚本 + `run_all.sh`。

**Non-Goals:**
- 不新增运行时校验脚本或命令（不改 `memory.sh` / `link.sh` / `memory-inject.sh`，不在 `scripts/` 增文件）；gate 是流程决策点，不是 lint 工具。
- 不实现自动跑复现评测：不自动调模型、不需要网络或模型凭据；`open-skill-ab-eval` 仅在规范中作为可选评测方法被引用。
- 不修改 agent 定义（`agents/*.md`）、`templates/agent/memory-body.md` 与其它 `templates/agent/*`、`link.sh lint` 规则集与 main spec `agent-memory` 既有 Requirement。
- 不修改 `tests/quality.sh` / `tests/coverage.sh` / `tests/mutation.sh`；不改除 `tests/test_ac47.sh` 外的既有测试断言；不新增 `tests/test_ac*.sh`。
- 不把流程落地到具体项目（mify / handoff / 协调 agent）；不执行 `git push`。

## Decisions

- 拆分决定（契约原文）：single change：规范（`references/evolution.md`）、模板、文档/入口同步、新 capability spec 与 structural 检查脚本同属「自我进化流程规范 + 最小校验」一个交付单元；拆开会出现规范与模板/入口不一致的半成品。基线测试 `tests/test_ac47.sh` 的两处归档遗留同步是本 change 勾选待办与恢复回归必需的最小修复，随同一 change 提交；具体项目落地（mify / handoff / 协调 agent）不在本 change，留待归档后以 handoff 分发。
