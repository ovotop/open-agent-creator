## ADDED Requirements

### Requirement: 记忆目录初始化

系统 SHALL 提供 `memory.sh init` 初始化用户级与项目级记忆目录，路径由显式 `--scope` 参数决定，不靠 cwd 猜测；参数组合非法或环境错误时以退出码 2 退出。

#### Scenario: 用户级无远端初始化
- **WHEN** 执行 `memory.sh init --scope user --agent <name>` 且未给 `--remote`
- **THEN** 在 `$HOME/.pi/agent/agent-memory/<name>` 建立无 remote 的独立 git 工作副本
- **AND** 报告为 local-only 模式

#### Scenario: 用户级带远端克隆
- **WHEN** 执行 `memory.sh init --scope user --agent <name> --remote <url>` 且目标目录不存在
- **THEN** 克隆该远端到用户级记忆路径且 remote 配置正确

#### Scenario: 事后补上远端
- **WHEN** 在本地模式目录上再次执行 `init --scope user --remote <url>`
- **THEN** 该目录转为同步模式（添加 origin 并 fetch）
- **AND** 已有的 `MEMORY.md`、`notes/*`、`scratch.md` 原样保留、不被覆盖

#### Scenario: 重复初始化幂等
- **WHEN** 目录已存在时重复执行 `init`
- **THEN** 同步模式重入零退出（已有 origin 与给定 remote 一致则不变，不一致则改设并 fetch）
- **AND** 未给 `--remote` 的重入零退出并报告当前形态
- **AND** `--scope project` 重入零退出并报告当前形态
- **AND** fetch 失败时退出码 2 且不回滚本地内容

#### Scenario: 项目级初始化不侵入项目配置
- **WHEN** 执行 `memory.sh init --scope project --agent <name>`
- **THEN** 只建立 `<项目>/.pi/agent-memory/<name>/`，不建立任何 Claude 侧路径
- **AND** 默认不修改项目 `.gitignore`
- **AND** 只有显式 `--local` 才把该路径追加进项目 `.gitignore`

#### Scenario: 项目根解析
- **WHEN** `--scope project` 未给 `--project-root`
- **THEN** 从 cwd 往上找最近含项目配置目录或 `.agents` 的祖先目录，到 home 为止（home 本身不是候选，也不越过 home）
- **AND** 找不到时退回最近 git 根；位于 linked worktree 时映射回主 checkout 的同名相对路径
- **AND** 连 git 根也找不到时报错退出 2，不静默落到 cwd

#### Scenario: 非法参数组合拒绝
- **WHEN** 执行 `--remote` 配 `--scope project`、`--local` 配 `--scope user`、或 `--project-root` 配 `--scope user`
- **THEN** 报用法错误并以退出码 2 退出

### Requirement: 记忆同步命令

系统 SHALL 提供 `memory.sh sync` 把用户级记忆目录的未提交变更同步化；同步只支持 `--scope user`，固定顺序为参数与脏检查、pull --rebase --autostash、lint、按需提交、打印 push 命令。

#### Scenario: 有未提交变更且给了提交信息
- **WHEN** 工作区有未提交的记忆变更（`MEMORY.md` 或 `notes/*`）且给出了 `--message <一句话>`
- **THEN** 执行 `git pull --rebase --autostash` 后通过 lint，并恰好产生一次提交
- **AND** 提交信息恰为 `mem(<agent>): <一句话>`
- **AND** stdout 打印 push 命令但不执行推送

#### Scenario: 工作区脏但缺提交信息
- **WHEN** 工作区有未提交的记忆变更但未给 `--message`
- **THEN** 在 pull 之前以退出码 2 退出
- **AND** 不执行 pull、不产生提交

#### Scenario: 工作区干净
- **WHEN** 工作区没有未提交的记忆变更
- **THEN** 不产生提交
- **AND** 仍打印 push 命令

#### Scenario: 本地模式同步
- **WHEN** 记忆目录没有配置 remote
- **THEN** 跳过 pull 与 push 打印，说明当前为本地模式
- **AND** 仍执行 lint，并在给了 `--message` 时提交
- **AND** 工作区脏且缺 `--message` 时仍退出 2；lint 失败时仍退出 1

#### Scenario: 项目级同步被拒绝
- **WHEN** 执行 `memory.sh sync --scope project`
- **THEN** 报用法错误并以退出码 2 退出

### Requirement: 同步冲突中止

系统 SHALL 在同步合并或 autostash 恢复产生冲突时中止流程，保留现场交给人裁决。

#### Scenario: rebase 冲突
- **WHEN** `pull --rebase --autostash` 遇到 rebase 冲突（夹具：remote 已分叉且含冲突提交、工作区脏、调用带 `--message`）
- **THEN** 流程以退出码 2 中止且不产生提交
- **AND** 冲突现场保留在工作区，未提交改动保留在 git stash 并在 stderr 提示位置

#### Scenario: autostash 恢复冲突
- **WHEN** rebase 成功但 autostash 恢复产生冲突
- **THEN** 流程以同样的退出码 2 中止且不产生提交
- **AND** 冲突现场保留在工作区供人裁决，不丢内容

### Requirement: 记忆内容检查

系统 SHALL 提供 `memory.sh lint` 对记忆内容做 8 类违规检查：合规时零退出，逐类违规时报错并退出 1；`--scope both` 任一域目录缺失时退出 2。

#### Scenario: 绝对路径或用户目录缩写
- **WHEN** `MEMORY.md` 或被指针引用的 `notes/*` 中出现绝对路径或以 `~` 开头的路径
- **THEN** lint 报该违规并退出 1

