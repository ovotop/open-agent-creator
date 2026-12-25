## 1. link.sh lint 子命令与规则

- [x] 1.1 在 `skills/open-agent-creator/scripts/link.sh` 新增 `lint` 子命令与参数解析：`--repo <dir>`（缺省当前目录）、`--agent <name>`；未知参数、`--repo` 不存在、`--agent` 不存在退 2；`targets:` 非法（复用 `parse_targets`）先于规则检查退 2
- [x] 1.2 实现严格行级 frontmatter 校验（规则 12：首行 `---`、闭合 `---`、围栏内非空白非注释行匹配 `key:` 或为有前序 key 的续行；空行与 `#` 注释合法），与宽松解析解耦，不复用 `parse_frontmatter` 的静默行为
- [x] 1.3 实现 canonical 规则 1/2/3/4：缺 `description`（规则 1）；`tools` 含 `{`/`}`、`[`/`]`、大写、独立词 `inherit`（规则 2，空值不报）；`permission` 值按词匹配 `bash`（规则 3）；`memory` 需 `scope == project`、`path` 为单段相对名且等于文件名 stem（规则 4，允许含点 stem）
- [x] 1.4 实现已落盘 Claude 目标文件规则 10/11（仅 `targets` 含 `claude` 且文件存在）：key ⊆ {name, description, tools, model}（规则 10）；`tools` 必须是逗号分隔 CSV，禁 `{`/`}` map 与 `[`/`]` 列表形态（规则 11）
- [x] 1.5 实现已落盘 OpenCode 目标文件规则 6/7/8/9（仅 `targets` 含 `opencode` 且文件存在）：`tools` 必须是 `{name: bool}` map（规则 6，空 map `{}` 合法）；key ⊆ {name, description, mode, tools, model}（规则 7）；`mode == subagent`（规则 8）；`name` 存在且 == 文件名 stem（规则 9）
- [x] 1.6 实现输出与退出码：违规逐条 `lint violation: <agent>: <rule>: <detail>` 输出到 stdout，检查完所有 agent 与规则不早停后退出 1；合规静默退出 0；目标文件/父目录不存在或不属于 `targets` 时跳过对应产物规则且不输出；不改 `render` / `--check` / `--report` 既有行为

## 2. 功能测试（6 个新建测试文件）

- [x] 2.1 新建 `tests/test_ac36.sh`（SC1）：合规 canonical + 合法三端目标文件 → `link.sh lint` 零退出且输出为空；`--repo` 缺省当前目录可用
- [x] 2.2 新建 `tests/test_ac37.sh`（SC2）：规则 1（缺 description）、规则 2（map / 列表 / 大写 / inherit 逐夹具；空值不报）、规则 3（标量/列表/map 含 bash）逐个断言退出 1、输出含 `lint violation:`、agent 名与对应规则编号，且其它规则编号不出现
- [x] 2.3 新建 `tests/test_ac38.sh`（SC3）：规则 4 逐夹具（缺 scope、缺 path、scope=user、path 含 `/`、`\`、`~` 前缀、`.`、`..`、≠ stem）退 1；合法 `{scope: project, path: <stem>}` 与含点 stem（`a.b`）通过
- [x] 2.4 新建 `tests/test_ac39.sh`（SC4）：已落盘 Claude 目标文件逐 key 触发规则 10（hooks / PreToolUse / 白名单外 key 各单独夹具）与规则 11（tools 写 map、写 `[...]` 列表）退 1；合规 Claude 文件通过
- [x] 2.5 新建 `tests/test_ac40.sh`（SC5）：已落盘 OpenCode 目标文件触发规则 6（CSV；`{read: false}` 与 `{}` 合法）、规则 7（targets / memory / permission 等白名单外 key 逐 key 单独夹具）、规则 8（缺 mode / 非 subagent）、规则 9（缺 name / name ≠ stem）退 1；合规 OpenCode 文件通过
- [x] 2.6 新建 `tests/test_ac41.sh`（SC6）：规则 12（首行非 `---`、缺闭合 `---`、非法行）退 1，注释行与空行合法；`targets: [pi]` 时 Claude/OpenCode 规则不适用；目标文件缺失与 targets 外额外文件跳过不误报；targets 非法、`--repo`/`--agent` 不存在、未知参数退 2；多 agent 多违规逐条输出不早停；规则 12 连带用例（canonical 连带规则 1；OpenCode 连带规则 8/9）不断言「其它编号不出现」
- [x] 2.7 运行 `bash tests/run.sh` 全绿（既有 35 个 + 新增 6 个），并对新增断言做「删掉目标句 → 必红」自检

## 3. 脚本质量门（覆盖率与测试强度）

- [x] 3.1 新建 `tests/coverage.sh`：临时 `HOME` 下用 `python3` shim 拦截 `link.sh` 的 `python3 -` 调用；自写 runner 调用 `trace.Trace` API（`count=1`，`infile`/`outfile` 归并），捕获 `SystemExit` 后以原退出码退出（保证 `assert_rc` 与 `memory.sh` 0/1/2 语义不变）；按内容哈希只统计 `link.sh`；运行所有引用 `$LINK` 的测试并汇总命中/可执行行，覆盖率 > 80% 通过，否则退 1 并打印映射回 `link.sh` 的未覆盖行号
- [x] 3.2 新建 `tests/mutation.sh`：对 `link.sh` 中 lint 相关实现（lint 入口、严格 frontmatter 校验、规则 1–4 与 6–12，按函数/标记区域圈定，不碰未改动 render/check/report 代码）施加三类变异（条件取反、规则编号/关键词常量替换、白名单集合增删一个）；`total` 只计语法有效变异体；每个变异体跑 `test_ac36.sh`–`test_ac41.sh`，任一失败即 killed；强度 = killed/total > 60% 通过，否则退 1 并打印存活变异体；运行前备份、`trap` 恢复 `link.sh`
- [x] 3.3 新建 `tests/quality.sh`：依次跑覆盖率门与变异强度门，输出实测覆盖率高/强度数值与通过判定，全过退出 0，任一不达标退出 1
- [x] 3.4 运行 `bash tests/quality.sh`，确认覆盖率 > 80%、测试强度 > 60% 并记录实测数值；确认变异运行后 `link.sh` 复原（git diff 无残留）

## 4. SKILL.md 三处白名单更新

- [x] 4.1 更新第 27 行 lint 条数表述：`link.sh lint` 覆盖 11 条可静态检查的静默失效（规则 1–4、6–12）；第 5 条由 `memory.sh lint` 负责；第 12b 条是运行时约束，lint 不判
- [x] 4.2 第 83 行 `- [x] 可移植性 lint 规则` → `- [x] 可移植性 lint 规则`
- [x] 4.3 下一步列表新增未勾选待办：`- [x] 调研 Claude Code / OpenCode 的记忆如何与 pi 兼容`
