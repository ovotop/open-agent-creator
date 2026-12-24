# Cross-Check: agent-memory-tooling

| Contract item | Type | Landed in | Status |
|---|---|---|---|
| skills/open-agent-creator/scripts/memory.sh | scope | proposal.md §What Changes / specs/agent-memory/spec.md Requirement:记忆目录初始化、记忆同步命令、同步冲突中止、记忆内容检查 / tasks.md §1-3 | mapped |
| skills/open-agent-creator/scripts/link.sh | scope | proposal.md §What Changes / specs/agent-memory/spec.md Requirement:三端渲染、targets 收窄与校验、三端漂移检查、渲染报告与生成物判据 / tasks.md §4-5 | mapped |
| tests/run.sh | scope | proposal.md §What Changes / tasks.md §6（另见 proposal.md §Impact 验收摘要） | mapped |
| skills/open-agent-creator/SKILL.md（仅三处：待办勾选、目录说明、第 27 行 lint 条数） | scope | proposal.md §What Changes / design.md §Goals / Non-Goals、§Decisions / tasks.md §7 | mapped |
| 不修改 `agent-memory-spec` 已交付的规范与模板（例外：SKILL.md 三处白名单） | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals、§Decisions | mapped |
| 不实现 12 条可移植性 lint 的完整集合（留 C3） | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals | mapped |
| 不实现自我进化闭环（留 C4） | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals | mapped |
| 不执行 `git push`（`sync` 只打印 push 命令） | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / spec.md Scenario:有未提交变更且给了提交信息 | mapped |
| SC1 `memory.sh init`（local-only / clone / 事后补远端 / project 不侵入 / 根解析含 home 边界与 worktree 映射 / 无 git 根退 2 / 非法参数组合退 2） | success-criteria | specs/agent-memory/spec.md Requirement:记忆目录初始化（7 个 Scenario）/ tasks.md 6.2 | mapped |
| SC2 `memory.sh sync`（仅 user / 有变更+`--message` / 脏缺 `--message` 退 2 / 干净不提交仍打印 push / 无 remote 本地模式含提交与优先级 / project 退 2） | success-criteria | specs/agent-memory/spec.md Requirement:记忆同步命令（5 个 Scenario）/ tasks.md 6.3 | mapped |
| SC3 rebase 冲突（退 2、不 commit、保留现场、stash 不丢内容、autostash 恢复冲突同语义） | success-criteria | specs/agent-memory/spec.md Requirement:同步冲突中止（2 个 Scenario）/ tasks.md 6.4 | mapped |
| SC4 `memory.sh lint` 8 类违规逐类报错退 1、合规零退出、`--scope both` 缺失退 2、有意严于 pi | success-criteria | specs/agent-memory/spec.md Requirement:记忆内容检查（10 个 Scenario）/ tasks.md 6.5 | mapped |
| SC5 `link.sh render`（三端齐备、`--repo` 缺省 cwd、`--harness` 缺省 all、不建 dist/、不改 git 索引、memory 只在 pi、`--agent` 不存在退 2） | success-criteria | specs/agent-memory/spec.md Requirement:三端渲染（3 个 Scenario）/ tasks.md 6.6 | mapped |
| SC6 `link.sh --check`（漂移退 1 + 双向 diff、一致静默、缺 harness 跳过、悬空/目标不符软链判漂移） | success-criteria | specs/agent-memory/spec.md Requirement:三端漂移检查（4 个 Scenario）/ tasks.md 6.7 | mapped |
| SC7 `targets: [pi]` 只出 pi、OpenCode 不含 `targets:`/`memory`、非法或空 targets 退 2 | success-criteria | specs/agent-memory/spec.md Requirement:targets 收窄与校验（2 个 Scenario）/ tasks.md 6.8 | mapped |
| SC8 `--report` 输出耗时与 token 估算（`floor(渲染产物字节数 / 4)` 标估算值）、≥30s 或 ≥500 token 告警 | success-criteria | specs/agent-memory/spec.md Requirement:渲染报告与生成物判据（2 个 Scenario）/ tasks.md 6.9 | mapped |
