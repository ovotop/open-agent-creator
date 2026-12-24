# agent-memory-tooling Design

上游设计文档（唯一真相源，含完整约束与方案）：[`../../../docs/superpowers/specs/2026-12-21-agent-memory-and-deployment-design.md`](../../../docs/superpowers/specs/2026-12-21-agent-memory-and-deployment-design.md)

## Context

规范与模板已入库，但缺可执行工具：记忆无法一条命令同步，三端 agent 定义靠人工维护。本设计只做薄壳，完整问题与约束见上游设计文档。

## Goals / Non-Goals

**Goals:**
- `scripts/memory.sh` 提供 `init` / `sync` / `lint`（用户级与项目级记忆目录）。
- `scripts/link.sh` 提供 `render` / `--check` / `--report`（pi / Claude Code / OpenCode 三端）。
- `tests/run.sh` 在临时目录跑真实 `git`，覆盖 8 条成功标准。
- `SKILL.md` 三处陈旧条目随脚本落地同步更新。

**Non-Goals:**
- 不改 `agent-memory-spec` 已交付的规范与模板（除 `SKILL.md` 三处白名单）。
- 不做 12 条可移植性 lint 全集（留 C3）；不做自我进化闭环（留 C4）。
- 不执行 `git push`（`sync` 只打印 push 命令）。

## Decisions

- 拆分决定（契约原文）：split into 2 changes，本契约为第 2 个（`series: 2 of 2`）。上游 `agent-memory-spec` 必须先归档：本 change 的测试夹具直接引用 `templates/agent/MEMORY.md` 的章节约定与 `templates/agent/.gitignore` 的内容。顺序不可颠倒。
- `SKILL.md` 只允许更新三处白名单：`下一步` 待办勾选、目录里 `(scripts/ 待实现)` 说明、第 27 行 lint 覆盖条数表述。
