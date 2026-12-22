## Why

`open-agent-creator` 要把 agent 从"一个写死在 `~/.pi/agent/agents/` 下的 md"提升为可移植资产，但仓库里没有一份能照做的规范：记忆该记到哪一层、三端哪里不一样、哪些写法会静默失效，全都只存在于本机 handoff 里，不入库、使用者读不到，于是下一个使用者必然重踏同样的坑。这些坑的共性是**静默失效**——软链了就注入空字符串、超 200 行就被无标记截断、frontmatter 抄错一个字段就零工具，没有任何报错。

本 change 只交付规范与模板，不含可执行脚本，让上述判定与纪律变成仓库里可读、可结构校验的文档。可执行部分由紧随其后的 `agent-memory-tooling` 交付。

## What Changes

- 新增 `references/memory-spec.md`：三级判定决策树、四行自洽校验、两个存储域、目录约定与项目根解析规则、写入两段（scratch → 归并，含覆盖注入块直接追加指示）、提交与冲突规则（两个提交点）、local-only 降级、软链政策。
- 新增 `references/three-end-matrix.md`：pi / Claude Code / OpenCode 的 frontmatter 字段映射表，外加工具名映射表与模型映射表，每行标注证据等级。
- 新增 `templates/agent/` 四件套：canonical 样例、`MEMORY.md` 薄索引骨架、记忆仓 `.gitignore`、插入 agent 正文的记忆段落。
- `SKILL.md` 增补记忆与部署章节并指向两个 references，删除与结论冲突的旧说法。
- 新增 `checks/` 结构检查脚本，把上述文档要求变成可执行的断言。

## Capabilities

### New Capabilities

- `agent-memory`: agent 记忆标准——一条经验属于哪一层、两级存储的物理位置与命名、写入与归并纪律、提交与冲突处理、无远端时的降级、跨 harness 软链的准入条件。

### Modified Capabilities

（无。仓库此前没有 `openspec/specs/` 基线。）

## Impact

- 受影响代码：`skills/open-agent-creator/` 下的文档与模板；无运行时代码。
- 受影响系统：无外部依赖变更；`checks/` 只依赖 POSIX shell。
- 非目标（本 change 不做）：`scripts/memory.sh` 与 `scripts/link.sh`（属 `agent-memory-tooling`）、12 条可移植性 lint（C3）、自我进化闭环（C4）、修改 pi 主包源码。
- 验收口径：`bash checks/run_all.sh` 零退出。
