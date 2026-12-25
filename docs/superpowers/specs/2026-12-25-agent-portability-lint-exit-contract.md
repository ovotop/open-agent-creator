---
change_name: agent-portability-lint
design_doc: docs/superpowers/specs/2026-12-25-agent-portability-lint-design.md
spec_impact: openspec
verification: code-test
verification_command: bash tests/run.sh && bash tests/quality.sh
tier: M
tier_source: heuristic
behavior_change: true
scope_file_count: 11
scenario_count: 7
handoff: .omo/handoff/handoff-omwf-agent-memory-2026-12-24.handoff.md
handoff_brainstorming: none
visible_decisions: "意图与为什么 | no decision — 陈述目标与动机; 目标 | no decision — 由问题陈述推出; 非目标 | no decision — 范围边界与白名单; 反目标（技术上跑通也算失败） | no decision — 失败定义; 约束（实测与观测事实，不要再推翻） | no decision — 源码行号级或本机实测事实; 方案 | Q1 检查对象（已定：canonical + 已落盘目标文件）; 方案 | Q2 规则 5 归属（已定：归 memory.sh lint，不重复）; 方案 | Q3 规则 12b 处置（已定：文档约束，lint 不判）; 方案 | Q4 targets 收窄（已定：只查 targets 内目标文件，额外文件归 --check）; 方案 | Q6 质量门测量方式（已定：stdlib trace 行覆盖率 + 自写变异 runner，零第三方依赖）; 曾考虑的方案 | no decision — 已落选记录; 交付物 | no decision — 由方案直接推导; 验证方式 | no decision — 7 条 Success Criteria 对应 6 个 test_ac*.sh + tests/quality.sh 质量门; 留给实现者的判断 | no decision — 显式留给实现者; 拆分决定 | Q5 C3/C4 顺序（已定：无依赖无差别，先 C3）"
approved_at: 2026-12-25T14:43:30+08:00
approval_token: "approve agent-portability-lint"
design_doc_sha256: 80fe329a70a0fcb83614eb22d8bc62ebf4aa3f5099c3ca7d7bf445328903a0b8
---

## Problem Statement

handoff 2026-12-18 §5 记录了 12 条「三端静默失效」：agent 定义或目标文件写错时，pi/Claude Code/OpenCode 加载不报错，只让 agent 静默消失、运行崩、丢工具、记忆为空或配置 rc=1。C1a 已交付三端矩阵与规范，C1b 已交付记忆内容 lint（8 类）与三端渲染/漂移检测，但 agent 定义本身与已落盘目标文件是否合法，目前没有一条命令能查。本 change 交付 `link.sh lint`，让这 12 条中的可静态检查项变成逐条规则编号、非零退出码的检查。

## Scope

- skills/open-agent-creator/scripts/link.sh
- tests/test_ac36.sh
- tests/test_ac37.sh
- tests/test_ac38.sh
- tests/test_ac39.sh
- tests/test_ac40.sh
- tests/test_ac41.sh
- skills/open-agent-creator/SKILL.md（三处白名单：第 27 行 lint 条数表述、第 83 行待办勾选、下一步新增一条调研待办）
- tests/coverage.sh
- tests/mutation.sh
- tests/quality.sh

## Non-Goals

- 不改 C1a/C1b 已交付的规范、模板、`memory.sh`（发现规范有误须回对应 change，不在本 change 顺手改文档）；`openspec/specs/agent-memory/spec.md` 只新增 Requirement，不修改既有条目。唯一例外是 `skills/open-agent-creator/SKILL.md` 三处白名单：第 27 行 lint 条数表述、第 83 行待办勾选、下一步新增一条调研待办（调研 Claude Code / OpenCode 的记忆如何与 pi 兼容）。
- 不实现规则 5（`MEMORY.md` 超过 200 行/16KB）——该检查已由 `memory.sh lint` 交付，C3 不重复实现、不跨 script 调用（Q2 已定）。
- 不实现规则 12b（Claude 项目记忆以 cwd 为基准）的静态检查——运行时事实，lint 判不了，写入 `SKILL.md` 第 27 行作为运行时约束（Q3 已定）。
- 不改 `render` / `--check` / `--report` 的既有行为与退出码；不执行 `git push`。
- 不引入 PyYAML / coverage.py 等第三方依赖；不测量未改动的 `memory.sh` 覆盖率与测试强度。

