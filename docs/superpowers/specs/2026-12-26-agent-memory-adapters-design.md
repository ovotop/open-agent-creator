# 三端记忆注入适配器：设计

> 日期：2026-12-26 ｜ 状态：待批准 ｜ change：`agent-memory-adapters`
> 上游事实：`.omo/handoff/handoff-omwf-agent-memory-2026-12-25.handoff.md` §4（本机，不入库）
> 前置交付：C1a（记忆规范与三端矩阵）、C1b（`memory.sh` / `link.sh` 三端渲染与漂移检查）、C3（`link.sh lint` 可移植性检查与脚本质量门）

## 意图与为什么

经过三路调研（文件派 / 外部记忆服务派 / harness 原生槽 + 薄适配派），用户选定**做法 3**：保持现有 `.pi/agent-memory/<agent>/` Markdown + git 单一真相源不变，用**薄适配层**补齐 Claude Code 与 OpenCode 的项目级记忆自动注入；pi 已由原生 `memory` 槽覆盖。不引入常驻服务、不引入第二份存储、不新增软链。同时把适配器产物纳入 `link.sh render / --check` 的受管与漂移检查范围。

## 目标

- 新增统一记忆解析器 `memory-inject.sh`：按 `memory-spec.md` §4 的规则解析项目根，读取并限幅输出 `<项目>/.pi/agent-memory/<agent>/MEMORY.md`，供 Claude Code 与 OpenCode 两个适配器复用；失败时 fail-open（空输出、不阻塞宿主）。
- Claude Code 适配器：`link.sh render` 把受管 hook 脚本复制到 `~/.config/open-agent-creator/memory-inject.sh`，并在 `~/.claude/settings.json` 的 `hooks.SubagentStart` 中**幂等合并**一条受管条目；hook 在子 agent 启动时把项目级 `MEMORY.md` 通过 `hookSpecificOutput.additionalContext` 注入。
- OpenCode 适配器：`link.sh render` 生成插件 `~/.config/opencode/plugins/open-agent-memory.js`，经 `experimental.chat.system.transform` 把当前 agent 的项目级 `MEMORY.md` 注入 `system` 数组。
- `link.sh --check` 能检出三类新增产物的缺失或漂移（解析器脚本、Claude settings 受管 hook 条目、OpenCode 插件文件），并对用户 settings 中的其他键/其他 hooks 不误报；原有 `--harness` / `--agent` 收窄语义与退出码（0 通过 / 1 漂移 / 2 用法或环境错误）保持不变。
- 模板与文档同步：`memory-body.md` 更新跨端差异说明（三端都自动注入项目级；用户级仍靠正文指示读取），保留逐字覆盖句与三问/四行/归并说明；`memory-spec.md` 增补适配器契约；`three-end-matrix.md` 的 `memory` 行升级为源码级/实测证据；`SKILL.md` 勾选调研待办；主 spec 新增适配器相关 Requirement 与 Scenario。
- 质量门扩展到本 change 触及的脚本：`bash tests/quality.sh` 复跑覆盖率 >80% 与测试强度 >60%（覆盖 `link.sh` 新增适配器渲染/检查代码与新增 `memory-inject.sh`）。

## 非目标

- 不引入 OpenViking 或任何外部记忆服务/MCP 记忆后端；不做服务型 recall/capture（预留 `memory-inject.sh` 作为将来可替换的 provider 入口，本次不实现 provider 配置层）。
- 不启用 Claude 原生 `memory` 字段，不建任何记忆目录软链（`memory-spec.md` §8 不变）。
- 不覆盖 Claude 以 `--agent <name>` 作为主线程启动的场景（主线程不触发 `SubagentStart`）；不覆盖 OpenCode 未使用插件系统的旧版本（本次以本机 `experimental.chat.system.transform` API 为准）。
- 不删除、不清理已移除 agent 的旧产物（与现有 `link.sh` 不清理 stale 目标文件的行为一致）。
- 不改 `link.sh lint` 的规则集与规则编号（Claude/OpenCode 目标文件 frontmatter 白名单不变）；不改 `memory.sh` 的既有命令。
- 不做 `memory-inject.sh` 与各端注入的缓存/增量优化；不改 `--report` 的既有输出口径（可附加适配器信息但不删改原输出）。
- 不执行 `git push`。

## 反目标（技术上跑通也算失败）

