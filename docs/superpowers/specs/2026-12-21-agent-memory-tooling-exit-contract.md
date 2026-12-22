---
change_name: agent-memory-tooling
design_doc: docs/superpowers/specs/2026-12-21-agent-memory-and-deployment-design.md
spec_impact: openspec
verification: code-test
verification_command: bash tests/run.sh
tier: M
tier_source: heuristic
behavior_change: true
scope_file_count: 3
scenario_count: 8
series: 2 of 2
depends_on: agent-memory-spec
handoff: .omo/handoff/handoff-agent-memory-2026-12-18.md
handoff_brainstorming: none
visible_decisions: "意图与为什么 | no decision — 陈述目标与动机; 目标 | no decision — 由问题陈述推出; 非目标 | no decision — 用户 2026-12-21 已定范围与串行顺序; 反目标（技术上跑通也算失败） | no decision — 失败定义; 约束（实测与观测事实，不要再推翻） | no decision — 源码行号级或本机实测事实; 方案 | Q1 三级判定用决策树还是四维评分（已定：决策树）; 方案 | Q2 唯一的 memory 槽给项目级还是用户级（已定：项目级）; 方案 | Q3 记忆提交时机（已定：A agent 自动 commit）; 方案 | Q4 rebase 冲突一律中止报人（已定：中止）; 方案 | Q5 生成物不入库及 30s/500 token 阈值（已定：不入库）; 方案 | Q6 Claude 侧是否用软链并声明 memory（已改：零软链、不声明 memory）; 方案 | Q7 memory.sh CLI 契约（已定：scope 显式传、--local 才改 gitignore）; 曾考虑的方案 | no decision — 已落选记录; 交付物 | no decision — 由方案直接推导; 验证方式 | Q8 mixed-scope 处置（已定：本 change 为拆出的代码档）; 留给实现者的判断 | no decision — 显式留给实现者; 拆分决定（取代原「已知偏离」） | Q8 同上（已定：拆，本契约为第 2 个）"
approved_at: pending-receipt
approval_token: "approve agent-memory-tooling"
design_doc_sha256: b11f3d4705ba887e404adaf40fa9c4a84762c6a6350f1d30dec98daab4470294
---

## Problem Statement

规范与模板（`agent-memory-spec`）落库后，仍需有人把「记忆能否同步、三端是否一致」从人工维护变成一条命令。今天的失效应是静默的：拷贝替代软链会让记忆悄悄变旧、三端各存一份会让 Claude 里的 agent 与 pi 里的行为不同而无人发现。本 change 交付 `scripts/memory.sh`、`scripts/link.sh` 与行为测试，让这两类漂移变成非零退出码。

## Scope

- skills/open-agent-creator/scripts/memory.sh
- skills/open-agent-creator/scripts/link.sh
- tests/run.sh

## Non-Goals

- 不修改 `agent-memory-spec` 已交付的规范与模板文件（若实现发现规范有误，须回到该 change 修正，不在本 change 里顺手改文档）。
- 不实现 12 条可移植性 lint 的完整集合（留 C3）。
- 不实现自我进化闭环（留 C4）。
- 不执行 `git push`（AGENTS.md 禁止；`sync` 只打印 push 命令）。

## Success Criteria

- `memory.sh init` 在无 `--remote` 时建普通目录并报告 local-only；带 `--remote` 时 clone 成功且 remote 正确；`--scope project` 时只建目录、不建任何 Claude 侧路径，且默认不改项目 `.gitignore`（带 `--local` 才追加）；`--scope project` 未给 `--project-root` 时复刻 pi 的根解析（从 cwd 往上找最近含配置目录或 `.agents` 的祖先，到 home 为止（home 本身不是候选），否则 git 根；linked worktree 映射回主 checkout），连 git 根也找不到时报错退出（不静默落到 cwd）。
- `memory.sh sync` 在工作区有未提交的记忆变更（`MEMORY.md` 或 `notes/*`）**且给了 `--message <一句话>`**时执行 pull --rebase → lint → commit 一次（message 恰为 `mem(<agent>): <一句话>`）并在 stdout 打印 push 命令；工作区脏但未给 `--message` 时非零退出（退出码 2）且不提交；工作区干净时不产生 commit，但仍打印 push 命令；无 remote 时跳过 pull 与 push 打印、只跑 lint、零退出并说明本地模式（**优先级**：本地模式只豁免 pull 与 push 打印，脏且缺 `--message` 仍退出 2）。
- `memory.sh sync` 遇 rebase 冲突时非零退出、不产生 commit、且工作区保留冲突现场供人裁决。
- `memory.sh lint` 对 8 类违规逐个报错并非零退出（绝对路径或 `~`、`---` 开头、超 200 行或 16KB、`scratch.md` 或 `local/` 未被 ignore、指令性语句、疑似密钥、断链指针、软链与根解析），对合规文件零退出；其中"软链与根解析"包括：记忆根、路径任一级或 `MEMORY.md` 任一为软链，或解析出的记忆目录不是 pi 会选的那个根（从 cwd 往上找最近含配置目录或 `.agents` 的祖先，到 home 为止（home 本身不是候选），否则 git 根；linked worktree 映射回主 checkout）；本条**有意严于 pi**（pi 只拒绝指向根外的软链，本 lint 把任一级软链都判违规）。
- `link.sh render` 为三个 harness 各产出目标文件（pi 为指向 canonical 的软链），不创建 `dist/`，不修改 git 索引。
- `link.sh --check` 在漂移时非零退出并输出双向 diff，一致时零退出且静默，目标 harness 目录不存在时跳过并说明原因。
- `targets: [pi]` 时只产出 pi 软链，另两端不产出文件；OpenCode 产物中不含 `targets:` 与 `memory` 字段；`targets:` 取值非法（非 `pi`/`claude`/`opencode` 或空列表）时报错并非零退出。
- `link.sh --check --report` 输出每个 agent 的渲染耗时与 token 估算（估算方法固定为 `字节数 / 4` 取整，并标明是估算值），并在超 30s 或 500 token 时打印"考虑改为提交生成物"的告警。

## Split Decision

split into 2 changes，本契约为第 2 个（`series: 2 of 2`）。上游 `agent-memory-spec` 必须先归档：本 change 的测试夹具直接引用 `templates/agent/MEMORY.md` 的章节约定与 `templates/agent/.gitignore` 的内容。顺序不可颠倒。
