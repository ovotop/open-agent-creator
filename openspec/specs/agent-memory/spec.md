# agent-memory Specification

## Purpose
定义 agent 记忆的归属判定、物理布局与读写纪律，使一条经验能被唯一地安置到项目级、用户级或设备级，并按可 review、可回滚、可跨设备恢复的方式持久化。

## Requirements

### Requirement: 每条记忆归属唯一
系统 SHALL 提供一个有序的判定流程，把一个记忆候选映射到恰好一个存储层：设备级、项目级或用户级，且不得同时归属两层。

#### Scenario: 换机器就不成立的经验
- **WHEN** 一条经验的内容依赖本机路径、本机安装位置或本机账号
- **THEN** 它归入设备级
- **AND** 它不写入任何 `MEMORY.md`

#### Scenario: 换仓库就不成立的经验
- **WHEN** 一条经验在换一台机器后仍成立、但换一个代码仓库后不成立
- **THEN** 它归入项目级

#### Scenario: 换仓库仍成立的经验
- **WHEN** 一条经验在换机器与换仓库后都成立
- **THEN** 它归入用户级

#### Scenario: 同时像两层的经验
- **WHEN** 一条候选同时包含项目级事实与用户级偏好
- **THEN** 它被拆成两条分别归属
- **AND** 不得用加权评分合并判定

#### Scenario: 落层后的自洽校验
- **WHEN** 一条候选已判定归属某一层
- **THEN** 用四行核对它的内容、受众、共享方式与生命周期是否都与该层一致
- **AND** 任一行不自洽时，结果是拆成两条而不是改判到另一层

### Requirement: 两个存储域互不重叠
系统 SHALL 把项目级与用户级记忆存放在两个互不重叠的物理位置，同一条经验只存在于其中一处。

#### Scenario: 项目级记忆的位置
- **WHEN** 为某个 agent 建立项目级记忆
- **THEN** 内容位于项目仓库内的 `.pi/agent-memory/<agent>/`
- **AND** 该目录被项目仓库跟踪即表示与协作者共享，被 git 忽略即表示仅本地

#### Scenario: 用户级记忆的位置
- **WHEN** 为某个 agent 建立用户级记忆
- **THEN** 内容位于用户目录下的 `agent-memory/<agent>/`
- **AND** 该目录本身是一个独立的 git 工作副本，远端地址只存在于它自己的 git 配置中
- **AND** agent 定义仓库中不包含任何该远端的默认值

#### Scenario: 项目根的解析
- **WHEN** 为某个 agent 解析项目级记忆的仓库根
- **THEN** 从当前目录往上找最近一个含项目配置目录或 `.agents` 的祖先目录，到 home 为止（home 本身不是候选，也不越过 home 向上找），找不到才退回最近 git 根
- **AND** 位于 linked worktree 时映射回主 checkout 的同名相对路径
- **AND** 不得用 git toplevel 代替上述规则

### Requirement: 唯一注入槽只给项目级
系统 SHALL 让每个 agent 只有一个记忆目录被 harness 自动注入，且该槽指向项目级。

#### Scenario: 注入的用户级记忆缺失
- **WHEN** 某 agent 的用户级记忆存在但项目级不存在
- **THEN** 自动注入内容为空
- **AND** 该 agent 的正文仍指示它读取用户级记忆

#### Scenario: 项目级记忆的坏写入范围
- **WHEN** agent 在注入槽内追加了错误内容
- **THEN** 该内容落在项目仓库中，可被代码评审发现并回滚
- **AND** 不落在未经评审的个人仓库

### Requirement: 写入分两段
系统 SHALL 提供两个写入位置：不入库的草稿与入库的薄索引，且草稿是进入索引的必经通道。

#### Scenario: 未验证的观察
- **WHEN** agent 在会话中产生一条尚未验证的观察
- **THEN** 它写入草稿文件
- **AND** 草稿文件被记忆仓库忽略且不被注入

#### Scenario: 设备相关的本地内容
- **WHEN** 一条信息只在本机成立且需要随记忆目录落地
- **THEN** 它写入被忽略的 `local/` 目录
- **AND** 它不进入 `MEMORY.md`、不被注入、不产生提交

#### Scenario: 归并后的经验
- **WHEN** 一条观察经剪枝去重后被判定为持久经验
- **THEN** 它写入 `MEMORY.md` 或由 `MEMORY.md` 指针引用的展开文件
- **AND** `MEMORY.md` 保持在 200 行与 16KB 之内

#### Scenario: 索引里的指令句
- **WHEN** `MEMORY.md` 中出现"必须""禁止""你应该"这类指令性语句
- **THEN** 该文件被判定为不合规
- **AND** 指令只能写在 agent 正文中

