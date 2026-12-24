# agent 记忆与三端部署：设计

> 日期：2026-12-21 ｜ 状态：待批准 ｜ change：`agent-memory-and-deployment`
> 上游事实：`.omo/handoff/handoff-agent-memory-2026-12-18.md`（本机，不入库）

## 意图与为什么

`open-agent-creator` 要把 agent 从"一个写死在 `~/.pi/agent/agents/` 下的 md"提升为可移植、可分享、可自我初始化的资产。当前仓库只有骨架：没有规范文档，没有一个脚本，没有一个测试。

本设计交付两块最小可用能力：

1. **记忆可同步**（C1）——今天的 agent 记忆只在一台机器的一个目录里，换了机器就归零；随手记的经验和真正该长期保留的经验混在一个文件里，而那个文件有 200 行/16KB 的静默截断上限。
2. **一份定义投三端**（C2）——同一个 agent 要在 pi / Claude Code / OpenCode 上跑，三端 frontmatter 的 `tools` 类型、`permission` 语义、`memory` 类型互斥，无法共用一份文件；今天的做法是人工维护三份并祈祷它们一致。

两块合在一个 change 的理由：C2 的渲染器必须知道"记忆目录叫什么、注入槽是哪个"，这由 C1 的命名约定决定；C1 的 `memory.sh` 也要知道自己被哪个 harness 加载。它们的接口是同一组名字，拆开会先造出一个假的接口再改掉。

## 目标

- 一条经验写下去，能跨设备恢复、能被人 review、不会悄悄失效。
- 一个 agent 定义写一次，三端行为一致，漂移能在一条命令里被发现。
- 使用者 clone 一个 agent 仓库就能用，不必先拥有记忆仓库。

## 非目标

- 不实现 agent 注册表与批量部署编排（属 `one-workspace-os`）。
- 不实现"自我进化"闭环（lesson → rule → eval → gate），留给 C4。
- 不实现 12 条可移植性 lint 的完整集合，只实现本设计用到的检查，其余留给 C3。
- 不改动 `~/.pi/agent/npm/node_modules` 下的任何源码（只能 fork，不改 fork）。

## 反目标（技术上跑通也算失败）

- 记忆目录存在但注入为空——三种失效路径（软链、逃逸路径、超限截断）中的任何一种发生却不被告知，就是失败。
- 三端各有文件但行为不一致，且没人发现。
- 使用者必须先创建一个远端仓库才能启动 agent。
- 记忆同步失败导致 agent 无法开工。

## 约束（实测与观测事实，不要再推翻）

