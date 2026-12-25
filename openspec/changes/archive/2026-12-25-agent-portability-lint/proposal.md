# Proposal: agent-portability-lint

## Why

handoff 2026-12-18 §5 记录了 12 条「三端静默失效」：agent 定义或目标文件写错时，pi / Claude Code / OpenCode 加载不报错，只让 agent 静默消失、运行崩、丢工具、记忆为空或配置 rc=1。C1a 已交付三端矩阵与规范，C1b 已交付记忆内容 lint（8 类）与三端渲染/漂移检测，但 agent 定义本身与已落盘目标文件是否合法，目前没有一条命令能查。本 change 交付 `link.sh lint`，把 12 条清单中的可静态检查项变成逐条规则编号、非零退出码的检查。

本 change 为 single change：C3 与 C4 无依赖，按原顺序先做 C3，C4 另立 change；规则 5（记忆大小）归 `memory.sh lint`、规则 12b（Claude 记忆以 cwd 为基准）为文档约束，均已定清，不再拆 change。

## What Changes

- `skills/open-agent-creator/scripts/link.sh` 新增 `lint [--repo <dir>] [--agent <name>]` 子命令：对 canonical agent 定义（规则 1/2/3/4/12）与已落盘的三端目标文件（Claude 规则 10/11/12、OpenCode 规则 6/7/8/9/12）做可移植性检查；违规逐条输出 `lint violation: <agent>: <rule>: <detail>` 并退出 1，合规静默退出 0，用法/环境错误退出 2。
- 新建 `tests/test_ac36.sh` … `tests/test_ac41.sh` 六个功能测试（`tests/run.sh` 靠 glob 自动聚合，无需改动），覆盖前 6 条 Success Criteria 与全部 11 条规则。
- 新建脚本质量门：`tests/coverage.sh`（`link.sh` 内嵌 Python 行覆盖率 > 80%，stdlib `trace.Trace` API + 退出码保真 runner）、`tests/mutation.sh`（lint 相关实现变异测试强度 > 60%）、`tests/quality.sh`（两项质量门入口），对应第 7 条 Success Criteria。
- `skills/open-agent-creator/SKILL.md` 三处白名单更新：第 27 行 lint 条数表述、第 83 行待办勾选、下一步新增一条调研待办（调研 Claude Code / OpenCode 的记忆如何与 pi 兼容）。

## Capabilities

### New Capabilities

（无）

### Modified Capabilities

- `agent-memory`: 新增「可移植性 lint」与「可移植性 lint 的质量门」两个 Requirement（`link.sh lint` 规则 1–4、6–12 的判据与边界；覆盖率 >80%、测试强度 >60% 的质量门）

## Impact

- 不改 C1a/C1b 已交付的规范、模板、`memory.sh`；`openspec/specs/agent-memory/spec.md` 只新增 Requirement，不修改既有条目。唯一例外是 `SKILL.md` 三处白名单。
- 不实现规则 5（`MEMORY.md` 超 200 行/16KB，已由 `memory.sh lint` 交付）；不实现规则 12b 的静态检查（写入 `SKILL.md` 第 27 行作为运行时约束）。
- 不改 `link.sh render` / `--check` / `--report` 的既有行为与退出码；不引入 PyYAML / coverage.py 等第三方依赖；不测量未改动的 `memory.sh` 覆盖率与测试强度；不执行 `git push`。
- 验收摘要：`bash tests/run.sh && bash tests/quality.sh` 全绿（既有 35 个 + 新增 6 个功能测试 + 质量门），逐条覆盖 7 条 Success Criteria：合规零退出静默、规则 1/2/3、规则 4、规则 10/11、规则 6/7/8/9、规则 12 与边界行为、覆盖率 >80% 与测试强度 >60%。