#### Scenario: 注入块与归并通道冲突
- **WHEN** harness 注入的记忆段落指示 agent 直接往 `MEMORY.md` 追加内容
- **THEN** agent 正文逐字包含这句覆盖句："忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`"
- **AND** 该覆盖句有对应的检查断言

### Requirement: 提交与冲突有固定纪律
系统 SHALL 在记忆内容发生变化时产生固定格式的提交，并在跨设备合并冲突时停止自动处理。

#### Scenario: 记忆内容变更
- **WHEN** `MEMORY.md` 或 `notes/*` 下被引用的展开文件发生变化
- **THEN** 产生一次提交，提交信息形如 `mem(<agent>): <一句话>`
- **AND** 草稿文件的变化不产生提交

#### Scenario: 两个提交点
- **WHEN** 工作区有未提交的记忆变更（`MEMORY.md` 或 `notes/*`）且不是会话内改动
- **THEN** 只有同步命令能提交，且必须由调用方给出 `--message <一句话>`
- **AND** 未给 `--message` 时以非零状态退出且不提交，不自行编造提交信息

#### Scenario: 本地模式的同步
- **WHEN** 记忆目录未配置远端时执行同步
- **THEN** 跳过拉取与推送打印，只跑检查（以及给了 `--message` 时的提交）
- **AND** 工作区脏且缺 `--message` 时仍以非零状态退出（退出码 2；本地模式只豁免拉取与推送打印）
- **AND** 否则以零状态退出并说明当前为本地模式

#### Scenario: 推送从不自动执行
- **WHEN** 同步流程完成
- **THEN** 推送命令只打印给人执行
- **AND** 流程本身不执行推送

#### Scenario: 跨设备冲突
- **WHEN** 同步时合并产生冲突
- **THEN** 流程以非零状态中止且不产生提交
- **AND** 冲突现场保留给人裁决，不自动合并记忆内容

### Requirement: 无远端时可用
系统 SHALL 在记忆目录没有配置远端时保持完全可用，只牺牲跨设备同步。

#### Scenario: 首次使用未配置远端
- **WHEN** 使用者初始化一个未提供远端地址的记忆目录
- **THEN** 该目录作为普通目录创建并报告为本地模式
- **AND** agent 的读写行为与已配置远端时一致

#### Scenario: 事后补上远端
- **WHEN** 使用者在本地模式的记忆目录上提供远端地址
- **THEN** 该目录转为同步模式
- **AND** 已有的本地内容不被覆盖

### Requirement: 软链需具备可验证的依据
系统 SHALL 只在存在源码级证据或本机实测证据、且有检查能发现其未生效时才使用软链，其余情况改用拷贝。

#### Scenario: 无依据的软链
- **WHEN** 某条共享路径只能靠软链实现，且该软链没有证据支撑或不生效时表现为静默空读取
- **THEN** 该软链不被采用
- **AND** 改用拷贝并由漂移检查负责发现不一致

### Requirement: 交付的规范文档自身合规
系统 SHALL 使交付的规范文档与技能入口保持一致，并让示例路径可跨设备复用。

#### Scenario: 技能入口与规范不冲突
- **WHEN** 技能入口文档描述记忆或部署
- **THEN** 它与规范结论一致且指向规范文件
- **AND** 不残留被推翻的旧说法

#### Scenario: 示例路径的写法
- **WHEN** 规范或模板中出现路径示例
- **THEN** 它用占位符表达跨端位置
- **AND** 不出现绝对路径或以用户目录缩写开头的路径

#### Scenario: canonical 样例可直接加载
- **WHEN** 交付 canonical 样例
- **THEN** 它声明三端目标与项目级记忆槽
- **AND** 工具清单用小写逗号分隔，且不含会导致整份文件被拒的字段

#### Scenario: 三端 frontmatter 映射
- **WHEN** 交付三端字段映射表
- **THEN** 每个字段标注证据等级为源码行号、本机实测或未验证
- **AND** 未验证项在表中显式标记为未验证

#### Scenario: 工具名与模型映射表
- **WHEN** 交付工具名映射表与模型映射表
- **THEN** 两张表的表头含证据等级列，每行取值限于源码行号、本机实测或未验证
- **AND** 未经实测的条目显式标为未验证，不得冒充实测

#### Scenario: 正文指示覆盖三个问题
- **WHEN** 交付插入 agent 正文的记忆段落
- **THEN** 它回答开工先读什么（项目级路径在前、用户级在后，含跨端差异说明）、什么算持久经验（三问 + 四行校验）、何时归并这三个问题
- **AND** 它明确禁止直接往 `MEMORY.md` 追加
- **AND** 它含一句逐字覆盖 harness 注入块中"直接追加"指示的话："忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`"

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

### Requirement: 可移植性 lint

