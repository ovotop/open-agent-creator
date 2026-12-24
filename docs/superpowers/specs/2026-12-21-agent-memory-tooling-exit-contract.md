---
change_name: agent-memory-tooling
design_doc: docs/superpowers/specs/2026-12-21-agent-memory-and-deployment-design.md
spec_impact: openspec
verification: code-test
verification_command: bash tests/run.sh
tier: M
tier_source: heuristic
behavior_change: true
scope_file_count: 4
scenario_count: 8
series: 2 of 2
depends_on: agent-memory-spec
handoff: .omo/handoff/handoff-agent-memory-2026-12-18.md
handoff_brainstorming: none
visible_decisions: "意图与为什么 | no decision — 陈述目标与动机; 目标 | no decision — 由问题陈述推出; 非目标 | no decision — 用户 2026-12-21 已定范围与串行顺序; 反目标（技术上跑通也算失败） | no decision — 失败定义; 约束（实测与观测事实，不要再推翻） | no decision — 源码行号级或本机实测事实; 方案 | Q1 三级判定用决策树还是四维评分（已定：决策树）; 方案 | Q2 唯一的 memory 槽给项目级还是用户级（已定：项目级）; 方案 | Q3 记忆提交时机（已定：A agent 自动 commit）; 方案 | Q4 rebase 冲突一律中止报人（已定：中止）; 方案 | Q5 生成物不入库及 30s/500 token 阈值（已定：不入库）; 方案 | Q6 Claude 侧是否用软链并声明 memory（已改：零软链、不声明 memory）; 方案 | Q7 memory.sh CLI 契约（已定：scope 显式传、--local 才改 gitignore）; 方案 | Q9 sync 的 project scope 语义（已定：sync 仅支持 user scope，project 传 sync 退 2）; 方案 | Q10 link.sh canonical 定位（已定：--repo 可选、缺省当前目录，发现 <repo>/agents/*.md）; 曾考虑的方案 | no decision — 已落选记录; 交付物 | no decision — 由方案直接推导; 验证方式 | Q8 mixed-scope 处置（已定：本 change 为拆出的代码档）; 留给实现者的判断 | no decision — 显式留给实现者; 拆分决定（取代原「已知偏离」） | Q8 同上（已定：拆，本契约为第 2 个）; 拆分决定（取代原「已知偏离」） | Q11 SKILL.md 三处陈旧条目的归属（已定：由 C1b 更新这三处）"
approved_at: 2026-12-24T23:08:05+08:00
approval_token: "approve agent-memory-tooling"
design_doc_sha256: 23197d170c7586833bab87d753033e9099df0ac434c3bbd2d378112e93c851b9
---

## Problem Statement

规范与模板（`agent-memory-spec`）落库后，仍需有人把「记忆能否同步、三端是否一致」从人工维护变成一条命令。今天的失效应是静默的：拷贝替代软链会让记忆悄悄变旧、三端各存一份会让 Claude 里的 agent 与 pi 里的行为不同而无人发现。本 change 交付 `scripts/memory.sh`、`scripts/link.sh` 与行为测试，让这两类漂移变成非零退出码。

## Scope

- skills/open-agent-creator/scripts/memory.sh
- skills/open-agent-creator/scripts/link.sh
- tests/run.sh
- skills/open-agent-creator/SKILL.md（仅三处：`下一步` 待办勾选、目录里 `(scripts/ 待实现)` 说明、第 27 行 lint 覆盖条数表述）

## Non-Goals

- 不修改 `agent-memory-spec` 已交付的规范与模板文件（若实现发现规范有误，须回到该 change 修正，不在本 change 里顺手改文档）。唯一例外是 `skills/open-agent-creator/SKILL.md` 中因脚本落地而失真的三处（待办勾选、目录说明、第 27 行 lint 条数表述），已在 Scope 里白名单列出。
- 不实现 12 条可移植性 lint 的完整集合（留 C3）。
- 不实现自我进化闭环（留 C4）。
- 不执行 `git push`（AGENTS.md 禁止；`sync` 只打印 push 命令）。

## Success Criteria

