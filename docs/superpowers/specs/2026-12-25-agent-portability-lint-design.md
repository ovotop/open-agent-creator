# agent 可移植性 lint：设计

> 日期：2026-12-25 ｜ 状态：待批准 ｜ change：`agent-portability-lint`
> 上游事实：`.omo/handoff/handoff-agent-memory-2026-12-18.md` §5（本机，不入库）
> 前置交付：C1a（规范与三端矩阵）、C1b（`memory.sh` / `link.sh` / 8 类记忆内容 lint）

## 意图与为什么

handoff 2026-12-18 §5 记录了 12 条「三端静默失效」：agent 定义写错时加载不报错，只让 agent 静默消失、运行崩、丢工具、记忆为空或配置 rc=1。C1a 已交付三端矩阵与规范，C1b 已交付记忆内容 lint（8 类）与三端渲染/漂移检测；**agent 定义本身与已落盘目标文件是否合法，目前没有一条命令能查**。本 change 把这份 12 条清单变成 `link.sh lint` 的可执行检查。

## 目标

- 一条命令 `link.sh lint [--repo <dir>] [--agent <name>]` 对 canonical agent 定义与已落盘的三端目标文件做 12 条清单中的可静态检查项；违规逐条报规则编号并退出 1。
- 三条命令边界清晰：`memory.sh lint` 查记忆内容；`link.sh lint` 查 agent 定义与已落盘目标文件是否合法；`link.sh --check` 查磁盘目标是否漂移。
- `SKILL.md` 的 lint 条数表述与待办由「留 C3」变为已交付事实。
- 脚本代码质量门：`link.sh` 内嵌 Python 实现行覆盖率 >80%，对 lint 相关实现做变异测试、测试强度（killed/total）>60%；测量脚本纳入 `tests/`，可重复执行。

## 非目标

- 不改 C1a/C1b 已交付的规范、模板、`memory.sh`；本 change 在 `openspec/specs/agent-memory/spec.md` 中只新增 Requirement，不修改既有条目。唯一例外是 `skills/open-agent-creator/SKILL.md` 三处白名单：第 27 行 lint 条数表述、第 83 行待办勾选、下一步新增一条调研待办（调研 Claude Code / OpenCode 的记忆如何与 pi 兼容）。
- 不实现规则 5（`MEMORY.md` 超过 200 行/16KB）：该检查已由 `memory.sh lint` 交付，C3 不重复实现、不跨 script 调用（Q2）。
- 不实现规则 12b（Claude 项目记忆以 cwd 为基准）的静态检查：这是运行时事实，静态 lint 判不了；写入 `SKILL.md` 第 27 行说明为运行时约束（Q3）。
- 不改 `render` / `--check` / `--report` 的既有行为与退出码；不执行 `git push`。
- 不引入 PyYAML / coverage.py 等第三方依赖：frontmatter 校验沿用零依赖行级语法；覆盖率用 Python 标准库 `trace`，测试强度用自写变异 runner。
- 不测量 `memory.sh` 的覆盖率与测试强度（本 change 未改动它；质量门范围限定为本 change 涉及的脚本代码 `link.sh`）。

## 反目标（技术上跑通也算失败）

- 违规源被判合规（漏报）——每条规则都必须有能触发它的测试夹具。
- 合规源被误报（假阳性）——合规 canonical（含合法 `memory` 行内 map）与合法目标文件必须零违规零输出。
- 目标文件缺失或未 render 时不得误报违规或输出（缺失、漂移归 `--check`）。
- 发现一条违规就早停，其余 agent / 其余规则未检查。
- 破坏现有 35 个测试（`bash tests/run.sh` 回归基线）。

## 约束（实测与观测事实，不要再推翻）

