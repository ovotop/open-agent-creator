## ADDED Requirements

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
