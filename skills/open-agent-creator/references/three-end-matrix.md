# 三端映射矩阵

本文件固定 pi、Claude Code、OpenCode 三端的 frontmatter 字段映射、工具名映射与模型映射，并给每一行标注证据等级。证据等级只有三档：

- `源码行号 …`：已在本机源码里定位到行号。
- `本机实测`：有可复现的本机实测记录。
- `未验证`：既没有源码行号，也没有本机实测记录。

证据等级按整行取最低档：一行的三端形态里只要有一端没有源码引用或实测记录，整行标 `未验证`。未验证项待实测补证据。

## frontmatter 字段映射表

| 字段 | pi | Claude Code | OpenCode | 证据等级 |
|---|---|---|---|---|
| `name` | 接受，作为 agent 标识 | 接受，作为 agent 标识 | 接受，要求与文件名一致 | 未验证 |
| `description` | 接受 | 接受 | 接受 | 未验证 |
| `tools` | 小写 CSV | 大写 CSV | 只接受 `{tool: bool}` map | 未验证 |
| `permission` | 普通 agent 的未知前言字段静默忽略（`agents.js:780`） | `permission: bash` 使整份文件被拒 | 未验证 | 未验证 |
| `memory` | 单槽 `{scope, path}`，缺 `scope` 或 `path` 即静默关闭记忆（`agent-memory.js:32-61`、`agents.js:2095`） | 原生 `memory` 枚举 `user`/`project`/`local`（2.1.274 实测），以 cwd 为基准且会自建 `.claude/agent-memory/`，已停用（见下）；注入走 `SubagentStart` hook | 无原生记忆（1.18.31 二进制命中 0）；注入走全局插件 `experimental.chat.system.transform` | 本机实测 |
| `model` | 接受 | 接受 | 接受 | 未验证 |
| `mode` | 普通 agent 的未知前言字段静默忽略（`agents.js:780`） | 未验证 | 渲染产物显式写 `mode: subagent` | 未验证 |
| `skills` | 普通 agent 的未知前言字段静默忽略（`agents.js:780`） | 未验证 | 未验证 | 未验证 |
| `targets` | 普通 agent 的未知前言字段静默忽略（`agents.js:780`）；canonical 自用，渲染产物剥掉 | 未知 key 只发遥测 | 未知 key 收进 `options`，作为 `providerOptions` 发往模型 API | 未验证 |

未验证项待实测补证据。

pi 侧的源码行号级事实：

- `memory` 前言字段只有一个槽 `{scope, path}`，`scope` 或 `path` 缺失即静默关闭记忆（`agent-memory.js:32-61`）；只有前言里的 `memory` 被解析（`agents.js:2095`）。
- 普通 agent 文件的未知前言字段静默忽略，只有 builtin override 抛 unknown field（`agents.js:780`）。
- pi 的记忆根、路径段、`MEMORY.md` 三层都拒绝软链（`agent-memory.js:196-213`、`:239-249`）。
- pi 的 agent 定义文件接受软链（`agents.js:1788`）。

`memory` 行的证据与适配器现状：

- pi（源码行号）：`pi-subagents/src/agents/agent-memory.js` 的 `memory: {scope, path}` 缺一即静默关闭记忆；项目级 `<项目>/.pi/agent-memory/<agent>/MEMORY.md`，用户级 `<用户目录>/.pi/agent/agent-memory/<agent>/MEMORY.md`；子会话启动时注入正文→skills→memory；限幅 200 行 / 16KB，超限静默截断；记忆根、路径段、`MEMORY.md` 三层拒绝软链（`O_NOFOLLOW`），失效形态为静默空读取。
- Claude Code 2.1.274（本机实测）：agent frontmatter 的 `memory` 为字符串枚举 `user`/`project`/`local`，自动加载 `<dir>/MEMORY.md`（user `<用户目录>/.claude/agent-memory/<sanitized>/`、project `<cwd>/.claude/agent-memory/<sanitized>/`、local `<cwd>/.claude/agent-memory-local/<sanitized>/`；目录名 sanitize `[^a-zA-Z0-9\-_]` → `-`，空 → `unknown`；上限 200 行 / 25000 bytes；目录以 cwd 为基准）。**停用原生 memory 的原因**：路径与 `memory-spec.md` 的项目级路径不一致、以 cwd 为基准，且会在项目里自建 `.claude/agent-memory/` 形成第二真相源。改用 `SubagentStart` hook：输入 JSON 含 `session_id`/`transcript_path`/`cwd`/`agent_id`/`agent_type`，matcher 按 `agent_type` 正则匹配，exit 0 + stdout `{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"..."}}` 把内容注入该 subagent 上下文；per-agent frontmatter 的 `hooks` 对自身不生效（源码先执行用户级 settings 注册的 `SubagentStart`，之后才注册该 agent 自己的 `hooks`），因此注入走用户级 `<用户目录>/.claude/settings.json` 的 `hooks.SubagentStart` 受管条目。
- OpenCode 1.18.31（本机实测）：二进制中 `agent-memory`/`MEMORY.md`/`agentMemory`/`memoryDir` 命中 0，无原生 agent 记忆。插件系统支持 npm 规格/相对路径/`file://` 与自动发现 `.opencode/plugin(s)/` 下 `*.ts`/`*.js`，全局插件目录 `<用户目录>/.config/opencode/plugins/`；`Plugin = (input, options?) => Promise<Hooks>`，hook 面含 `event`/`chat.message`/`chat.params`/`experimental.chat.system.transform`（参数 `{sessionID, model}`，输出 `{system: string[]}`，每次模型请求触发）；session/message 信息含 `agent` 字段。`experimental.*` 为实验 API，需注明版本风险。
- 三端适配器现状：pi 由原生 `memory` 槽自动注入项目级 `MEMORY.md`；Claude Code 由 `link.sh render` 写入的受管 `SubagentStart` hook（命令 `bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook`）注入；OpenCode 由 `link.sh render` 生成的全局插件 `<用户目录>/.config/opencode/plugins/open-agent-memory.js` 经 `experimental.chat.system.transform` 注入。两端共用解析器副本 `<用户目录>/.config/open-agent-creator/memory-inject.sh`（限幅 200 行 / 16384 字节、项目根以下路径组件软链拒绝、fail-open），产物纳入 `link.sh render/--check` 受管与漂移检查；契约见 `memory-spec.md` 第 9 节。
- 证据等级取最低档：pi 为源码行号级，Claude 与 OpenCode 为本机实测，故 `memory` 行整行标 `本机实测`。

## 工具名映射表

| canonical/pi 工具名 | Claude Code | OpenCode | 证据等级 |
|---|---|---|---|
| `read` | `Read` | `read` | 未验证 |
| `grep` | `Grep` | `grep` | 未验证 |
| `find` | `Glob` | `glob` | 未验证 |
| `ls` | 无独立 ls 工具（未验证） | `list` | 未验证 |
| `edit` | `Edit` | `edit` | 未验证 |
| `write` | `Write` | `write` | 未验证 |
| `bash` | `Bash` | `bash` | 未验证 |

未验证项待实测补证据。

## 模型映射表

| canonical/pi 模型 | Claude Code | OpenCode | 证据等级 |
|---|---|---|---|
| `claude-sonnet-4-5` | `sonnet` | `anthropic/claude-sonnet-4-5` | 未验证 |
| `claude-opus-4-1` | `opus` | `anthropic/claude-opus-4-1` | 未验证 |
| `claude-haiku-4-5` | `haiku` | `anthropic/claude-haiku-4-5` | 未验证 |

未验证项待实测补证据。