## Success Criteria

- `link.sh lint [--repo <dir>] [--agent <name>]` 对合规 canonical（含合法 `memory: {scope: project, path: <stem>}`）与合法三端目标文件**零退出且无任何输出**；`--repo` 缺省当前目录。
- canonical 规则 1/2/3 逐个触发并退出 1（输出行含 `lint violation:`、agent 名与规则编号）：缺 `description` 报规则 1；`tools` 值为 `{...}` map / `[...]` 列表 / 含大写 / 含 `inherit` 逐个报规则 2（空值不报）；`permission` 值含独立词 `bash`（标量、列表或 map 形态）报规则 3。
- canonical 规则 4 逐个触发并退出 1：`memory` 缺 `scope` 或 `path`、`scope` ≠ `project`（如 `user`）、`path` 含 `/` 或 `\`、`path` 以 `~` 开头、`path` 为 `.` 或 `..`、`path` 不等于文件名 stem，均报规则 4；合法 `{scope: project, path: <stem>}` 通过（含点 stem 如 `a.b` 也通过）。
- 已落盘 Claude 目标文件（`<HOME>/.claude/agents/<stem>.md`，且 canonical `targets` 含 `claude`）规则 10/11 触发并退出 1：frontmatter 出现 `hooks`/`PreToolUse` 或任一白名单 {name, description, tools, model} 之外的 key 报规则 10；`tools` 写成 `{...}` map 报规则 11；合规 Claude 文件通过。
- 已落盘 OpenCode 目标文件（`<HOME>/.config/opencode/agent/<stem>.md`，且 canonical `targets` 含 `opencode`）规则 6/7/8/9 触发并退出 1：`tools` 写成 CSV 报规则 6（`{read: false}` 这类 bool map 合法）；出现白名单 {name, description, mode, tools, model} 之外的 key（如 `targets:`、`memory:`、`permission:`）报规则 7；缺 `mode` 或 `mode` ≠ `subagent` 报规则 8；`name` ≠ 文件名 stem 报规则 9；合规 OpenCode 文件通过。
- 规则 12 与边界行为：canonical 或已落盘目标文件 frontmatter 写坏（首行不是 `---`、缺闭合 `---`、围栏内出现非空白非注释、非 `key:` 非续行内容）报规则 12 并退出 1（空行与 `#` 注释行合法）；`targets: [pi]` 时 Claude/OpenCode 产物规则不适用，目标文件不存在或不属于 `targets` 的额外文件跳过（不误报，额外文件归 `--check`）；`targets:` 取值非法（先于规则检查）、`--repo` 不存在、`--agent` 不存在、未知参数退出 2；多 agent 或多条违规时逐条输出且不早停。
- 脚本代码质量门：`link.sh` 内嵌 Python 的行覆盖率 > 80%（Python 标准库 `trace` 统计，零第三方依赖），对本 change 新增/修改的 lint 相关实现做变异测试、测试强度（killed/total）> 60%；由 `bash tests/quality.sh` 复跑并输出实测数值，任一不达标退出 1（覆盖率门 `tests/coverage.sh`，强度门 `tests/mutation.sh`）。

## Split Decision

single change：C3 与 C4 无依赖（C3 改 `link.sh`、测试与 `SKILL.md` 三处；C4 是自我进化流程），按原顺序先做 C3，C4 另立 change（Q5）。规则 5 与 12b 的归属已在本契约定清，不再拆 change。