#### Scenario: 以分隔符开头
- **WHEN** `MEMORY.md` 首个非空行是 `---`
- **THEN** lint 报该违规并退出 1

#### Scenario: 超出上限
- **WHEN** `MEMORY.md` 超过 200 行或 16KB
- **THEN** lint 报该违规并退出 1

#### Scenario: 草稿或本地目录未被忽略
- **WHEN** 记忆仓 `.gitignore` 未覆盖 `scratch.md` 或 `local/`
- **THEN** lint 报该违规并退出 1

#### Scenario: 指令性语句
- **WHEN** `MEMORY.md` 中出现“必须”“禁止”“你应该”
- **THEN** lint 报该违规并退出 1

#### Scenario: 疑似密钥
- **WHEN** `MEMORY.md` 或 `notes/*` 命中 `AKIA[0-9A-Z]{16}`、`-----BEGIN … PRIVATE KEY-----`、`sk-[A-Za-z0-9]{16,}`，或 `password`/`secret`/`token`/`api[_-]?key` 后跟 `:` 或 `=` 与非空值（大小写不敏感）
- **THEN** lint 报该违规并退出 1

#### Scenario: 断链指针
- **WHEN** `MEMORY.md` 的 Markdown 链接 `](notes/...)` 指向的目标不存在
- **THEN** lint 报该违规并退出 1

#### Scenario: 软链与根解析错误
- **WHEN** 记忆根、路径任一级或 `MEMORY.md` 任一为软链，或（project 域）解析出的记忆目录不是 pi 会选的那个根
- **THEN** lint 报该违规并退出 1
- **AND** 本条有意严于 pi：pi 只拒绝指向根外的软链，本 lint 把任一级软链都判违规
- **AND** 根解析子检查只对 project 域生效，user 域只查三层软链

#### Scenario: 合规记忆文件
- **WHEN** 记忆内容满足全部规则
- **THEN** lint 零退出

#### Scenario: scope both 缺失域
- **WHEN** 执行 `memory.sh lint --scope both` 且用户级或项目级任一域目录缺失
- **THEN** 按环境错误以退出码 2 退出

### Requirement: 三端渲染

系统 SHALL 提供 `link.sh render` 把 canonical agent 定义渲染为 pi、Claude Code、OpenCode 三端目标文件；canonical 从 `--repo <dir>`（缺省当前目录）的 `agents/*.md` 发现，harness 目录由 `$HOME` 推导。

#### Scenario: 渲染三端目标文件
- **WHEN** 执行 `link.sh render --repo <仓库>`
- **THEN** 在 `$HOME` 下的 pi、Claude、OpenCode 三端 harness 目录各产出目标文件，其中 pi 为指向 canonical 的软链
- **AND** 不创建 `dist/`，不修改 git 索引
- **AND** `memory` 字段只出现在 pi 那份，Claude 那份不含 `memory`

#### Scenario: 单端收窄渲染
- **WHEN** 执行 `link.sh render --harness pi`
- **THEN** 只产出 pi 端文件；`--harness` 缺省为 `all`

#### Scenario: 指定 agent 不存在
- **WHEN** `--agent <name>` 指定的 `<repo>/agents/<name>.md` 不存在
- **THEN** 报错并以退出码 2 退出

### Requirement: targets 收窄与校验

系统 SHALL 按 canonical 前言的 `targets:` 收窄渲染目标，并拒绝非法取值。

#### Scenario: targets 只列 pi
- **WHEN** canonical 声明 `targets: [pi]`
- **THEN** 只产出 pi 软链，另两端不产出文件
- **AND** OpenCode 产物中不含 `targets:` 与 `memory` 字段

#### Scenario: targets 取值非法
- **WHEN** canonical 的 `targets:` 含非 `pi`/`claude`/`opencode` 的值，或为空列表
- **THEN** 报错并以退出码 2 退出，不静默按三端渲染

### Requirement: 三端漂移检查

系统 SHALL 通过 `link.sh --check` 比对“现在渲染会得到什么”与“磁盘上那一份”。

#### Scenario: 漂移时输出双向 diff
- **WHEN** 磁盘上的目标文件缺失、多余或内容与渲染结果不同
- **THEN** `--check` 输出双向 diff 并以退出码 1 退出
- **AND** 三类差异（缺文件 / 多文件 / 内容不同）均被报告

#### Scenario: 一致时静默
- **WHEN** 磁盘上的目标文件与渲染结果完全一致
- **THEN** `--check` 零退出且无输出

#### Scenario: 目标 harness 不存在
- **WHEN** 目标 harness 的运行目录不存在
- **THEN** 跳过该端并说明原因，不算漂移

#### Scenario: 软链悬空或目标不符
- **WHEN** pi 目标文件被改为悬空软链或解析出的目标与预期不一致
- **THEN** 判为内容不同（漂移）并以退出码 1 退出，不允许仅按链接目标字符串比对而静默通过

### Requirement: 渲染报告与生成物判据

系统 SHALL 通过 `link.sh --check --report` 输出每个 agent 的渲染耗时与 token 估算，并在达到阈值时提醒重新评估是否提交生成物。

#### Scenario: 报告输出耗时与 token 估算
- **WHEN** 执行 `link.sh --check --report`
- **THEN** 输出每个 agent 的渲染耗时与 token 估算，估算值为 `floor(渲染产物字节数 / 4)` 且标明是估算值

#### Scenario: 达到阈值打印告警
- **WHEN** 单 agent 耗时 ≥ 30s 或估算 token ≥ 500
- **THEN** 额外打印“考虑改为提交生成物”的告警
