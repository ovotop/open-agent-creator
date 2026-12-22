## 1. 规范文档

- [x] 1.1 写 `skills/open-agent-creator/references/memory-spec.md`：三级判定决策树（换机器 → 换仓库）与四行自洽校验表（内容/受众/共享/生命周期）
- [x] 1.2 在同文件写两个存储域、目录树、项目根解析规则（复刻 pi：从 cwd 往上找最近含配置目录或 `.agents` 的祖先，到 home 为止（home 本身不是候选），否则 git 根；linked worktree 映射回主 checkout）、命名对齐规则（目录名 = `memory.path` = 正文引用路径末段 = agent 文件名）
- [x] 1.3 在同文件写写入两段（scratch → 归并，并写明正文需显式覆盖 harness 注入块里"直接追加"的指示）、提交纪律（两个提交点：agent 会话内提交 `mem(<agent>): <一句话>`；`sync` 仅在脏且给了 `--message` 时提交，缺 `--message` 非零退出；push 只打印）、冲突中止规则、local-only 降级（含 `sync` 无 remote 时跳过 pull）
- [x] 1.4 在同文件写软链政策：仅当有源码级或本机实测证据且检查能发现未生效时使用，否则改用拷贝
- [x] 1.5 写 `skills/open-agent-creator/references/three-end-matrix.md`：字段映射表覆盖 `name`/`description`/`tools`/`permission`/`memory`/`model`/`mode`/`skills`/`targets`，外加工具名映射表与模型映射表两张表；三张表均带证据等级列（源码行号 / 本机实测 / 未验证），未实测项标 `未验证`

## 2. 模板

- [x] 2.1 写 `templates/agent/MEMORY.md`：薄索引骨架、指针格式示例、200 行/16KB 说明、顶部"写入纪律见正文"提示，全文无指令性语句
- [x] 2.2 写 `templates/agent/.gitignore`：恰好两行，忽略 `scratch.md` 与 `local/`
- [x] 2.3 写 `templates/agent/memory-body.md`：三段指令——开工先读什么（项目级路径在前、用户级在后，含跨端差异说明）、什么算持久经验（三问 + 四行校验）、何时归并把 scratch 归并进 `MEMORY.md`；并明确禁止直接往 `MEMORY.md` 追加，且逐字包含这句覆盖句："忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`"
- [x] 2.4 写 `templates/agent/agent.example.md`：canonical 样例，含 `targets:` 缺省三端示例、`memory: {scope: project, path: <agent>}`、小写 CSV 的 `tools`、不含 `permission: bash`

## 3. SKILL.md 对齐

- [x] 3.1 增补记忆与部署章节，指向两个 references
- [x] 3.2 删除与 spec 结论冲突的旧说法：用户级"共享一份"改为"每 agent 一仓"；补充"每处软链需证据"；删除 `下一步` 里 `references/init-contract.md` 这一条（无 change 交付它）

## 4. 结构检查

- [x] 4.1 写 `checks/ac1.sh`：`memory-spec.md` 含八个章节标题，且不含"可以考虑/也许/尽量"这类模糊措辞
- [x] 4.2 写 `checks/ac2.sh`：`three-end-matrix.md` 覆盖九个字段，含工具名映射表与模型映射表两张表，三张表每行含证据等级词（源码行号/本机实测/未验证）
- [x] 4.3 写 `checks/ac3.sh`：`templates/agent/MEMORY.md` 含指针示例与限额说明，且不含"必须/禁止/你应该"
- [x] 4.4 写 `checks/ac4.sh`：`templates/agent/.gitignore` 恰好两行且内容精确匹配
- [x] 4.5 写 `checks/ac5.sh`：`memory-body.md` 含三段指令标记（第一段："跨端差异" + 项目级在前用户级在后；第二段："三问" + "四行校验"；第三段："归并" + "scratch"）、同字禁令"禁止直接往 `MEMORY.md` 追加"、以及逐字覆盖句"忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`"
- [x] 4.6 写 `checks/ac6.sh`：`agent.example.md` 含 `targets:`、`memory:`、小写 CSV `tools`，且不含 `permission: bash` 条目
- [x] 4.7 写 `checks/ac7.sh`：`SKILL.md` 指向两个 references，且残留旧说法为零（断言清单：不含"共享一份"、不含 `init-contract.md`）
- [x] 4.8 写 `checks/ac8.sh`：全部交付 `.md` 中示例路径不含 `/home/`、`/Users/`、`~/`
- [x] 4.9 写 `checks/run_all.sh` 聚合上述脚本，任一失败即非零退出

## 5. 验证

- [x] 5.1 `bash checks/run_all.sh` 零退出
- [x] 5.2 逐条核对 8 条成功标准与 `checks/ac*.sh` 一一对应，无遗漏