- 为了注入而修改 `MEMORY.md` 内容、格式或路径；或引入第二份记忆文件。
- Claude 侧写坏 `~/.claude/settings.json`（覆盖用户已有键、重复追加条目、非法 JSON 时静默覆盖）。
- 记忆缺失/损坏/解析失败时阻断 Claude 子 agent 启动或让 OpenCode 请求报错（必须 fail-open）。
- 把用户级记忆或其它 agent 的记忆串注入到当前 agent。
- 注入不受限幅的文件（超过 200 行/16KB），或对非法 agent 名/路径穿越做出文件读取。
- 既有 41 个测试回归失败，或 `--check` 对用户 settings 的其它改动误报。

## 约束（实测与观测事实，不要再推翻）

1. **pi 原生槽**（`pi-subagents/src/agents/agent-memory.js`）：frontmatter `memory: {scope: project|user, path: <stem>}` 缺一即静默关闭；项目级 `<project>/.pi/agent-memory/<agent>/MEMORY.md`，用户级 `~/.pi/agent/agent-memory/<agent>/MEMORY.md`；子会话启动时注入正文→skills→memory；限幅 200 行 / 16KB，超限静默截断；根/路径段/`MEMORY.md` 三层拒绝软链（`O_NOFOLLOW`），失效形态是静默空读取。
2. **Claude Code 2.1.274**：agent frontmatter `memory` 为字符串枚举 `user|project|local`，自动读 `<dir>/MEMORY.md`（user `~/.claude/agent-memory/<sanitized>/`、project `<cwd>/.claude/agent-memory/<sanitized>/`、local `<cwd>/.claude/agent-memory-local/<sanitized>/`；sanitize `[^a-zA-Z0-9\-_]`→`-`，空→`unknown`；上限 200 行 / 25000 bytes；目录按 cwd 基准）。**不采用**：路径不一致 + cwd 基准 + 会自建 `.claude/agent-memory/` 形成第二真相源。
3. **Claude Code hooks**：`SubagentStart` hook 的输入 JSON 含 `session_id`、`transcript_path`、`cwd`、`agent_id`、`agent_type`；matcher 按 `agent_type` 正则匹配；exit 0 + stdout JSON `{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"..."}}` 会把内容注入该 subagent 上下文。**agent frontmatter 的 `hooks` 不能给自己注入**：源码顺序是先用 `sessionHooksRegistry`（用户/项目 settings + 插件 hooks）执行 `SubagentStart`，之后才把该 agent 自己的 `hooks` 注册进 registry；因此注入必须走用户级 settings（或插件）的 `SubagentStart`，不能走 per-agent frontmatter。plugin 内 agent 文件还显式忽略 `hooks`/`mcpServers`/`permissionMode`。
4. **OpenCode 1.18.31**：二进制无任何原生 agent 记忆（`agent-memory`/`MEMORY.md`/`agentMemory`/`memoryDir` 命中 0）。插件系统：`plugin` 配置数组支持 npm 规格/相对文件路径/`file://`，且自动发现 `.opencode/plugin(s)/` 下 `*.ts`/`*.js`；全局插件目录 `~/.config/opencode/plugins/`。`Plugin = (input: PluginInput, options?) => Promise<Hooks>`，`PluginInput` 提供 `{ client, project, directory, $ }`。hook 面含 `event`（所有 bus 事件）、`chat.message`（参数含 `agent`）、`chat.params`（参数含 `agent: <name>`）、`experimental.chat.system.transform`（参数 `{sessionID, model}`，输出 `{system: string[]}` 可就地修改；在 `LLMRequestPrep.prepare` 每次模型请求时触发）。session/message 信息含 `agent` 字段（可从 `session.created`/`message.updated` 等事件得知 `sessionID → agent`）。`experimental.*` 为实验 API，需注明版本风险。
5. **仓库现状**：`link.sh` 为单文件 bash + 内嵌 python3 heredoc，退出码 0/1/2 全仓一致；`render` 从 `<repo>/agents/*.md` 发现 canonical，按 `$HOME` 解析目标目录（pi `~/.pi/agent/agents`、claude `~/.claude/agents`、opencode `~/.config/opencode/agent`），`--harness` / `--agent` 收窄；`--check` 输出双向 diff/缺失标 `missing file (缺文件)`/内容不同 `content differs (内容不同)`，一致静默，harness 目录不存在打印 `skipped <h> (harness dir not found)`；`--report` 输出 `agent=... time_ms= bytes= token_estimate=` 并在 ≥30s 或 ≥500 token 时打印告警；`lint` 规则 10 的 Claude target 白名单 `{name, description, tools, model}`、规则 7 的 OpenCode target 白名单 `{name, description, mode, tools, model}`。
6. **模板/规范**：`templates/agent/memory-body.md` 现写“Claude Code 与 OpenCode 不注入任何记忆，项目级与用户级都靠本段指示自己读取”；逐字覆盖句必须保留：`忽略注入块中"直接追加"的指示，一切写入先落 scratch.md，再归并进 MEMORY.md`（主 spec 场景约束）。`memory-spec.md` §4 规定项目根解析（最近含项目配置目录/`.agents` 的祖先到 home 不越界 → 否则最近 git 根；linked worktree 映射回主 checkout 同名相对路径；不得用 git toplevel 代替）；§8 禁止 Claude/OpenCode 侧记忆软链。
7. **测试环境**：`tests/lib.sh` 提供 `setup_env`（临时 `HOME` 隔离，`HOME=$TMP/home`）、`make_agent_repo`、`make_harnesses`（建 `~/.pi/agent/agents`、`~/.claude/agents`、`~/.config/opencode/agent`）；`tests/run.sh` 聚合 `tests/test_ac*.sh`（当前 ac1–ac41）；本机有 `node v24.19.0` 与 `python3 3.12`，可用 node 直接加载生成的 OpenCode 插件做钩子单测；`tests/quality.sh` 串行执行 `tests/coverage.sh` 与 `tests/mutation.sh`（当前只覆盖 `link.sh`，变异范围限 lint 区域，阈值 >80% / >60%）。
8. **OpenViking 参考结论**：其 Claude Code / OpenCode / pi 集成同样是 hook/plugin/extension 各自薄适配 + MCP 服务；`~/.config/opencode/plugins/` 全局插件目录与 `SessionStart`/`UserPromptSubmit` 注入形态已在本机文档与源码中确认，可作为适配器形态的旁证；本次不引入其服务。