1. 规则来源：handoff 2026-12-18 §5 的 12 条静默失效清单（逐条落点见「方案」表）。
2. 三端映射矩阵（`references/three-end-matrix.md`）：canonical/pi `tools` 为小写 CSV；Claude `tools` 为大写 CSV、顶层 hooks/PreToolUse 写坏会丢整个 agent（未知 key 只发遥测）；OpenCode `tools` 只接受 `{tool: bool}` map、省略 `mode` 变主 agent、`name:` 覆盖文件名、未知 key 变 providerOptions；`permission: bash` 使 Claude 整份文件被拒（pi 忽略未知前言字段）；`memory` 仅 pi 消费，缺 `scope` 或 `path` 静默关闭记忆；唯一注入槽只给项目级（`references/memory-spec.md` §3）；OpenCode/Claude 无原生记忆。规则 10 对未知 key 的白名单检查有意严于 harness——它校验的是渲染契约（与 C1b「有意严于 pi」同类）。
3. 现有 `link.sh` 的 `parse_frontmatter` 对坏 YAML 静默（缺闭合 `---` 返回 `{}`、无法识别的行被跳过）——规则 12 必须用严格行级校验单独检出，不能复用该静默行为。
4. 退出码约定全仓一致：0 通过；1 检查失败（lint 违规 / 漂移）；2 用法或环境错误。
5. `link.sh` 是单文件 bash + python3、无第三方依赖；`--repo` 缺省当前目录；canonical 从 `<repo>/agents/*.md` 发现；`--agent` 可选。
6. 测试环境：`tests/lib.sh` 提供 `setup_env`（临时 `HOME` 隔离）、`make_agent_repo`、`make_harnesses`；功能 Scenario 各对应一个 `tests/test_ac<N>.sh`（例外：质量门 Scenario 由 `tests/quality.sh` 承接，不新建 `test_ac42.sh`），由 `tests/run.sh` 聚合。本机有 `python3` 标准库 `trace`（无 `coverage` 模块、无网络依赖假设）；仓库脚本均为单文件 bash + 内嵌 python3 heredoc（`exec python3 - "$@" <<'PY'`），零第三方依赖是仓库基线。

## 方案

### 1. 命令契约

```
link.sh lint [--repo <dir>] [--agent <name>]
```

- `--repo` 缺省当前目录；`--agent` 缺省遍历全部 `agents/*.md`；未知参数 → 退出 2。
- 退出码：**0** 合规且静默无输出；**1** 一条或多条违规（逐条输出 `lint violation: <agent>: <rule>: <detail>` 到 stdout，检查完全部 agent 与规则才退出）；**2** 用法/环境错误（`--repo` 不存在、`--agent` 指定文件不存在、`targets:` 非法——复用现有 `parse_targets` 的 die 2，先于规则检查）。
- 不通过 `$HOME` 判定 harness 是否安装：针对目标文件的规则只在对应目标文件存在时检查；父目录或目标文件不存在 → 跳过该端产物规则，不输出、不算违规（缺失与漂移归 `link.sh --check`）。
- `pi` 端目标就是 canonical 文件本身（render 为软链），不额外重复检查。

### 2. 12 条清单与落点

