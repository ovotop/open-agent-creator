## Context

仓库当前只有骨架：`skills/open-agent-creator/SKILL.md` 与 `references/README.md` 占位，没有脚本、没有测试、没有规范。上游设计文档记录了全部源码级实测事实（pi 记忆的三道软链拒绝、单一 `memory` 槽、200 行/16KB 截断、OpenCode 的 `tools` map 限制等）。

设计文档：`../../../docs/superpowers/specs/2026-12-21-agent-memory-and-deployment-design.md`

## Goals / Non-Goals

**Goals:**

- 让「怎么记、记到哪一层、三端哪里不一样」成为仓库内可读、可结构校验的文档。
- 每个规范条目都能被一段 shell 断言验证，避免文档写了但无人执行。

**Non-Goals:**

- 不在本 change 内交付 `scripts/memory.sh`、`scripts/link.sh` 或任何行为测试。
- 不在本 change 内建立 `openspec/specs/` 以外的规范（C3 的可移植性 lint 留给后续 change）。

## Decisions

- split into 2 changes：`agent-memory-spec`（本契约，文档档 structural）→ `agent-memory-tooling`（代码档 code-test）。理由：omwf 的 mixed-scope 规则要求两个验证档独立，用户 2026-12-21 明确指示“走两遍流水线”。串行顺序不可颠倒：C1b 的测试夹具（模板与章节约定）由本 change 产出。
