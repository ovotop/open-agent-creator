# agent-memory-adapters Design

上游设计文档（唯一真相源，含完整约束与方案）：[`../../../docs/superpowers/specs/2026-12-26-agent-memory-adapters-design.md`](../../../docs/superpowers/specs/2026-12-26-agent-memory-adapters-design.md)

## Context

调研结论：三端记忆注入现状不一致——pi 有原生 `memory` 槽；Claude Code 原生 `memory` 字段路径不一致且会自建第二真相源；OpenCode 无原生 agent 记忆；当前渲染的 Claude/OpenCode 目标只能靠正文指示读记忆。本 change 按做法 3 补齐薄适配层：共享解析器 + Claude `SubagentStart` 受管 hook + OpenCode `experimental.chat.system.transform` 插件，并纳入 `link.sh render/--check` 受管。本设计只做薄壳，完整问题、约束、方案与验证口径见上游设计文档。

## Goals / Non-Goals

**Goals:**
- 新增 `skills/open-agent-creator/scripts/memory-inject.sh` 统一解析器并接入 Claude/OpenCode 两端。
- 扩展 `skills/open-agent-creator/scripts/link.sh`：适配器产物受管渲染/漂移检查（Claude settings 嵌套 hook 项级幂等合并、OpenCode 全局插件、解析器副本）。
- 同步 `templates/agent/memory-body.md`、`references/memory-spec.md`、`references/three-end-matrix.md`、`SKILL.md`、`openspec/specs/agent-memory/spec.md`。
- 新增 `tests/test_ac42.sh`–`tests/test_ac48.sh` 与质量门扩展（`tests/coverage.sh`、`tests/mutation.sh`、`tests/lib.sh`）。

**Non-Goals:**
- 不引入 OpenViking 或任何外部记忆服务/MCP 记忆后端；不实现 provider 配置层。
- 不启用 Claude 原生 `memory` 字段，不建任何记忆目录软链（`memory-spec.md` §8 不变）。
- 不覆盖 Claude `--agent <name>` 主线程启动场景；不覆盖不用插件系统的旧版 OpenCode。
- 不清理已移除 agent 的旧产物；不改 `link.sh lint` 规则集与编号；不改 `memory.sh` 既有命令；不改 `--report` 既有输出口径；不执行 `git push`。

## Decisions

- 拆分决定（契约原文）：single change：解析器 + Claude/OpenCode 适配器 + `link.sh` 集成 + 文档/模板/spec + 测试/质量门同属“做法 3 薄适配”一个完整交付单元；拆开会出现半成品注入（只有解析器或只有一端适配器）。OpenViking 等外部服务接入留待未来 change（解析器已预留统一 provider 入口）。
