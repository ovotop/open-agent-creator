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
| `memory` | 单槽 `{scope, path}`，缺 `scope` 或 `path` 即静默关闭记忆（`agent-memory.js:32-61`、`agents.js:2095`） | 原生项目级记忆以 cwd 为基准，且允许目录软链 | 无记忆机制 | 未验证 |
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