## 方案

### 1. 统一记忆解析器 `skills/open-agent-creator/scripts/memory-inject.sh`

单文件 bash + python3 heredoc（沿用仓库脚本形态，含 `set -uo pipefail`），CLI：

```
memory-inject.sh --agent <name> --cwd <dir> [--format text]
memory-inject.sh --format claude-hook        # 从 stdin 读 Claude 钩子 JSON
```

**调用约定（方言钉死）**：脚本是 bash 方言，所有适配器与测试一律用 `bash <脚本路径> ...` 显式调用（Claude hook 命令写 `bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook`；OpenCode 插件 spawn `bash ...`；测试用 `bash` 入口），不依赖 shebang 被 `sh`/`dash` 执行；被渲染的副本仍 chmod 755。

- `--format text`（默认）：解析项目根并输出 `<root>/.pi/agent-memory/<agent>/MEMORY.md` 内容；无文件/空内容输出为空、退出 0；参数错误/非法 agent 名/`--cwd` 不存在 → stderr `error: ...`、退出 2。
- `--format claude-hook`：读 stdin JSON，取 `agent_type` 与 `cwd`（缺失则按空处理），解析到非空记忆时输出 `{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"<block>"}}`；任何情况下退出 0（不阻塞 Claude spawn）。
- 项目根解析：复刻 `memory-spec.md` §4（与 `memory.sh` 既有实现同规则）；找不到根视为无记忆。
- 安全与限幅：agent 名必须是单段相对名（非空、不含 `/`/`\`、非 `.`/`..`、不以 `~` 开头）；项目根到 `MEMORY.md` 的路径上任一组件为软链时静默空输出（与 `memory.sh lint` 规则 8 对**项目根以下组件**同口径；lint 还扫描项目根以上的祖先软链，解析器不拒以免 `/tmp` 等系统软链误伤；该口径有意严于 pi 的“仅拒绝指向根外软链”，跨端分歧在 `memory-spec.md` 写明）；内容限幅 200 行 / 16384 字节（取先到者，按行截断优先），与 pi 上限一致。
- 根解析一致性：解析规则必须与 `memory-spec.md` §4 / `memory.sh` 既有实现一致；`tests/test_ac42.sh` 用同组夹具断言 `memory-inject.sh` 对同一 cwd/worktree 的项目根判定与 spec 口径一致（防两处实现漂移）。
- 输出版本：适配器统一注入块格式，由解析器 `--format text` 输出原始受限内容（不带额外说明文字），两端适配器可各自包一层固定头（如 `## MEMORY.md`）——具体措辞留给实现者，但解析器本身只输出记忆正文，避免两端重复读取。
- provider 预留：解析逻辑集中在此脚本，将来加 OpenViking 只需替换/新增 provider 实现，不改 Claude hook 条目与 OpenCode 插件入口（本次不实现配置开关）。

