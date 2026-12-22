---
change_name: agent-memory-spec
design_doc: docs/superpowers/specs/2026-12-21-agent-memory-and-deployment-design.md
spec_impact: openspec
verification: structural
verification_command: bash checks/run_all.sh
tier: M
tier_source: heuristic
behavior_change: true
scope_file_count: 8
scenario_count: 8
handoff: .omo/handoff/handoff-agent-memory-2026-12-18.md
handoff_brainstorming: none
visible_decisions: "意图与为什么 | no decision — 陈述目标与动机; 目标 | no decision — 由问题陈述推出; 非目标 | no decision — 用户 2026-12-21 已定：本次只做 C1+C2 范围内的 C1a/C1b，C3/C4 各占一个会话（handoff §9.2）; 反目标（技术上跑通也算失败） | no decision — 失败定义; 约束（实测与观测事实，不要再推翻） | no decision — 源码行号级或本机实测事实; 方案 | Q1 三级判定用决策树还是四维评分（已定：决策树，用户 2026-12-21「其他按你推荐的」）; 方案 | Q2 唯一的 memory 槽给项目级还是用户级（已定：项目级，同上）; 方案 | Q3 记忆提交时机（已定：A agent 自动 commit，用户回复 a）; 方案 | Q4 rebase 冲突一律中止报人（已定：中止，同上）; 方案 | Q5 生成物不入库及 30s/500 token 阈值（已定：不入库，用户给出阈值判据）; 方案 | Q6 Claude 侧是否用软链并声明 memory（已改：零软链、不声明 memory，good）; 方案 | Q7 memory.sh CLI 契约（已定：scope 显式传、--local 才改 gitignore，同上）; 曾考虑的方案 | no decision — 已落选记录，保留理由; 交付物 | no decision — 由方案直接推导; 验证方式 | Q8 mixed-scope 处置（已定：拆 C1a/C1b 两遍流水线，用户 2026-12-21 明确指示）; 留给实现者的判断 | no decision — 显式留给实现者; 拆分决定（取代原「已知偏离」） | Q8 同上（已定：拆，不申请混合档豁免）"
approved_at: 2026-12-22T13:42:35+08:00
approval_token: "approve agent-memory-spec"
design_doc_sha256: 06346640cbf79493337141fbfba2d33005ae76cf973f53bb51d5e82640db0cf4
---

## Problem Statement

`open-agent-creator` 仓库只有骨架：没有一份规范能照做。而它要解决的问题失效方式全是静默的——记忆目录软链了就注入空字符串、`MEMORY.md` 超 200 行就被无标记截断、三端 frontmatter 类型互斥导致抄错一个字段就零工具。这些事实散落在本机 handoff 里，不入库、不可被使用者读到，也就无法阻止下一个人重踏。本 change 只交付规范与模板（不含任何可执行脚本），让「怎么记、记到哪一层、三端哪里不一样」变成仓库里可读、可结构校验的文档。

## Scope

- skills/open-agent-creator/references/memory-spec.md
- skills/open-agent-creator/references/three-end-matrix.md
- skills/open-agent-creator/templates/agent/agent.example.md
- skills/open-agent-creator/templates/agent/MEMORY.md
- skills/open-agent-creator/templates/agent/.gitignore
- skills/open-agent-creator/templates/agent/memory-body.md
- skills/open-agent-creator/SKILL.md
- checks/ac*.sh + checks/run_all.sh

## Non-Goals

- 不交付任何可执行脚本（`memory.sh`、`link.sh`）——属 C1b。
- 不实现 12 条可移植性 lint 的完整集合（留 C3）。
- 不实现自我进化闭环（留 C4）。
- 不修改 `~/.pi/agent/npm/node_modules` 下任何源码。

## Success Criteria

- `references/memory-spec.md` 含八个可照做的章节：三级判定决策树、四行自洽校验表、两个存储域、目录树与项目根解析规则（复刻 pi：从 cwd 往上找最近含配置目录或 `.agents` 的祖先，到 home 为止（home 本身不是候选），否则 git 根；linked worktree 映射回主 checkout）、写入两段（scratch → 归并）、提交与冲突规则（两个提交点：agent 会话内提交；`sync` 仅在工作区有未提交记忆变更且给了 `--message` 时提交，缺失则非零退出）、local-only 降级（含 `sync` 无 remote 时跳过 pull）、软链政策；且每章节用祈使句写清"做什么"，不含"可以考虑"式模糊措辞。
- `references/three-end-matrix.md` 给出三端 frontmatter 字段映射表（`name`/`description`/`tools`/`permission`/`memory`/`model`/`mode`/`skills`/`targets`），以及工具名映射表与模型映射表两张表；三张表均带证据等级列，每行取值为源码行号 / 本机实测 / 未验证，未验证项显式标 `未验证`。
- `templates/agent/MEMORY.md` 是薄索引骨架：含指针格式示例、200 行与 16KB 限制的说明、顶部"写入纪律见正文"提示，且全文不含指令性语句（"必须""禁止""你应该"）。
- `templates/agent/.gitignore` 恰好忽略 `scratch.md` 与 `local/`，不多不少。
- `templates/agent/memory-body.md` 含三段指令：开工先读什么（项目级路径在前、用户级在后，含跨端差异说明）、什么算持久经验（三问 + 四行校验）、何时归并把 scratch 归并进 MEMORY.md；并明确禁止直接往 `MEMORY.md` 追加，且逐字包含这句覆盖句："忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`"。
- `templates/agent/agent.example.md` 是可用的 canonical 样例：`targets:` 缺省三端示例、`memory: {scope: project, path: <agent>}`、`tools` 为小写 CSV、不含 `permission: bash` 条目。
- `SKILL.md` 增加记忆与部署章节并指向两个 references；同一文件内不得残留与 spec 结论冲突的旧说法（例如"用户级走共享文件"若已被"每 agent 一仓"取代则删除）。
- 全部交付的 `.md` 中，示例路径不得出现绝对路径或 `~`（`/home/`、`/Users/`、`~/`），跨端路径用占位符表达。

## Split Decision

split into 2 changes：`agent-memory-spec`（本契约，文档档 structural）→ `agent-memory-tooling`（代码档 code-test）。理由：omwf 的 mixed-scope 规则要求两个验证档独立，用户 2026-12-21 明确指示"走两遍流水线"。串行顺序不可颠倒：C1b 的测试夹具（模板与章节约定）由本 change 产出。
