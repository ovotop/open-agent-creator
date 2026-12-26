## ADDED Requirements

### Requirement: 三端记忆注入适配器

系统 SHALL 为 Claude Code 与 OpenCode 渲染受管的记忆注入适配器，并复用统一解析器 `memory-inject.sh` 把项目级 `<项目>/.pi/agent-memory/<agent>/MEMORY.md`（限幅 200 行 / 16384 字节，拒绝路径软链）自动注入；适配器产物纳入 `link.sh render/--check` 受管与漂移检查，失败时一律 fail-open 不阻塞宿主。

#### Scenario: 统一解析器的读取与限幅

- **WHEN** 以 `bash memory-inject.sh --agent <name> --cwd <dir>`（`--format text`，默认）调用解析器
- **THEN** 按 `memory-spec.md` §4 解析项目根（最近含项目配置目录/`.agents` 祖先到 home 不越界 → 否则最近 git 根；linked worktree 映射回主 checkout 同名相对路径）并读取 `<root>/.pi/agent-memory/<agent>/MEMORY.md`，输出限幅 200 行 / 16384 字节（取先到者）的记忆正文
- **AND** 文件缺失或为空时输出为空且退出 0；非法 agent 名（空、含 `/` 或 `\`、`.`、`..`、`~` 前缀）、`--cwd` 不存在或未知参数退出 2
- **AND** 项目根到 `MEMORY.md` 的路径上任一组件为软链时静默空输出退出 0（与 `memory.sh lint` 规则 8 对根以下组件同口径，有意严于 pi）

#### Scenario: Claude 适配器渲染与幂等合并

- **WHEN** 存在 claude 或 opencode 目标 agent 时执行 `link.sh render`
- **THEN** 写入可执行的解析器副本 `<用户目录>/.config/open-agent-creator/memory-inject.sh`（两端任一需要即写一次，去重）；当存在 claude 目标 agent 时，在 `<用户目录>/.claude/settings.json` 的 `hooks.SubagentStart` 中做嵌套 hook 项级幂等合并：仅 `hooks[].command` 与期望命令 `bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook` 完全相等的嵌套项视为受管并移除，随后追加恰好一条规范条目 `{matcher: ".*", hooks: [{type: "command", command: <期望命令>}]}`
- **AND** 保留用户已有其他键、其他 hooks、其他条目及混合条目中用户的其它 hooks；重复 render 不产生重复受管条目
- **AND** `settings.json` 缺失则创建；JSON 解析失败（含 JSONC 注释）、根非对象、`hooks` 非对象、`SubagentStart` 非数组或数组元素非对象时退出 2 且不写文件
- **AND** 渲染出的 Claude target 文件 frontmatter 不新增 `memory`/`hooks` 字段（lint 规则 10 白名单不变）

#### Scenario: Claude 子 agent 启动注入与 fail-open

- **WHEN** 以 `bash memory-inject.sh --format claude-hook` 调用并从 stdin 收到含 `agent_type` 与 `cwd` 的 hook JSON
- **THEN** 对应项目级 `MEMORY.md` 非空时输出 `{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"..."}}` 并退出 0
- **AND** 无记忆、输入缺失或任何异常时无输出且退出 0（该模式永不非零退出，不阻塞 Claude 子 agent 启动）

#### Scenario: OpenCode 插件注入与映射时序

- **WHEN** 存在 opencode 目标 agent 且 harness 目录存在（否则沿用 `skipped opencode (harness dir not found)`）时执行 `link.sh render`
- **THEN** 生成插件 `<用户目录>/.config/opencode/plugins/open-agent-memory.js`（opencode-only 仓库同样部署解析器副本）；用 node 加载该模块并 mock `PluginInput` 后，插件经 `event` / `chat.message` / `chat.params` 学到 `sessionID → agent` 映射，在 `experimental.chat.system.transform` 中显式 `bash` 调用解析器并把非空结果注入 `system` 数组
- **AND** 每次请求只注入一次（不跨请求累积）；未知 session（含首个竞态请求尚未建立映射）、无记忆或解析器失败时不修改 `system`、不抛错（fail-open）
- **AND** 映射建立后同一 session 的下一次请求能注入该 agent 的项目级 `MEMORY.md`

#### Scenario: 适配器产物漂移检查

- **WHEN** 执行 `link.sh --check`（可带 `--harness` / `--agent` 收窄）
- **THEN** 解析器副本、Claude settings 受管 hook 条目、OpenCode 插件文件缺失或内容被改时退出 1 并输出具体漂移说明；三者一致时静默退出 0
- **AND** 用户 settings 其他键或其他 hooks 的改动不误报；harness 目录不存在时沿用 `skipped <h> (harness dir not found)`（claude 看 `<用户目录>/.claude/agents`、opencode 看 `<用户目录>/.config/opencode/agent`）
- **AND** 仓库中没有任何某端目标但对应适配器产物仍存在时按 extra 语义报漂移；`--agent` 收窄时不误报仓库共享产物；`--harness` 与 `--agent` 收窄语义保持正确

#### Scenario: 模板与文档同步

- **WHEN** 检查交付的模板与规范文档
- **THEN** `templates/agent/memory-body.md` 的跨端说明为“三端均自动注入项目级、用户级仍按路径读取”，并保留逐字覆盖句与三问/四行/归并纪律
- **AND** `references/memory-spec.md` 增补三端自动注入适配契约（§3 唯一注入槽与 §8 软链政策不变，路径示例用 `<用户目录>/...` 占位）；`references/three-end-matrix.md` 的 `memory` 行给出源码级/实测证据与停用原生 memory 的原因；`SKILL.md` 勾选调研待办并补适配器摘要；主 spec 新增本 Requirement 且既有跨端说明场景与模板措辞一致

### Requirement: 记忆注入适配器的质量门

系统 SHALL 让 `tests/quality.sh` 的质量门覆盖本 change 触及的脚本：`link.sh` 新增适配器渲染/检查区域与 `memory-inject.sh` 的合计行覆盖率 > 80%、变异测试强度 > 60%，任一项不达标非零退出。

#### Scenario: 双脚本覆盖率与测试强度达标

- **WHEN** 执行 `bash tests/run.sh && bash tests/quality.sh`
- **THEN** `tests/run.sh` 全绿（既有 41 个 + 新增 ac42–ac48，不改既有断言）
- **AND** `tests/coverage.sh` 按脚本各自 hash/offset 跟踪 `link.sh` 与 `memory-inject.sh` 并断言合计行覆盖率 > 80%，`tests/mutation.sh` 变异覆盖 `link.sh` 新增适配器区域与 `memory-inject.sh` 核心函数并断言强度 > 60%（杀手测试集统一取 ac36–ac48，双脚本有备份与 `trap` 恢复）
- **AND** 输出实测数值；任一不达标退出 1，全过退出 0