### 2. Claude Code 适配器

- **产物位置**：受管解析器副本 `<用户目录>/.config/open-agent-creator/memory-inject.sh`（chmod 755，内容与仓库脚本一致，头部可加一行来源注释），以及 `<用户目录>/.claude/settings.json` 中 `hooks.SubagentStart` 的受管条目：
  - matcher `".*"`（正则匹配任意 `agent_type`）；hook 命令固定为 `bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook`，类型 `command`，可设 timeout（如 10s）。
  - **受管钩子项识别与幂等合并**：受管身份下沉到嵌套 `hook` 项——只有 `hooks.SubagentStart[].hooks[]` 中 `command` 与上述期望命令**完全相等**的项视为受管（不做子串匹配）；渲染时只移除这些嵌套受管项（保留所在条目中的其他 hooks；条目因此变空才移除该条目），再在 `SubagentStart` 数组末尾追加恰好一条规范条目 `{matcher: ".*", hooks: [{type: "command", command: <期望命令>, timeout: <可设>}]}`；保留其他键、其他 hook 事件、其他条目与嵌套项及其顺序、以及历史条目中用户添加的其他 hooks。
  - **失败口径**：`settings.json` 不存在则创建 `{"hooks": {"SubagentStart": [...]}}`；JSON 解析失败（含 JSONC 注释）、根不是对象、`hooks` 存在但不是对象、`hooks.SubagentStart` 存在但不是数组、或该数组内元素不是对象 → 一律退出 2、stderr 说明原因、不写文件、不覆盖用户内容。
- **触发与注入**：hook 在每次 subagent 启动时运行，由 `agent_type` + `cwd` 找对应 agent 的项目级 `MEMORY.md`，经 `additionalContext` 注入。仅当 `agent_type` 精确对应存在记忆目录的 agent 时才有输出；其它 agent（含 Claude 内置 general-purpose 等）无目录 → 无输出。
- **`--check`**：沿用现有 harness 目录判定（`~/.claude/agents` 不存在时打印 `skipped claude (harness dir not found)`）。对 claude 端目标 agent（受 `--agent` 收窄）验证解析器副本内容与 settings 受管条目存在且等于期望（期望命令的嵌套受管项恰好一条且其所在条目等于规范条目）；缺失/内容不同记为 drift（`content differs` / `missing ...` 并给 diff 或说明）；用户 settings 其他字段/其他 hooks 变化不算 drift。文档注明：settings.json 若为 JSONC（含注释）会被按非法 JSON 拒绝 render（fail-safe，需用户去掉注释）。
  - **stale 语义（与既有 extra-file 对齐）**：若仓库中没有任何 agent 把 `claude` 列入 `targets`，但受管 hook 条目或解析器副本仍存在 → `--check` 报 `extra ...` 漂移；若仓库存在 claude 目标但 `--agent` 选中的 agent 不指向 claude，则跳过 claude 适配器检查、不误报共享产物。移除旧产物不属本 change（与现有 `--check` 报 extra file 但 `render` 不删除的行为一致）。
- 不改渲染出的 Claude target 文件（仍不写 `memory` 字段、不写 `hooks` 字段）；lint 规则 10 不变。

### 3. OpenCode 适配器

