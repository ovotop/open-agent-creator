# agent-portability-lint Design

上游设计文档（唯一真相源，含完整约束与方案）：[`../../../docs/superpowers/specs/2026-12-25-agent-portability-lint-design.md`](../../../docs/superpowers/specs/2026-12-25-agent-portability-lint-design.md)

## Context

C1a 已交付三端矩阵与规范，C1b 已交付 `memory.sh`（含 8 类记忆内容 lint）与 `link.sh`（`render` / `--check` / `--report`）。agent 定义本身与已落盘目标文件是否合法仍无命令可查。本设计只做薄壳，完整问题、12 条落点、判据与质量门口径见上游设计文档。

## Goals / Non-Goals

**Goals:**
- `link.sh lint [--repo <dir>] [--agent <name>]` 覆盖规则 1–4、6–12（11 条可静态检查的静默失效）。
- 新建 6 个功能测试文件（`test_ac36.sh`–`test_ac41.sh`），与 6 条功能 Success Criteria 一一对应。
- 新建质量门脚本 `tests/coverage.sh`、`tests/mutation.sh`、`tests/quality.sh`：行覆盖率 > 80%、测试强度 > 60%。
- `SKILL.md` 三处白名单更新（第 27 行、第 83 行、下一步新增调研待办）。

**Non-Goals:**
- 不改 C1a/C1b 已交付的规范、模板、`memory.sh`；`openspec/specs/agent-memory/spec.md` 只新增 Requirement。
- 不实现规则 5（归 `memory.sh lint`）与规则 12b 静态检查（文档约束）。
- 不改 `render` / `--check` / `--report` 行为与退出码；不引入新依赖；不测量未改动的 `memory.sh`；不执行 `git push`。

## Decisions

- 拆分决定（契约原文）：single change：C3 与 C4 无依赖（C3 改 `link.sh`、测试与 `SKILL.md` 三处；C4 是自我进化流程），按原顺序先做 C3，C4 另立 change（Q5）。规则 5 与 12b 的归属已在本契约定清，不再拆 change。