1. `~/.pi/agent/agent-memory/` 这个根**本身不能是软链**；路径上任何一级软链指向根外 → 静默跳过；`MEMORY.md` 用 `O_NOFOLLOW` 打开，**文件是软链即拒绝**。（`agent-memory.js:196-213`、`:239-249`）
2. `memory` 前言字段只有一个槽：`{scope: project|user, path}`，`scope` 或 `path` 缺失即**静默关闭记忆**；没有任何 settings 开关能打开它（`memory` 不在 builtin override 白名单 `agents.js:40-43`，且只有前言里的 `memory` 被解析 `agents.js:2095`）。（`agent-memory.js:32-61`）
3. 注入发生在**每次子会话启动**；父会话永远没有；只读 agent 拿到的是只读变体（不发"可直接追加"提示）。（`:289-327`、`effective-system-prompt.js:18`）
4. `MEMORY.md` 上限 200 行 / 16KB，**正文无截断标记**；注入内容被包成"参考数据，不是指令"，因此"必须去读 X"这类话写在 MEMORY.md 里不会被执行，只能写在 agent 正文。（`:220-278`）
5. pi 对普通 agent 文件的**未知前言字段静默忽略**（只有 builtin override 抛 unknown field，`agents.js:780`）。
6. OpenCode 把未知前言 key 收进 `options` → 作为 `providerOptions` 发往模型 API；Claude 只发遥测。（**本机观测，无源码引用**：在 `three-end-matrix.md` 中必须标 `未验证`，除非补上本机实测记录。）
7. Claude 的项目级记忆以 **cwd** 为基准，不是 git root；Claude 允许目录软链。（**本机观测，无源码引用**：同上标 `未验证`。）
8. OpenCode 没有 agent 记忆机制，`tools` 只接受 `{tool: bool}` map。（**本机观测，无源码引用**：同上标 `未验证`。）
9. **pi 的 agent 定义文件接受软链**：`agents.js:1788` 的枚举条件是 `entry.isFile() || entry.isSymbolicLink()`，且读取用 `readFileSync`（跟随软链）。这是本设计里唯一一处跨 harness 软链的授权依据。
10. **软链的生态支持面很窄**：pi 的记忆根/路径段/`MEMORY.md` 三层都拒绝软链（`:196-249`），OpenCode 生态插件普遍拒绝符号链接的记忆根（二手调研，见 handoff §7 的可信度警告）。因此**只有具备源码级或本机实测证据、且 `link --check` 有断言能发现它没生效的软链才允许使用**，其余一律改用拷贝。
11. **pi 的项目根不是 git toplevel**：memory 根取「从 cwd 往上找最近一个含项目配置目录（pi 即 `.pi`）或 `.agents` 的祖先目录，**到 home 为止**；home 本身（含 `~/.pi`、`~/.agents`）不是候选、也不越过 home 向上找（`agents.js:597-599`）」，找不到才退回最近 git 根；linked worktree 的路径会被映射回主 checkout。（`agents.js:583-606`、`:634-636`、`agent-memory.js:148-171`、`:295-298`）`settings.json` 的 `projectRootResolution` 只影响别处，不影响 memory 路径（`agent-memory.js:295` 直接调 `findNearestProjectRoot`）。

## 方案

### 1. 记忆分两域，判定用决策树

两个存储域互不重叠：每条经验只属于其中一层。

```
1. 换一台机器还成立吗？  否 → 设备级（走本体配置，不进 MEMORY.md）
2. 换一个仓库还成立吗？  否 → 项目级
                        是 → 用户级
```

不用加权评分：归属必须唯一（lint 规则依赖它），评分会产生"够格就进"的模糊地带，让同一条经验被两层同时收进。落层后跑四行自洽校验，不自洽就拆成两条。

| 维度 | 项目级 | 用户级 |
|---|---|---|
| 内容 | 这个仓库的事实 | 这个人的偏好、这个角色的经验 |
| 受众 | 仓库协作者 | agent 的使用者 |
| 共享 | 项目仓 commit → PR review | 独立仓 remote |
| 生命周期 | 随项目归档失效 | 跨项目长期 |

### 2. 目录与仓库形态

```
~/.pi/agent/agent-memory/            # 真目录（pi 硬约束），不是软链
├── oracle/                          # 每个 agent 一个独立 git clone
│   ├── .git/
│   ├── .gitignore                   # scratch.md / local/
│   ├── MEMORY.md                    # 被注入、入库、≤200 行 / ≤16KB
│   ├── notes/*.md                   # 被 MEMORY.md 指针引用的展开内容，入库
│   ├── scratch.md                   # 待归并草稿，入库前被 ignore、不注入
│   └── local/                       # 设备相关，ignore、不注入
└── worker/

<项目>/.pi/agent-memory/<agent>/     # 项目级，同结构，入项目仓 = 团队共享
                                     # 进 .gitignore = 仅本地

```

`<项目>` 不是 git toplevel，而是 pi 实际会选的根：从 cwd 往上找最近含项目配置目录（`.pi`）或 `.agents` 的祖先，**到 home 为止（home 本身不是候选）**，找不到才退回 git 根；linked worktree 映射回主 checkout（约束 11）。命名对齐与路径解析都写进 `memory-spec.md`，脚本与文档不得各自发明一套。