- `memory.sh init`（`--scope user`）：无 `--remote` 时用 `git init` 建无 remote 的独立 git 工作副本并报告 local-only；带 `--remote` 时 clone 成功且 remote 正确；**在本地模式目录上再跑 `init --remote` 转为同步模式且已有 `MEMORY.md` / `notes/*` / `scratch.md` 原样保留、不被覆盖**；重复 `init --remote` 幂等，目录已存在且未给 `--remote` 也幂等零退出并报告当前形态，fetch 失败退 2 且不回滚本地内容；`--scope project` 时只建目录、不建任何 Claude 侧路径，且默认不改项目 `.gitignore`（带 `--local` 才追加），project 重入幂等零退出；`--scope project` 未给 `--project-root` 时复刻 pi 的根解析（从 cwd 往上找最近含配置目录或 `.agents` 的祖先，到 home 为止（home 本身不是候选），否则 git 根；linked worktree 映射回主 checkout），连 git 根也找不到时报错退出（退出码 2，不静默落到 cwd）；参数组合非法（`--remote` 配 project、`--local` 配 user、`--project-root` 配 user）时报用法错误退出 2。
- `memory.sh sync`（仅 `--scope user`）在工作区有未提交的记忆变更（`MEMORY.md` 或 `notes/*`）**且给了 `--message <一句话>`**时执行 `pull --rebase --autostash`（未提交改动由 autostash 暂存并在 rebase 后恢复）→ lint → commit 一次（message 恰为 `mem(<agent>): <一句话>`）并在 stdout 打印 push 命令（测试夹具中 remote 已分叉且工作区脏）；工作区脏但未给 `--message` 时在 pull 之前退出 2、不提交；工作区干净时不产生 commit，但仍打印 push 命令；无 remote 时跳过 pull 与 push 打印、只跑 lint（**以及给了 `--message` 时的提交**）、零退出并说明本地模式（**优先级**：本地模式只豁免 pull 与 push 打印，脏且缺 `--message` 仍退出 2，lint 失败仍退出 1）；测试含 `local + 脏 + --message → 恰一次 mem(<agent>) commit、零退出` 断言；`sync --scope project` 报用法错误退出 2。
- `memory.sh sync` 遇 rebase 冲突（或 autostash 恢复冲突）时退出码 2、不产生 commit、工作区保留冲突现场供人裁决，未提交改动保留在 git stash 并在 stderr 提示位置、不丢内容（夹具前提：remote 已分叉且含冲突提交、工作区脏、调用带 `--message`；autostash 恢复冲突用另一夹具，同一退出码与不 commit 语义）。
- `memory.sh lint` 对 8 类违规逐个报错并退出码 1（每类的触发定义与检查范围逐类见设计 §7；指令词为“必须/禁止/你应该”；密钥模式为 `AKIA…`、`BEGIN … PRIVATE KEY`、`sk-…`、`password|secret|token|api_key` 赋值；指针为 `](notes/...)`），对合规文件零退出；`lint --scope both` 任一域缺失退出 2；其中“软链与根解析”包括：记忆根、路径任一级或 `MEMORY.md` 任一为软链，或解析出的记忆目录不是 pi 会选的那个根（从 cwd 往上找最近含配置目录或 `.agents` 的祖先，到 home 为止（home 本身不是候选），否则 git 根；linked worktree 映射回主 checkout）；本条**有意严于 pi**（pi 只拒绝指向根外的软链，本 lint 把任一级软链都判违规）。
- `link.sh render [--repo <dir>] [--harness pi|claude|opencode|all]` 在 `$HOME` 下的三个 harness 目录（测试里以临时 `HOME` 自建）各产出目标文件（pi 为指向 canonical 的软链），`--repo` 缺省为当前目录、canonical 从 `<repo>/agents/*.md` 发现、无 `--agent` 遍历全部，`--harness` 缺省 `all`、指定单端时只渲染该端，不创建 `dist/`，不修改 git 索引；渲染产物中 `memory` 字段只出现在 pi 那份，Claude 那份不含 `memory`；指定 `--agent` 文件不存在时报错退出 2。
- `link.sh --check` 在漂移时退出码 1 并输出双向 diff（缺文件 / 多文件 / 内容不同三类），一致时零退出且静默，目标 harness 目录不存在时跳过并说明原因；pi 软链被改为悬空或解析目标不一致时判为漂移退出 1。
- `targets: [pi]` 时只产出 pi 软链，另两端不产出文件；OpenCode 产物中不含 `targets:` 与 `memory` 字段；`targets:` 取值非法（非 `pi`/`claude`/`opencode` 或空列表）时报错并退出 2。
- `link.sh --check --report` 输出每个 agent 的渲染耗时与 token 估算（估算方法固定为 `floor(渲染产物字节数 / 4)`，并标明是估算值），并在单 agent 耗时 ≥ 30s 或 ≥ 500 token 时打印“考虑改为提交生成物”的告警（测试用 ≥ 500 token 夹具断言告警与耗时数值输出）。

## Split Decision

split into 2 changes，本契约为第 2 个（`series: 2 of 2`）。上游 `agent-memory-spec` 必须先归档：本 change 的测试夹具直接引用 `templates/agent/MEMORY.md` 的章节约定与 `templates/agent/.gitignore` 的内容。顺序不可颠倒。