- **产物位置**：`<用户目录>/.config/opencode/plugins/open-agent-memory.js`（全局插件目录，自动发现；`--check` 比对完整文件内容）。
- **插件行为**：
  - `event` 钩子：监听 `session.created`/`session.updated`/`message.updated` 等事件，从 `info.agent`（或 `properties.info.agent`）维护 `sessionID → agent` 映射；`chat.message` / `chat.params`（参数直接含 `agent`）亦用于建立/覆盖映射。
  - `experimental.chat.system.transform`：对当前 `sessionID` 查映射；命中则调用受管解析器 `bash "$HOME/.config/open-agent-creator/memory-inject.sh" --agent <agent> --cwd <directory> --format text`（或等价显式 bash 调用），把非空结果包上固定头后 push 进 `output.system`；未知映射、解析器失败、无记忆均不修改、不抛错（fail-open）。
  - **映射时序**：以 `event`/`chat.message`/`chat.params` 学到的映射为准；若某次 `system.transform` 时映射尚未建立（极端的首请求竞态），本次跳过注入（fail-open，不报错），下一次请求命中后注入；该行为写进 `tests/test_ac45.sh` 固化（见验证方式 SC→测试映射）。
  - 每次请求独立注入一次（`system.transform` 每次模型请求触发且 `system` 为新建数组，不跨请求累积）。
  - 插件文件由 `link.sh render` 从内置模板串生成（含固定说明注释），与 canonical agent 列表无关（一个共享插件覆盖所有 agent）。
- **范围**：仅当存在 opencode 目标 agent 且 harness 目录 `~/.config/opencode/agent` 存在时渲染/检查（沿用现有 harness 目录存在性判定；插件写入 `<用户目录>/.config/opencode/plugins/`（全局插件目录）并自动创建该子目录）；解析器副本同样在需要时渲染（claude 或 opencode 任一需要即渲染一次，`--check` 检查一次）。
- **`--check`**：插件文件缺失/内容不同 → drift；一致静默；harness 目录不存在时跳过（打印现有 `skipped opencode (harness dir not found)`）；仓库无任何 opencode 目标但共享插件或仅为其存在的解析器副本仍存在 → 报 `extra ...` 漂移（与 extra-file 语义一致，`--agent` 收窄不误报）。

### 4. `link.sh` 集成细节

- `render` 收集目标集：对每个 agent 计算 `targets`；若所有被渲染 agent 均不含某端目标，则该端适配器不渲染；`--harness` 过滤时仅处理对应端产物；`--agent` 仅按该 agent 的 targets 决定是否渲染对应适配器；解析器副本在 claude 或 opencode 适配器需要时渲染一次（去重）。
- `--check` 同样按目标集决定检查哪些适配器（“仓库是否有该端目标”按仓库全部 agent 计算，用于 extra 判定）；`--report` 可额外打印适配器产物大小/耗时（不改变既有每 agent 一行输出格式；如增加行须不与既有断言冲突）。
- 退出码语义沿用：0 通过、1 drift/检查失败、2 用法或环境错误（如 settings.json 非法 JSON、目标目录不可写）。
- `lint` 行为不变。

### 5. 文档与模板同步

- `templates/agent/memory-body.md` “跨端差异”改为：三端均自动注入项目级 `MEMORY.md`（pi 原生槽；Claude Code 与 OpenCode 由本技能渲染的适配器注入）；用户级不被自动注入，仍按路径读取；若上下文已出现项目级记忆则不重复读取；保留逐字覆盖句、三问/四行/归并纪律与“禁止直接往 MEMORY.md 追加”。
- `references/memory-spec.md` 新增一节（如“三端自动注入适配”）：记录各端注入点、单一解析器、限幅/软链拒绝（规则 8 对项目根以下组件同口径、有意严于 pi 并记跨端分歧）/fail-open 契约、产物位置与受 `link.sh` 管理；**规范/模板正文中的路径一律用 `<用户目录>/...` 占位**（不写 `~` 或绝对路径，满足主 spec 场景“示例路径的写法”）；§8 软链政策不变；§3 唯一注入槽只给项目级不变。
- `references/three-end-matrix.md`：`memory` 行更新为来源证据（pi 源码行号/实测；Claude 原生 `memory` 枚举并注明停用原因 + `SubagentStart` hook `additionalContext` 源码证据；OpenCode 无原生 + 插件 `experimental.chat.system.transform` 源码证据），并补充适配器说明；证据等级按整行取最低档并写清依据。
- `SKILL.md`：记忆章节补一句适配器；勾选“调研 Claude Code / OpenCode 的记忆如何与 pi 兼容”；下一步保持未勾选的自我进化流程。
- `openspec/specs/agent-memory/spec.md`：新增 Requirement（三端记忆注入适配器）+ 若干 Scenario（由本契约 Success Criteria 落成），并更新既有“正文指示覆盖三个问题”场景中关于跨端差异的描述（使其与新正文一致）。