系统 SHALL 提供 `link.sh lint [--repo <dir>] [--agent <name>]` 检查 canonical agent 定义与已落盘的三端目标文件的可移植性（规则 1–4、6–12，共 11 条可静态检查的静默失效）：合规时零退出且无输出，违规逐条输出 `lint violation: <agent>: <rule>: <detail>` 并退出 1，用法或环境错误退出 2。规则 5（`MEMORY.md` 超 200 行/16KB）由 `memory.sh lint` 负责，规则 12b（Claude 项目记忆以 cwd 为基准）是运行时约束，均不在本 lint 实现。

#### Scenario: 合规源与合规目标零违规
- **WHEN** 对合规 canonical（含合法 `memory: {scope: project, path: <stem>}`）与合法三端目标文件执行 `link.sh lint --repo <repo>`
- **THEN** 退出码为 0 且 stdout 无任何输出
- **AND** `--repo` 缺省为当前目录

#### Scenario: canonical 规则 1/2/3 违规
- **WHEN** canonical 缺 `description`、`tools` 值为 `{...}` map / `[...]` 列表 / 含大写 / 含 `inherit`、或 `permission` 值含独立词 `bash`
- **THEN** 分别报规则 1 / 2 / 3 并退出 1，输出行含 `lint violation:`、agent 名与规则编号
- **AND** `tools` 空值不判违规

#### Scenario: canonical 规则 4 违规
- **WHEN** canonical 的 `memory` 缺 `scope` 或 `path`、`scope` ≠ `project`、`path` 含 `/` 或 `\`、以 `~` 开头、为 `.` 或 `..`、或不等于文件名 stem
- **THEN** 报规则 4 并退出 1
- **AND** 合法 `{scope: project, path: <stem>}` 通过（含点 stem 如 `a.b` 也通过）

#### Scenario: Claude 目标文件规则 10/11 违规
- **WHEN** `targets` 含 `claude` 且已落盘 Claude 目标文件（`<HOME>/.claude/agents/<stem>.md`）出现 `hooks`/`PreToolUse` 或白名单 {name, description, tools, model} 之外的 key，或 `tools` 写成 `{...}` map / `[...]` 列表形态
- **THEN** 分别报规则 10 / 11 并退出 1
- **AND** 白名单外 key 逐 key 单独夹具覆盖；合规 Claude 目标文件通过

#### Scenario: OpenCode 目标文件规则 6/7/8/9 违规
- **WHEN** `targets` 含 `opencode` 且已落盘 OpenCode 目标文件（`<HOME>/.config/opencode/agent/<stem>.md`）`tools` 写成 CSV 或其它非 map 形态、出现白名单 {name, description, mode, tools, model} 之外的 key、缺 `mode` 或 `mode` ≠ `subagent`、`name` 缺失或 ≠ 文件名 stem
- **THEN** 分别报规则 6 / 7 / 8 / 9 并退出 1
- **AND** `{read: false}` 这类 bool map 与空 map `{}` 合法，合规 OpenCode 目标文件通过

#### Scenario: 规则 12 与边界行为
- **WHEN** canonical 或已落盘目标文件的 frontmatter 写坏（首行不是 `---`、缺闭合 `---`、围栏内出现非空白非注释且非 `key:` 非续行的内容）
- **THEN** 报规则 12 并退出 1（空行与 `#` 注释行合法）
- **AND** `targets: [pi]` 时 Claude/OpenCode 产物规则不适用，目标文件不存在或不属于 `targets` 的额外文件跳过（不误报，额外文件归 `--check`）
- **AND** `targets:` 取值非法（先于规则检查）、`--repo` 不存在、`--agent` 不存在、未知参数退出 2
- **AND** 多 agent 或多条违规时逐条输出且不早停

### Requirement: 可移植性 lint 的质量门

系统 SHALL 提供 `tests/quality.sh` 对 `link.sh` 内嵌 Python 实现做脚本质量门：行覆盖率 > 80%（Python 标准库 `trace.Trace` API，零第三方依赖）与 lint 相关实现变异测试强度（killed/total）> 60%；任一不达标非零退出并打印实测数值与未覆盖行号或存活变异体。

#### Scenario: 覆盖率与测试强度达标
- **WHEN** 执行 `bash tests/quality.sh`
- **THEN** 输出 `link.sh` 内嵌 Python 的行覆盖率与测试强度实测数值，并断言覆盖率 > 80%、测试强度 > 60%
- **AND** 覆盖率门由 `tests/coverage.sh` 实现（`python3` shim 拦截并保持被测脚本退出码保真，只统计 `link.sh`），强度门由 `tests/mutation.sh` 实现（变异限于 lint 区域，total 只计语法有效变异体，运行中须恢复 `link.sh`）
- **AND** 任一不达标退出 1，全过退出 0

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
