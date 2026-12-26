---
change_name: agent-memory-adapters
design_doc: docs/superpowers/specs/2026-12-26-agent-memory-adapters-design.md
spec_impact: openspec
verification: code-test
verification_command: bash tests/run.sh && bash tests/quality.sh
tier: M
tier_source: heuristic
behavior_change: true
scope_file_count: 17
scenario_count: 7
handoff: .omo/handoff/handoff-omwf-agent-memory-2026-12-25.handoff.md
handoff_brainstorming: none
visible_decisions: "意图与为什么 | no decision — 用户已选定做法3（薄适配），陈述动机与目标; 目标 | no decision — 由方案与成功标准推导; 非目标 | no decision — 范围边界与排除项; 反目标（技术上跑通也算失败） | no decision — 失败定义; 约束（实测与观测事实，不要再推翻） | no decision — 源码行号级与本机实测事实; 方案 | Q1 Claude 注入点（已定：用户级 settings SubagentStart 受管 hook，不启用原生 memory、不建软链）; 方案 | Q2 OpenCode 注入点（已定：渲染全局插件走 experimental.chat.system.transform）; 方案 | Q3 解析器形态（已定：新增 memory-inject.sh 共享，渲染副本到 ~/.config/open-agent-creator/）; 方案 | Q4 注入内容与范围（已定：仅项目级 MEMORY.md，200 行/16KB，fail-open，不建软链）; 方案 | Q5 受管与漂移检查（已定：纳入 link.sh render/--check，settings.json 幂等合并）; 方案 | Q6 文档/模板/spec 同步（已定：memory-body、memory-spec、matrix、SKILL、主 spec 同步更新）; 验证方式 | Q7 质量门范围（已定：coverage/mutation 扩展到 link.sh 新增区域 + memory-inject.sh）; 交付物 | no decision — 由方案直接推导; 留给实现者的判断 | no decision — 显式留给实现者; 拆分决定 | no decision — 单一 change，理由见正文"
approved_at: 2026-12-26T20:43:24+08:00
approval_token: "approve agent-memory-adapters"
design_doc_sha256: 19da474d65690e317352822655aeb59ac83c6c80355b647ee248c6eb8e9d2aa3
---

## Problem Statement

调研结论：三端记忆注入现状不一致——pi 有原生 `memory` 槽自动注入项目级 `MEMORY.md`；Claude Code 有原生 `memory` 字段但路径不一致（cwd 基准、目录名 sanitize、会自建 `.claude/agent-memory/` 形成第二真相源）；OpenCode 完全没有原生 agent 记忆。结果当前渲染的 Claude/OpenCode 目标只能靠正文指示“自己去读”记忆文件。本 change 按做法 3 补齐薄适配层：用共享解析器 + Claude `SubagentStart` 受管 hook + OpenCode `experimental.chat.system.transform` 插件，把项目级 `MEMORY.md` 自动注入 Claude/OpenCode，不引入服务、不引第二份存储、不建软链；并把这层产物纳入 `link.sh render/--check` 的受管与漂移检查。

## Scope

- skills/open-agent-creator/scripts/memory-inject.sh
- skills/open-agent-creator/scripts/link.sh
- skills/open-agent-creator/templates/agent/memory-body.md
- skills/open-agent-creator/references/memory-spec.md
- skills/open-agent-creator/references/three-end-matrix.md
- skills/open-agent-creator/SKILL.md
- openspec/specs/agent-memory/spec.md
- tests/test_ac42.sh
- tests/test_ac43.sh
- tests/test_ac44.sh
- tests/test_ac45.sh
- tests/test_ac46.sh
- tests/test_ac47.sh
- tests/test_ac48.sh
- tests/coverage.sh
- tests/mutation.sh
- tests/lib.sh

## Non-Goals

- 不引入 OpenViking 或任何外部记忆服务/MCP 记忆后端；不实现 provider 配置层。
- 不启用 Claude 原生 `memory` 字段，不建任何记忆目录软链（`memory-spec.md` §8 不变）。
- 不覆盖 Claude 以 `--agent <name>` 作为主线程启动的场景；不覆盖不用插件系统的旧版 OpenCode。
- 不清理已移除 agent 的旧产物；不改 `link.sh lint` 规则集与编号；不改 `memory.sh` 既有命令；不改 `--report` 既有输出口径。
- 不执行 `git push`。

## Success Criteria