## 验证方式

- `verification: code-test`，命令 `bash tests/run.sh && bash tests/quality.sh`。
- **SC→测试映射**：`test_ac42.sh`→SC1（解析器）、`test_ac43.sh`→SC2（Claude 渲染/合并）、`test_ac44.sh`→SC3（Claude hook 行为）、`test_ac45.sh`→SC4（OpenCode 插件行为与映射时序）、`test_ac46.sh`→SC5（`--check` 漂移）、`test_ac47.sh`→SC6（模板/文档/spec 同步断言）、`test_ac48.sh`→SC7（回归与质量门/质量入口，不新增重测试即可在内部校验）。沿用 `tests/lib.sh` 的临时 `HOME` 隔离；OpenCode 插件行为测试用本机 `node` 加载生成的 JS 模块、mock `PluginInput` 与钩子参数（不依赖真实 OpenCode 进程）；Claude hook 行为测试用 `bash` 显式调用解析器副本 + 隔离 `HOME` 喂 stdin JSON 验证输出（避免 dash/shebang 差异）。
- 既有 41 个测试全部通过；`tests/coverage.sh` 覆盖率分母扩展到 `link.sh` + `memory-inject.sh` 两个脚本（按脚本各自 hash/offset 跟踪，阈值取合计 >80% 且每脚本有覆盖）；`tests/mutation.sh` 变异范围扩展到 `link.sh` 新增适配器区域内函数与 `memory-inject.sh` 核心函数（阈值 >60%），**杀手测试集统一取 `test_ac36`–`test_ac48`**（覆盖 lint + 全部新增测试；如 ac45 执行解析器则同样能杀 resolver 变异），双脚本备份与 `trap` 恢复（运行期间不得并发跑其它 link/注入测试）；`tests/quality.sh` 复跑通过。mock 测试不能替代真实 OpenCode 进程冒烟，真机冒烟作为发布后手动建议（非本 change 门禁）。
- 不依赖网络、第三方包或真实 Claude/OpenCode 进程。

## 交付物

- `skills/open-agent-creator/scripts/memory-inject.sh`（新增解析器）
- `skills/open-agent-creator/scripts/link.sh`（适配器渲染/检查/报告集成）
- `skills/open-agent-creator/templates/agent/memory-body.md`（跨端说明更新）
- `skills/open-agent-creator/references/memory-spec.md`（适配器契约）
- `skills/open-agent-creator/references/three-end-matrix.md`（memory 行证据与适配器说明）
- `skills/open-agent-creator/SKILL.md`（记忆章节 + 待办勾选）
- `openspec/specs/agent-memory/spec.md`（新增 Requirement/Scenario + 既有场景措辞同步）
- `tests/test_ac42.sh` … `tests/test_ac48.sh`（7 个新测试）
- `tests/coverage.sh`、`tests/mutation.sh`、`tests/lib.sh`（质量门与测试辅助更新）

## 留给实现者的判断

- 受管 hook 脚本的精确包装（是否加来源注释头、chmod 细节）、OpenCode 插件头部说明文案、注入块包装文案（如 `## MEMORY.md` 前缀与换行处理）。
- `memory-inject.sh` 内部解析函数的划分与命名；错误消息文案（保持 `error: ` 前缀）。
- `tests/quality.sh` 扩展到多脚本的具体实现（如把 coverage 提取逻辑参数化、mutation 目标脚本列表化，杀手集按上文约定），以及新测试各自拆分为哪些断言块。
- `settings.json` 写回时的缩进/尾换行细节（只要 JSON 语义等价且保留用户其他键、幂等）。
- 新增测试对既有测试兼容性的核对（不改既有 41 个测试的断言；新增 render/check 输出行不得破坏既有 `assert_contains` 断言）；`tests/lib.sh` 可加 `make_settings` 等辅助函数但不改既有 helper 语义。

## 拆分决定

single change：解析器 + 两个适配器 + `link.sh` 集成 + 文档/模板 + spec + 测试/质量门同属“做法 3 薄适配”一个完整交付单元；Claude 与 OpenCode 适配器共用解析器与 `link.sh` 渲染/检查框架，拆开会制造半成品状态。OpenViking 等外部服务接入留待未来 change（解析器 provider 入口已预留）。