**Claude 侧不建任何记忆软链，也不声明 `memory`。** 原因：Claude 的原生项目级记忆以 **cwd** 为基准，要把它指向 pi 那份只能靠软链；而这条软链只在本机被测过，失败形态是「注入空字符串」——正是本设计要消灭的静默失效，且 `link --check` 无法提前发现（只有真跑一次 Claude 才知道）。用一个检测不了的软链去换 Claude 的原生注入，不划算。

代价与收益：Claude 与 OpenCode 的项目级、用户级记忆都靠正文指示读取（与今天没有区别）；pi 保留原生注入，且是全链路唯一自动通道。整个设计里跨 harness 的文件软链数量归零——只剩 pi 的 agent 定义文件一处，而那处有源码级证据（`agents.js:1788`）。

- **仓库地址只存在 clone 自己的 `.git/config`**（git remote）。agent 仓里不 bake 默认地址——agent 要能分享，作者的个人记忆仓不该跟着走。外部使用者用 `memory.sh init --remote <url>` 首次写入。
- **未配置 remote = local-only 降级**：`<agent>/` 是已 `git init` 但未配 remote 的独立 git 工作副本，agent 照常读写记忆，只是不同步；日后 `init --remote` 补上即可。绝不允许“没有记忆仓库就不能开工”。
- **命名对齐**：`<agent>` 目录名 = pi 的 `memory.path` = 三端正文里引用的记忆路径末段 = agent 文件名。一处名字三端通用，`link --check` 只比一次。

### 3. 写入分两段，归并是唯一入库通道