- 统一解析器 `memory-inject.sh`（bash 方言，适配器与测试一律显式 `bash <脚本>` 调用）：`--agent <name> --cwd <dir>`（`--format text`，默认）按 `memory-spec.md` §4 解析项目根（最近含项目配置目录/`.agents` 祖先到 home 不越界 → 否则最近 git 根；linked worktree 映射回主 checkout 同名相对路径），读取 `<root>/.pi/agent-memory/<agent>/MEMORY.md` 并限幅 200 行 / 16384 字节，输出记忆正文；文件缺失或为空时输出为空且退出 0；非法 agent 名（含 `/`、`\`、`.`、`..`、`~` 前缀或空）、`--cwd` 不存在或未知参数退出 2；项目根以下路径任一组件或 `MEMORY.md` 为软链时静默空输出退出 0；与 `memory.sh` 同夹具根判定一致。
- Claude 渲染与幂等合并：`link.sh render` 在需要 claude 或 opencode 适配器时把解析器副本写到 `<用户目录>/.config/open-agent-creator/memory-inject.sh`（chmod 755），并在需要 claude 端目标时于 `<用户目录>/.claude/settings.json` 的 `hooks.SubagentStart` 中写入/规范化受管条目（matcher `.*`，命令固定为 `bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook`）；受管身份下沉到嵌套 hook 项：仅 `hooks.SubagentStart[].hooks[]` 中 `command` 与该期望命令完全相等的项视为受管，移除重复受管项后追加恰好一条规范条目 `{matcher: ".*", hooks: [{type: "command", command: <期望命令>}]}`，保留用户已有其他键、其他 hooks 与混合条目中用户的其它 hooks；settings.json 缺失则创建；JSON 解析失败（含 JSONC）、根非对象、`hooks` 非对象、`SubagentStart` 非数组或数组元素非对象均退出 2 且不写文件；不改渲染出的 Claude target 文件（不写 `memory`/`hooks` 字段）。
- Claude hook 行为：`memory-inject.sh --format claude-hook` 从 stdin JSON 读取 `agent_type` 与 `cwd`，项目级 `MEMORY.md` 非空时输出 `{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"..."}}` 且退出 0；无记忆、输入缺失或任何异常时无输出且退出 0（fail-open；该模式永不非零退出，SC1 的退出 2 仅适用于 text 模式）。
- OpenCode 渲染与插件行为：`link.sh render` 在存在 opencode 目标 agent 且 harness 目录存在（否则沿用 skipped）时生成 `<用户目录>/.config/opencode/plugins/open-agent-memory.js`；用本机 node 加载该模块 mock `PluginInput` 后，经 `event`/`chat.message`/`chat.params` 学到 `sessionID → agent`，`experimental.chat.system.transform` 显式 `bash` 调用解析器并把该 agent 的项目级 `MEMORY.md` 注入 `system`；未知 session（含首个竞态请求未建映射）、无记忆或解析器失败时不修改、不抛错（fail-open）；映射建立后同一 session 的下一次请求能注入；每次请求只注入一次（不跨请求累积）。
- `link.sh --check` 漂移检测：解析器副本、Claude settings 受管 hook 条目、OpenCode 插件文件缺失或内容被改时退出 1 并输出具体漂移说明；一致时静默退出 0；用户 settings 其他键/其他 hooks 的改动不误报；harness 目录不存在时沿用 `skipped <h> (harness dir not found)`（claude 看 `~/.claude/agents`、opencode 看 `~/.config/opencode/agent`）；仓库无任何某端目标但对应适配器产物仍存在时按 extra 语义报漂移，`--agent` 收窄时不误报仓库共享产物；`--harness` 与 `--agent` 收窄语义保持正确。
- 文档与模板同步：`templates/agent/memory-body.md` 跨端说明更新为“三端均自动注入项目级、用户级仍按路径读取”，并保留逐字覆盖句与三问/四行/归并纪律；`memory-spec.md` 增补适配器契约且 §8 不变；`three-end-matrix.md` 的 `memory` 行给出源码级/实测证据与停用原生 memory 的原因；`SKILL.md` 勾选调研待办并补适配器摘要；主 spec 新增适配器 Requirement/Scenario 并同步既有跨端说明场景。
- 回归与质量门：`bash tests/run.sh` 全绿（既有 41 个 + 新增 ac42–ac48，不改既有断言）；`bash tests/quality.sh` 通过——`tests/coverage.sh` 覆盖率分母含 `link.sh` 与 `memory-inject.sh` 合计 >80%，`tests/mutation.sh` 变异覆盖 `link.sh` 新增适配器区域与 `memory-inject.sh` 核心函数且测试强度 >60%（杀手测试集统一取 ac36–ac48，双脚本有备份与 trap 恢复）。

## Split Decision

single change：解析器 + Claude/OpenCode 适配器 + `link.sh` 集成 + 文档/模板/spec + 测试/质量门同属“做法 3 薄适配”一个完整交付单元；拆开会出现半成品注入（只有解析器或只有一端适配器）。OpenViking 等外部服务接入留待未来 change（解析器已预留统一 provider 入口）。