| # | 静默失效（handoff §5） | 检查对象 | 违规判据（报 `lint violation: <agent>: <n>: ...`） |
|---|---|---|---|
| 1 | pi 缺 description → 静默消失 | canonical frontmatter | `description` 缺失或为空 |
| 2 | pi tools 写 map/大写/inherit → 运行崩 | canonical frontmatter | `tools` 存在且非空时，值含 `{`/`}`（map）、含 `[`/`]`（列表）、含大写字母（A-Z）、或含独立词 `inherit` 均违规；空值不判违规 |
| 3 | permission 含 bash → Claude 拒整份文件（矩阵行：pi 忽略未知字段） | canonical frontmatter | `permission` 存在时其值（标量/列表/map 序列化文本）按词匹配含 `bash`（大小写不敏感）即违规；宁可让人删掉该字段也不静默 |
| 4 | pi 记忆路径软链/../逃逸 | canonical frontmatter | 若存在 `memory`：必须可解析出 `scope == project`（唯一注入槽只给项目级，`references/memory-spec.md` §3）与非空 `path`；`path` 必须是单段相对名：不含 `/`、`\`，不以 `~` 开头，不等于 `.` 或 `..`，且等于 agent 文件名 stem（命名对齐；允许 stem 含点如 `a.b`）；不满足即违规。文件系统层软链检查仍归 `memory.sh lint` 第 8 条 |
| 5 | pi 记忆超 200 行/16KB | `memory.sh lint`（C1b 已交付） | 不在 `link.sh lint` 实现（Q2） |
| 6 | OpenCode tools 写 csv → 配置 rc=1 | 已落盘 OpenCode 目标文件 | frontmatter `tools` 存在时必须是 `{name: bool, ...}` map 形态（每项值 `true` 或 `false`，与矩阵 `{tool: bool}` 一致；空 map `{}` 合法）；CSV 或其它形态违规 |
| 7 | OpenCode 未知 key → providerOptions | 已落盘 OpenCode 目标文件 | frontmatter key 必须 ⊆ `{name, description, mode, tools, model}` |
| 8 | OpenCode 省略 mode → 变主 agent | 已落盘 OpenCode 目标文件 | `mode` 缺失或 ≠ `subagent` |
| 9 | OpenCode name 覆盖文件名 | 已落盘 OpenCode 目标文件 | `name` 缺失或 ≠ 目标文件名 stem |
| 10 | Claude 顶层 PreToolUse/hooks 写坏 | 已落盘 Claude 目标文件 | frontmatter key 必须 ⊆ `{name, description, tools, model}`（出现 `hooks` / `PreToolUse` 等未知 key 即违规；白名单校验渲染契约，有意严于 harness） |
| 11 | Claude tools 写 map → 零工具 | 已落盘 Claude 目标文件 | `tools` 存在时必须是逗号分隔 CSV；出现 `{` / `}` 的 map 形态或 `[` / `]` 列表形态违规（白名单校验渲染契约，有意严于 harness） |
| 12 | 三端 YAML 写坏 → 静默跳过 | canonical + 已落盘的 Claude/OpenCode 目标文件 | frontmatter 必须结构完整：首行 `---`、存在闭合 `---`、围栏内非空非注释行匹配 `^[A-Za-z0-9_-]+\s*:`，或为空白开头且前有 key 的续行；否则违规 |
| 12b | Claude 项目记忆以 cwd 为基准 | 文档约束（`SKILL.md` 第 27 行） | 静态不可判，lint 不报（Q3） |

### 3. `targets:` 收窄与适用规则（Q4）

- canonical 规则（1/2/3/4/12）总适用。
- Claude 产物规则（10/11/12）只在 `targets` 含 `claude` 且 `<HOME>/.claude/agents/<stem>.md` 存在时检查。
- OpenCode 产物规则（6/7/8/9/12）只在 `targets` 含 `opencode` 且 `<HOME>/.config/opencode/agent/<stem>.md` 存在时检查。
- 不属于 `targets` 的额外目标文件不是 lint 的职责（归 `--check` 漂移）。

### 4. 严格 frontmatter 校验（规则 12 的可执行定义）

- 行级校验，不引入 YAML 解析库；只读文件文本，与渲染器无关。
- canonical 与两个目标文件各自独立校验；同一文件规则 12 只报一条违规。
- 规则 12 失败后，该文件其余规则仍基于宽松解析出的 frontmatter 继续检查（多报不早停）。

### 5. 与既有命令的边界

| 命令 | 回答的问题 | 不回答 |
|---|---|---|
| `memory.sh lint` | 记忆内容合规（8 类，含规则 5 记忆大小、记忆路径软链） | agent 定义合法性、三端目标文件形态 |
| `link.sh lint` | agent 定义与已落盘目标文件是否合法（规则 1–4、6–12） | 是否漂移（→ `--check`）、记忆内容 |
| `link.sh --check` | 磁盘目标是否等于当前渲染结果（漂移） | 文件内容是否合法 |

### 6. 质量门：覆盖率与测试强度（Q6）

- **覆盖率口径**：`link.sh` 内嵌 Python 的可执行语句行（bash 外壳不计）。`tests/coverage.sh` 内自写 runner 调用 Python 标准库 `trace.Trace` API（`count=1`，跨多次运行用 `infile`/`outfile` 归并计数），不用 `python3 -m trace` CLI（CLI 会吞掉被测脚本的 `SystemExit` 并恒退 0，破坏 `assert_rc` 与 `memory.sh` 的 0/1/2 退出码语义）；runner 必须捕获 `SystemExit` 后以原退出码退出，保证覆盖运行下退出码保真。在临时 `HOME` 下用 `python3` shim 拦截 `python3 -` 调用：把 stdin 内嵌脚本落临时 `.py` 并按内容哈希区分 `link.sh` 与 `memory.sh`，只统计 `link.sh` 的脚本；运行所有引用 `$LINK` 的既有测试（`tests/test_ac*.sh` 自动发现）并汇总命中行/可执行行；**行覆盖率 > 80%** 为通过，否则退出 1 并打印未覆盖行号（映射回 `link.sh` 的行号）。
- **测试强度口径**：变异测试针对本 change 新增/修改的 lint 相关 Python 实现——按函数名/标记区域圈定（`lint` 子命令入口、严格 frontmatter 校验、规则 1–4 与 6–12 的检查逻辑；不含未改动的 render/check/report 代码，禁止对 `"subagent"` 等同时出现在 `render_opencode` 的常量做全局替换）。变异算子固定三类：条件取反（`if` 条件反转、`==`/`!=` 互换）、规则编号与关键词常量替换（规则数字、`"subagent"`、`"project"` 等，仅限 lint 区域）、边界集合增删（允许 key 集合、白名单增删一个）。`total` 只计语法有效变异体（语法无效不计分母）。每个变异体运行 `tests/test_ac36.sh`–`tests/test_ac41.sh`，任一测试失败即 killed；**测试强度 = killed / total > 60%** 为通过，否则退出 1 并打印存活变异体。`tests/mutation.sh` 实现并输出 `total/killed/strength`，须 `trap` 恢复 `link.sh`，中断不留突变残留。
- **运行入口**：`tests/quality.sh` 依次跑覆盖率门与变异强度门，全过退出 0，任一不达标退出 1；纳入契约 `verification_command`（`bash tests/run.sh && bash tests/quality.sh`），W2 验证必须复跑。日常单测 `bash tests/run.sh` 仍只跑功能测试，不拖慢每次运行。

### 7. `SKILL.md` 三处白名单位置

- 第 27 行：改为 `link.sh lint` 覆盖 11 条可静态检查的静默失效（规则 1–4、6–12）；第 5 条（记忆 200 行/16KB）由 `memory.sh lint` 负责；第 12b 条（Claude 记忆以 cwd 为基准）是运行时约束，lint 不判。
- 第 83 行：`- [ ] 可移植性 lint 规则` → `- [x] 可移植性 lint 规则`。
- 下一步列表新增一条未勾选待办：`- [ ] 调研 Claude Code / OpenCode 的记忆如何与 pi 兼容`。

## 曾考虑的方案

- **入口**：独立 `lint.sh`（需复制 frontmatter 解析或抽公共库，两份实现会漂移）落选；并入 `link.sh --check`（「漂移=1」与「违规=1」语义混合、无法只跑 lint）落选；选 `link.sh lint` 子命令复用现有解析与 agent 发现逻辑。
- **检查对象**：只查 canonical 源（规则 6–11 是对产物形态的检查，重新建模等于重写渲染器）落选；只查纯渲染预期（渲染器由本仓库自身生成，除非写坏否则规则 6–11 永远无法触发、测试造不出违规夹具，且真正被 harness 加载的是磁盘那份）落选；选 canonical + 已落盘目标文件——实际被加载的就是磁盘文件，夹具可直接落盘触发每条规则。
- **规则 4 判据口径**：放行 `scope: user`（与 `memory-spec.md`「唯一注入槽只给项目级」冲突、且缺 pi 侧语义证据）落选；选 `scope == project`。
- **规则 5 归属**：C3 lint 重复实现或交叉调用 `memory.sh lint`（跨域依赖、逻辑漂移）落选；选不重复（已在 `memory.sh lint`）。
- **规则 12b**：做 cwd warning（结果依赖调用位置，CI 误报）落选；做静态字段代理（覆盖不了「不在项目根运行」）落选；选文档约束。

## 交付物

- `skills/open-agent-creator/scripts/link.sh`：新增 `lint` 子命令与规则 1–4、6–12 检查（单文件内新增函数，不改 `render` / `--check` / `--report` 行为）。
- 新建 `tests/test_ac36.sh` … `tests/test_ac41.sh`（一一对应 6 条 Success Criteria；`tests/run.sh` 靠 glob 自动聚合，无需改动）。
- 新建 `tests/coverage.sh`（行覆盖率门）、`tests/mutation.sh`（变异测试强度门）、`tests/quality.sh`（两项质量门入口）。
- `skills/open-agent-creator/SKILL.md` 三处（第 27 行、第 83 行、下一步新增调研待办）。

## 验证方式

- `bash tests/run.sh` 全绿 + `bash tests/quality.sh` 全绿（契约 `verification_command` = `bash tests/run.sh && bash tests/quality.sh`）；既有 35 个测试保持通过，新增 6 个测试（`test_ac36.sh`–`test_ac41.sh`）与 6 条功能 Success Criteria 一一对应，覆盖全部 11 条规则（ac36 合规基线、ac37 规则 1/2/3、ac38 规则 4、ac39 规则 10/11、ac40 规则 6/7/8/9、ac41 规则 12 与边界）；`tests/quality.sh` 输出覆盖率与测试强度实测数值并断言 >80% 与 >60%。
- 每个测试用 `setup_env` 临时 `HOME` 与 `make_agent_repo` / `make_harnesses` 夹具，真实运行 `link.sh lint`（及必要的 `render`），断言退出码、输出行中的规则编号与静默输出。
- 规则 6–12 的违规夹具直接向 `<HOME>` 目标路径写入坏文件（或改 canonical 制造规则 1–4/12 违规），不依赖真实 harness 安装。

## 留给实现者的判断

- 规则 4 的 `memory` 行内 map 解析细节（引号、空格、键顺序）由实现定，只要合法示例通过、判据所列违规全部被检出。
- 违规行 `<detail>` 的具体措辞由实现定；测试只断言前缀 `lint violation:`、agent 名、规则编号。
- 规则 12 的续行/注释细节按行级解析实现，不追求完整 YAML 语法兼容；空行与 `#` 注释行合法（豁免）。
- 规则 2 的列表形态判定可看原始行文本或解析后类型（`isinstance(val, list)`），两者皆可，只要夹具覆盖 `tools: [read, grep]`。
- 规则 9 的 `name` 缺失同样违规；`targets:` 非法先于规则检查（先全量解析 targets 再跑规则）；pi 目标位若是真实文件不算 lint 违规（归 `--check` 漂移）。
- 单规则违规夹具除断言目标规则编号出现外，还应断言其它规则编号不出现，以钉住「只报该规则」的行为；例外：规则 12 连带用例（canonical 写坏连带规则 1；OpenCode 目标写坏连带规则 8/9）不做「其它编号不出现」断言。
- 白名单类规则（规则 7/10）的测试夹具逐 key 单独造（`targets:`、`memory:`、`permission:`、`hooks`、`PreToolUse` 各一个文件），否则「白名单增删一个 key」类变异体会全存活。
- 覆盖率统计的行集合（是否计入注释/空行/不可达分支）、python3 shim 拦截细节、变异算子具体清单由实现定，只要阈值口径与可复跑性满足设计。
- 边界用例：`permission: {bash: deny}` 仍按规则 3 报违规（保守口径，canonical 契约不含 `permission` 字段）；OpenCode `tools: {read: false}` 合法（bool map）；规则 12 失败后宽松解析可能得到 `{}` 并连带触发规则 1，测试只断言某条违规存在、不断言唯一输出行。
- 多条违规的输出顺序按 agent 字典序遍历、规则编号升序即可，测试不依赖顺序。

## 拆分决定

single change：C3 与 C4 无依赖（C3 改 `link.sh`、测试与 `SKILL.md` 三处；C4 是自我进化流程），按原顺序先做 C3，C4 另立 change（Q5）。规则 5 与 12b 的归属已在本设计定清，不再拆 change。
