# Proposal: agent-memory-adapters

## Why

调研结论：三端记忆注入现状不一致——pi 有原生 `memory` 槽自动注入项目级 `MEMORY.md`；Claude Code 有原生 `memory` 字段但路径不一致（cwd 基准、目录名 sanitize、会自建 `.claude/agent-memory/` 形成第二真相源）；OpenCode 完全没有原生 agent 记忆。结果当前渲染的 Claude/OpenCode 目标只能靠正文指示“自己去读”记忆文件。本 change 按用户选定的做法 3 补齐薄适配层：用共享解析器 + Claude `SubagentStart` 受管 hook + OpenCode `experimental.chat.system.transform` 插件，把项目级 `MEMORY.md` 自动注入 Claude/OpenCode，不引入服务、不引第二份存储、不建软链；并把这层产物纳入 `link.sh render/--check` 的受管与漂移检查。

本 change 为 single change：解析器 + Claude/OpenCode 适配器 + `link.sh` 集成 + 文档/模板/spec + 测试/质量门同属“做法 3 薄适配”一个完整交付单元；拆开会出现半成品注入（只有解析器或只有一端适配器）。OpenViking 等外部服务接入留待未来 change（解析器已预留统一 provider 入口）。

## What Changes

- 新增 `skills/open-agent-creator/scripts/memory-inject.sh`：统一记忆解析器（bash + python3），按 `memory-spec.md` §4 解析项目根，读取 `<root>/.pi/agent-memory/<agent>/MEMORY.md` 并限幅 200 行 / 16384 字节，拒绝软链路径（规则 8 根以下组件口径）、非法 agent 名与缺失参数退 2；`--format claude-hook` 从 stdin 读 JSON 并输出 `hookSpecificOutput.additionalContext`，任何情况退出 0（fail-open）。
- 扩展 `skills/open-agent-creator/scripts/link.sh`：`render` 在需要时部署受管解析器副本 `<用户目录>/.config/open-agent-creator/memory-inject.sh`、在 `<用户目录>/.claude/settings.json` 的 `hooks.SubagentStart` 做嵌套 hook 项级幂等合并、生成 `<用户目录>/.config/opencode/plugins/open-agent-memory.js`；`--check` 检出三类产物缺失/内容不同/extra 漂移并保留既有退出码与 skipped 语义；`lint` 规则集与编号不变。
- 更新 `skills/open-agent-creator/templates/agent/memory-body.md`：跨端说明改为“三端均自动注入项目级、用户级仍按路径读取”，保留逐字覆盖句与三问/四行/归并纪律。
- 更新 `skills/open-agent-creator/references/memory-spec.md`（增补三端自动注入适配契约，§8 软链政策与 §3 唯一注入槽不变）、`skills/open-agent-creator/references/three-end-matrix.md`（`memory` 行证据与适配器说明）、`skills/open-agent-creator/SKILL.md`（记忆章节摘要 + 勾选调研待办）、`openspec/specs/agent-memory/spec.md`（新增 Requirement 与 Scenario）。
- 新增 `tests/test_ac42.sh`–`tests/test_ac48.sh` 七个测试（解析器、Claude 渲染/合并、Claude hook 行为、OpenCode 插件、`--check` 漂移、文档同步、回归/质量入口），并更新 `tests/coverage.sh`、`tests/mutation.sh`、`tests/lib.sh` 使质量门覆盖 `link.sh` 新增区域与 `memory-inject.sh`（覆盖率合计 >80%，测试强度 >60%，杀手集 ac36–ac48）。

## Capabilities

### New Capabilities

（无）

### Modified Capabilities

- `agent-memory`: 新增「三端记忆注入适配器」与「记忆注入适配器的质量门」两个 Requirement（共享解析器契约、Claude `SubagentStart` hook 注入与 settings 幂等合并、OpenCode 插件注入与映射时序、`link.sh --check` 漂移语义、模板/规范同步、双脚本覆盖率与测试强度质量门）

## Impact

- 不引入 OpenViking 或任何外部记忆服务/MCP 记忆后端；不实现 provider 配置层。
- 不启用 Claude 原生 `memory` 字段，不建任何记忆目录软链（`memory-spec.md` §8 不变）；不覆盖 Claude `--agent <name>` 主线程启动场景；不覆盖不用插件系统的旧版 OpenCode。
- 不清理已移除 agent 的旧产物；不改 `link.sh lint` 规则集与编号；不改 `memory.sh` 既有命令；不改 `--report` 既有输出口径；不执行 `git push`。
- 验收摘要：`bash tests/run.sh && bash tests/quality.sh` 全绿（既有 41 个 + 新增 ac42–ac48），逐条覆盖 7 条 Success Criteria：解析器、Claude 渲染与幂等合并、Claude hook 行为、OpenCode 插件行为、`--check` 漂移、文档与模板同步、回归与质量门。