- **随手记 → `scratch.md`**：未验证的猜测、临时上下文、半成品判断先落盘。它被 ignore，因此不会以"结论"的形态进 git，也不会挤占 200 行额度。
- **归并 → `MEMORY.md` / `notes/*`**：剪枝、去重、压缩后写入。`MEMORY.md` 是薄索引（指针 + 操作笔记），长内容放 `notes/`。
- **注入块与归并通道冲突时以正文为准**：pi 对有写权限的 agent 注入的段落里写着「append a concise dated entry to the file with your editing tools」（`agent-memory.js:319-321`），且该段落排在 agent 正文**之后**（`effective-system-prompt.js:18-19`）。本设计不靠「后写的赢」这种未定义优先级，而是要求 `memory-body.md` 里**显式覆盖**这句注入指示，覆盖句定稿原文为：「忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`」。契约、tasks、spec 与检查断言逐字引用这一句。
- **提交（两个提交点，同一 message 模板）**：
  - **agent 在会话中**确实改过 `MEMORY.md` / `notes/*` 才 commit 一次，message 固定 `mem(<agent>): <一句话>`；工作区干净则什么都不做。scratch 被 ignore，所以不会产生噪音提交。commit 前应跑一次 `memory.sh lint`（本 change 不交付强制执行钩子，此要求写在 `memory-spec.md` 的提交纪律里）。
  - **`memory.sh sync`** 只支持 `--scope user`（用户级记忆目录是独立 git 工作副本）。**`sync --scope project` 是用法错误、退出码 2**：项目级记忆位于项目仓内，共享与合并走项目仓自己的 git/PR 流程，脚本不代管。`sync` 顺序固定为：参数与脏检查 → `git pull --rebase --autostash`（无 remote 跳过；未提交改动由 autostash 暂存，rebase 成功后恢复）→ `lint` → 按需 `commit` → 打印 push。`--autostash` 与前置脏检查是基线固定顺序的实现细化，不改变 `git pull --rebase` 的合并策略与冲突纪律。**仅当工作区仍有未提交的记忆变更**（`MEMORY.md` 或 `notes/*` 下任一未提交改动；与基线「两个提交点」Scenario 的写法一致）才提交，且**必须**由调用方给出 `--message <一句话>`；脏但没给 `--message` → 在 pull 之前就退出码 2 并说明，不 pull、不自行编造 message；工作区干净 → 不提交。
- **推送**：`memory.sh sync` 只**打印** push 命令，永不执行。AGENTS.md 禁止 agent push，个人记忆仓不在白名单。
- **local-only**：记忆目录始终是一个独立 git 工作副本（`init` 无 `--remote` 时也 `git init`，只是不配 remote；“作为普通目录创建”指不 clone、只 `mkdir` 后立即 `git init`，不是非 git 的残余普通目录）；没有 remote 时 `sync` 跳过 `pull` 与 push 打印，只跑 `lint`（+ 有 `--message` 时的提交），零退出并说明当前是本地模式；“脏”一律按 git 未提交改动判定（`MEMORY.md` 或 `notes/*`）；`git pull` 无 remote 的报错不算失败。**优先级**：本地模式只豁免 `pull` 与 push 打印；工作区脏且缺 `--message` 时仍按提交纪律退出码 2；**lint 失败退出码 1 优先于 local-only 的零退出**。
- **冲突**：rebase 冲突或 autostash 恢复冲突都**一律中止、退出码 2、不 commit**，冲突现场留在工作区供人裁决；未提交改动保留在 git stash（stderr 提示位置），不丢内容。机器合并 MEMORY.md 等于替人编造经验。

### 4. 注入槽只给项目级

`memory: {scope: project, path: <agent>}`，用户级靠正文指示读取。理由：

1. 漏读代价高一档——项目级装的是"这个仓库怎么跑测试"，漏读会让 agent 跑错命令、改坏构建；用户级漏读只是角色口味没校准。
2. "user scope 总能解析"的优势是假的：没有项目根时，项目记忆本来就不存在，注入空不等于丢东西。
3. pi 对有写权限的 agent 会主动提示"可以直接往这个 MEMORY.md 追加"（`agent-memory.js:321`）——§3 已要求正文显式覆盖这句。注入项目级时，万一覆盖失效，坏写入落在 PR 里，可 review 可回滚；注入用户级则直推个人仓，无人看。
4. 用户级跨项目生效，一次坏写入污染所有仓库的所有会话。

### 5. 三端部署：canonical 一份，派生物不提交

- **canonical** 用 pi 方言，放在 agent 仓库 `agents/<name>.md`（与 pi 原生目录同名，可直接软链）。
- **`targets:` 写在 canonical 前言**：缺省 = 三端；`targets: [pi]` 收窄（`librarian`、`tech-column`）。
- **canonical 的发现规则**：`link.sh` 在 `--repo <dir>`（缺省为当前目录）下发现 `agents/*.md`；`--agent <name>` 只处理 `<repo>/agents/<name>.md`（文件不存在 → 退出码 2），不给 `--agent` 则遍历该目录全部 `*.md`。
- **路径一律从环境变量 `$HOME` 解析**（`$HOME/.pi`、`$HOME/.claude`、`$HOME/.config/opencode`、`$HOME/.pi/agent/agent-memory`），脚本不写死绝对路径；测试通过重设 `HOME` 到临时目录隔离，不触碰真实 harness 目录。
- **渲染产物只写 harness 运行目录**，不入库、不建 `dist/`：
  - pi：`$HOME/.pi/agent/agents/<name>.md` 软链到 canonical
  - Claude：`$HOME/.claude/agents/<name>.md`（`tools` 转大写 CSV、**不写 `memory`**、未知 key 丢弃）
  - OpenCode：`$HOME/.config/opencode/agent/<name>.md`（`tools` 转 `{tool: bool}` map、显式 `mode: subagent`、`name` 与文件名一致、**剥掉 `targets:` 等非受支持 key**）
- **正文只有一份**（补 builder check #2）：三端正文完全相同。因为凡有注入的端都只注入项目级（OpenCode 完全无注入，Claude 靠正文读），用户级的读取指示在三端都必需——不做分端内容渲染，渲染器只管前言与文件位置。
- **`targets:` 取值非法**（不是 `pi`/`claude`/`opencode` 的已知值，或空列表）→ 报错并非零退出，不静默按三端渲染。
- **为什么不提交生成物**：同一份内容出现两个可手改的副本，必然漂移，而漂移的形态是"Claude 里的 agent 和 pi 里的行为不一样"——最难被发现的一种。要看产物用 `link --check --report` 打 dry-run diff。
- **何时改回提交**：单 agent 渲染耗时 ≥ 30s 或产物 ≥ 500 token 时重算成本不再可忽略，届时把生成物入库。`--report` 输出这两个数字，让判据可观测而不是拍脑袋。

### 6. `link --check` 的语义

比对“现在渲染会得到什么” vs “磁盘上那一份”：

- 一致 → 零退出，静默。
- 漂移 → 退出码 1，打双向 diff（缺文件 / 多文件 / 内容不同三类）。**软链不可解析（悬空）或解析出的目标与预期不一致，判为“内容不同”（漂移）**，不允许仅按链接目标字符串比对而静默通过。
- 目标 harness 不存在（没装 Claude 或 OpenCode）→ 跳过该端并说明，不算漂移；`render` 同语义（缺席的端不写、不报错）。
- `--report` 追加每个 agent 的渲染耗时、字节数、token 估算；token 估算**固定为渲染产物字节数向下取整除以 4**（`floor(bytes / 4)`），输出里标明这是估算值；单 agent 耗时 **≥ 30s 或 ≥ 500 token** 时额外打印“考虑改为提交生成物”告警。

### 7. 命令行契约（补 builder check #3/#4/#5）

`scripts/memory.sh`——两个 scope 由显式参数决定，绝不靠 cwd 猜：

```
memory.sh init  --scope user|project --agent <name> [--remote <url>] [--project-root <dir>] [--local]
memory.sh sync  --scope user --agent <name> [--message <一句话>]
memory.sh lint  --scope user|project|both --agent <name> [--project-root <dir>]
```

- 参数组合合法性：`--remote` 只对 `--scope user` 有效；`--local` 与 `--project-root` 只对 `--scope project` 有效；`sync --scope project` 非法；违反任一规则报用法错误、退出码 2。

- `--scope project` 未给 `--project-root` 时**必须复刻 pi 的根解析**，不得用 `git rev-parse --show-toplevel` 代替：从 cwd 往上找最近一个含项目配置目录（`.pi`，由 harness 决定）或 `.agents` 的祖先目录，**到 home 为止（home 本身含 `~/.pi`、`~/.agents` 均不是候选，也不越过 home）**；没有则退回最近 git 根；解析到的路径若在 linked worktree 里，映射回主 checkout 的同名相对路径（与 `agent-memory.js:148-171` 一致）。连 git 根也找不到 → 报错退出（不静默落到 cwd）。给了 `--project-root` 就按它算（仍做上述 worktree 映射）。
- `--message <一句话>` 只影响 `sync` 在工作区有未提交记忆变更时的提交（见 §3）；缺失且工作区脏 → 非零退出（退出码 2）。
- `--scope user` 固定 `~/.pi/agent/agent-memory/<agent>`，与 `--project-root` 无关。
- `init --scope user` 行为：目标目录不存在且无 `--remote` → `git init` 建无 remote 的独立 git 工作副本并报告 local-only；目录不存在且带 `--remote` → `git clone` 且 remote 正确（clone 失败退 2）；**目录已存在（本地模式）且带 `--remote` → 转为同步模式（添加 origin 并 fetch），已有 `MEMORY.md` / `notes/*` / `scratch.md` 原样保留、不覆盖**（基线「事后补上远端」场景）；目录已是同步模式时重入幂等（已有 origin 与给定 `--remote` 一致则零退出，不一致则改设 origin 并 fetch）；目录已存在且未给 `--remote` → 幂等零退出并报告当前形态（local-only 或同步模式）；fetch 失败退 2 且不回滚本地内容。
- `init --scope project` 只建 `<项目>/.pi/agent-memory/<agent>/`（不建任何 Claude 侧路径）；**不碰项目的 `.gitignore`**，只有显式 `--local` 才把该路径追加进去（改别人的 gitignore 是侵入性写操作，默认不做）。「入库 vs 仅本地」由「该目录是否被项目仓跟踪」表达，不引入配置项；目录已存在时重入幂等、零退出并报告当前形态。
- `lint` 只检查 memory 仓自己的 `.gitignore`（`scratch.md`、`local/` 被忽略），不评判项目仓该不该跟踪该目录。
- 退出码：`0` 通过；`1` 检查失败（lint 违规、`--check` 漂移、`--check` 发现悬空/错误软链）；`2` 用法或环境错误（参数组合非法、`targets:` 取值非法或空列表、`sync --scope project`、指定 `--agent` 文件不存在、连 git 根都找不到、clone 失败、fetch 失败、rebase 冲突或 autostash 恢复冲突中止、`lint --scope both` 任一域目录缺失、脏且缺 `--message`）。所有子命令先打印将要做的事，再执行。
- `lint` 的检查范围与 8 类最小触发集：
  1. 绝对路径或 `~` 开头：`MEMORY.md` 与被 `MEMORY.md` 指针引用的 `notes/*`
  2. `---` 开头：`MEMORY.md` 首个非空行是 `---`
  3. 超 200 行或 16KB：`MEMORY.md`
  4. `scratch.md` 或 `local/` 未被 ignore：记忆仓 `.gitignore` 未覆盖这两项
  5. 指令性语句：`MEMORY.md` 出现「必须」「禁止」「你应该」
  6. 疑似密钥：`MEMORY.md` 与 `notes/*` 命中 `AKIA[0-9A-Z]{16}`、`-----BEGIN ... PRIVATE KEY-----`、`sk-[A-Za-z0-9]{16,}`，或 `password`/`secret`/`token`/`api[_-]?key` 后跟 `:` 或 `=` 与非空值（大小写不敏感）
  7. 断链指针：`MEMORY.md` 的 Markdown 链接 `](notes/...)` 指向目标不存在
  8. 软链与根解析：记忆根、路径任一级或 `MEMORY.md` 任一为软链，或解析出的记忆目录不是 pi 会选的那个根（“根解析”子检查只对 project 域；user 域只查三层软链）

  `lint --scope both` 两域都查，任一域目录缺失按环境错误退出 2。

`scripts/link.sh`：

```
link.sh render  [--repo <dir>] [--agent <name>] [--harness pi|claude|opencode|all]
link.sh --check [--repo <dir>] [--agent <name>] [--report]
```

`--repo` 缺省为当前目录；canonical 从 `<repo>/agents/*.md` 发现；`--agent <name>` 只处理 `<repo>/agents/<name>.md`（不存在 → 退出码 2）；不给 `--agent` 遍历全部 `*.md`。`--harness` 缺省 `all`；指定单端时只渲染该端。harness 目录由 `$HOME` 推导。

测试 `tests/run.sh` 在**仓库根**执行（`bash tests/run.sh` 从仓库根调用），每个用例自建临时目录，不依赖仓库工作区状态。

## 曾考虑的方案

| 决策 | 备选 | 落选原因 |
|---|---|---|
| 用户级记忆存哪 | A 独立仓库（选中）／B 与 agent 源文件同仓库／C 不用用户级 | B 在 pi 侧机械不可能：根不能软链、链内不能有逃逸软链、文件不能软链。只能拷贝 → 静默漂移（记忆悄悄变旧无人知）。C 让跨仓库经验无处可放 |
| 注入槽 | project（选中）／user | 见"注入槽只给项目级"四条 |
| 提交时机 | A agent 自动 commit（选中）／B 只在 `memory sync` 时／C 全靠人 | B 让改动长期悬在工作区，跨设备才想起来 commit，冲突面反而更大；C 让记忆历史取决于人的记性 |
| 生成物 | i 提交进 agent 仓／ii 只写 harness 目录（选中）／iii 提交 + 强制一致 | i/iii 让同一内容存在两个可编辑副本，漂移最难发现；iii 的"能 review"用 dry-run diff 即可补上 |
| 判定方式 | 决策树（选中）／四维加权评分 | 归属必须唯一且可复现，评分既模糊又不可复现 |

## 交付物

```
skills/open-agent-creator/
├── SKILL.md                                  # 增补记忆与部署章节，指向 references
├── references/
│   ├── memory-spec.md                        # 判定树、两域、目录与根解析、写入纪律、提交与冲突规则
│   └── three-end-matrix.md                   # frontmatter 字段映射、工具名映射、模型映射
├── templates/agent/
│   ├── agent.example.md                      # canonical 样例（含 targets、memory 前言）
│   ├── MEMORY.md                             # 薄索引骨架 + 写入纪律提示
│   ├── .gitignore                            # scratch.md / local/
│   └── memory-body.md                        # 插进 agent 正文的记忆段落
└── scripts/
    ├── memory.sh                             # init / sync / lint
    └── link.sh                               # render / --check / --report
tests/                                        # 行为测试（临时目录里跑真实 git）
```

## 验证方式

`verification: code-test`，`verification_command: bash tests/run.sh`。每条成功标准一条测试，在临时目录里跑真实 `git`、并把 `HOME` 重设到临时目录，不用 mock：

1. `memory.sh init` 无 `--remote` → `git init` 建无 remote 的 git 工作副本、报告 local-only；带 `--remote` → clone 成功、remote 正确；**在本地模式目录上再跑 `init --remote` → 转为同步模式且已有 `MEMORY.md` / `notes/*` / `scratch.md` 原样保留**；重复 `init --remote` 幂等；目录已存在且未给 `--remote` → 幂等零退出并报告当前形态；fetch 失败 → 退出 2、本地内容不回滚；`--scope project` → 只建目录、**不建任何 Claude 路径**，且**不改**项目 `.gitignore`（带 `--local` 才改）；project 重入幂等零退出；未给 `--project-root` 时复刻 pi 根解析：home 边界（home 本身不是候选、不越过 home）与 linked worktree 映射回主 checkout 各一条断言；连 git 根都找不到 → 报错退出 2。参数组合非法（`--remote` + project、`--local` + user、`--project-root` + user）→ 退出 2。
2. `memory.sh sync`（仅 `--scope user`；夹具中 remote 已分叉且工作区脏，避免 “Already up to date” 掩盖问题）：工作区有未提交的记忆变更（`MEMORY.md` 或 `notes/*`）且给了 `--message` → `pull --rebase --autostash` 后 lint 通过、commit 一次且 message 恰为 `mem(<agent>): <一句话>`、stdout 含 push 命令；有变更但没给 `--message` → 退出码 2 且不 pull、不提交；无变更 → 不产生 commit，仍打印 push 命令；无 remote → 跳过 pull 与 push 打印、只跑 lint 并零退出说明本地模式，且 **local + 脏 + `--message` → 恰一次 `mem(<agent>)` commit、零退出**（但脏且缺 `--message` 仍退出 2，lint 失败仍退出 1）；`sync --scope project` → 退出 2。
3. `memory.sh sync` 遇 rebase 冲突 → 退出码 2、不 commit、工作区留在可人工裁决状态（未提交改动在 git stash，stderr 提示位置）；夹具前提：remote 已分叉且含冲突提交、工作区脏、调用带 `--message`；另加一个 rebase 成功但 autostash 恢复冲突的夹具，断言同一退出码与不 commit 语义。
4. `memory.sh lint` 对 8 类违规逐个报错并退出 1（每类的触发定义与检查范围见 §7）：绝对路径/`~`、`---` 开头、超 200 行/16KB、`scratch.md` 或 `local/` 未被 ignore、指令性语句（“必须/禁止/你应该”）、疑似密钥、断链指针、**软链与根解析**（记忆根、路径任一级、`MEMORY.md` 任一为软链，或解析出的目录不是 pi 会选的那个根）；合规文件零退出；`lint --scope both` 任一域缺失退出 2。**有意严于 pi**：pi 只拒绝指向根外的软链，本 lint 把任一级软链都判违规（与约束 10 的保守政策一致）。
5. `link.sh render --repo <夹具仓库>` → 在临时 `HOME` 自建的三个 harness 目录下产出 pi 软链、Claude 文件、OpenCode 文件三者齐备，且不产生 `dist/`、不修改 git 索引；渲染产物中 `memory` 字段只出现在 pi 那份，Claude 那份不含 `memory`；不给 `--repo` 时以当前目录为仓库；`--harness pi` 时只产出 pi 软链。
6. `link.sh --check` 漂移 → 退出 1 + 双向 diff；一致 → 零退出静默；缺 harness → 跳过并说明；pi 软链被改为悬空或目标不符 → 判漂移退出 1。
7. `targets: [pi]` → 只建 pi 软链，不生成另两端文件；OpenCode 产物不含 `targets:` 与 `memory`；`targets:` 取值非法或空列表 → 退出 2。
8. `--report` 输出每个 agent 的渲染耗时与 token 估算（`floor(渲染产物字节数 / 4)`，并标明是估算值）；以 ≥ 500 token 的夹具触发“考虑改为提交生成物”告警并断言输出含耗时数值（30s 与 500 token 共用同一比较逻辑，30s 分支不单独设测试）。

## 留给实现者的判断

- 工具名映射表与模型映射表的**内容**：以三端实际可用清单为准，未实测的条目在 `three-end-matrix.md` 里标 `未验证`；表的**形状**（列、证据等级词、必含行）由 `agent-memory-spec` 契约固定，不留给实现者。`link --check` 负责发现映射错误（渲染出的工具名在目标端不存在时应报错而非静默写入）。
- `notes/` 是否需要二级目录：先用一层，指针多了再谈。
- `memory.sh` 用什么语言：POSIX shell 足够；需要结构化输出时再考虑 Python。
- 项目级记忆"仅本地"的显式声明：本设计只用 gitignore 机制，不加配置项。若实际使用中发现易忘，再补 `--local` 开关。

## 拆分决定（取代原「已知偏离」）

omwf 的 mixed-scope 规则要求把「代码变更」与「skill/markdown 变更」拆成两个验证档独立的 change。按用户 2026-12-21 的决定，**不申请豁免，直接拆**，串行跑两遍流水线：

- **C1a `agent-memory-spec`**（`verification: structural`，`verification_command: bash checks/run_all.sh`）：`references/memory-spec.md`、`references/three-end-matrix.md`、`templates/agent/*`、`SKILL.md` 增补，外加 `checks/ac*.sh`。本 change 只交付「规范与模板」，行为由检查脚本按结构断言（必需的章节、表格字段、模板占位符、正文指令句存在且措辞无歧义）。
- **C1b `agent-memory-tooling`**（`verification: code-test`，`verification_command: bash tests/run.sh`）：`scripts/memory.sh`、`scripts/link.sh`、`tests/run.sh`。行为测试在临时目录里跑真实 `git`，逐条对应本设计的成功标准。C1b 允许额外更新 `skills/open-agent-creator/SKILL.md` 中因脚本落地而失真的三处（`下一步` 待办勾选、目录里 `(scripts/ 待实现)` 说明、第 27 行 lint 覆盖条数改为“8 类最小集（12 条全集留 C3）”），其余 C1a 文件不改。

串行理由：C1b 的测试夹具（`templates/agent/*`、`MEMORY.md` 章节约定）由 C1a 产出；C1a 的结构断言不依赖任何脚本存在。两个 change 各自需要一次本会话的逐字 token 批准，批准不跨 change 继承。
