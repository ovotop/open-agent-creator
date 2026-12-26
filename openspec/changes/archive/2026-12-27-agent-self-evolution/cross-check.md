# Cross-Check: agent-self-evolution

| Contract item | Type | Landed in | Status |
|---|---|---|---|
| skills/open-agent-creator/references/evolution.md | scope | proposal.md §What Changes / spec.md Requirement:进化记录的目录与模板、lesson 采集与归并、规则升级阈值与层级、复现真实场景验证、生效观察、回滚与提交、流程门边界与基线回归 / tasks.md §1 | mapped |
| skills/open-agent-creator/templates/evolution/lesson.md | scope | proposal.md §What Changes / spec.md Scenario:目录与模板、lesson 采集 / tasks.md 1.6 | mapped |
| skills/open-agent-creator/templates/evolution/rule.md | scope | proposal.md §What Changes / spec.md Scenario:目录与模板、规则升级 / tasks.md 1.6 | mapped |
| skills/open-agent-creator/templates/evolution/replay.md | scope | proposal.md §What Changes / spec.md Scenario:目录与模板、复现验证 / tasks.md 1.6 | mapped |
| skills/open-agent-creator/templates/evolution/config.md | scope | proposal.md §What Changes / spec.md Scenario:目录与模板、规则升级 / tasks.md 1.6 | mapped |
| skills/open-agent-creator/references/memory-spec.md | scope | proposal.md §What Changes / spec.md Scenario:文档与入口同步 / tasks.md 2.1 | mapped |
| skills/open-agent-creator/references/README.md | scope | proposal.md §What Changes / spec.md Scenario:文档与入口同步 / tasks.md 2.2 | mapped |
| skills/open-agent-creator/SKILL.md | scope | proposal.md §What Changes / spec.md Scenario:文档与入口同步 / tasks.md 2.3 | mapped |
| tests/test_ac47.sh | scope | proposal.md §What Changes / spec.md Scenario:流程门边界与基线回归 / tasks.md 2.4 | mapped |
| openspec/changes/agent-self-evolution/specs/agent-evolution/spec.md | scope | proposal.md §Capabilities / specs/agent-evolution/spec.md / tasks.md 3.7 | mapped |
| openspec/changes/agent-self-evolution/checks/ac1.sh | scope | proposal.md §What Changes / tasks.md 3.1 | mapped |
| openspec/changes/agent-self-evolution/checks/ac2.sh | scope | proposal.md §What Changes / tasks.md 3.2 | mapped |
| openspec/changes/agent-self-evolution/checks/ac3.sh | scope | proposal.md §What Changes / tasks.md 3.3 | mapped |
| openspec/changes/agent-self-evolution/checks/ac4.sh | scope | proposal.md §What Changes / tasks.md 3.4 | mapped |
| openspec/changes/agent-self-evolution/checks/ac5.sh | scope | proposal.md §What Changes / tasks.md 3.5 | mapped |
| openspec/changes/agent-self-evolution/checks/ac6.sh | scope | proposal.md §What Changes / tasks.md 3.6 | mapped |
| openspec/changes/agent-self-evolution/checks/ac7.sh | scope | proposal.md §What Changes / tasks.md 3.7 | mapped |
| openspec/changes/agent-self-evolution/checks/run_all.sh | scope | proposal.md §What Changes / tasks.md 3.8 | mapped |
| 不新增运行时校验脚本或命令（不改 memory.sh / link.sh / memory-inject.sh，不在 scripts/ 增文件）；gate 是流程决策点 | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / spec.md Scenario:流程门边界与基线回归 / tasks.md 1.5、3.6 | mapped |
| 不实现自动跑复现评测：不自动调模型、不需要网络或模型凭据；open-skill-ab-eval 仅作可选方法引用 | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / tasks.md 1.4 | mapped |
| 不修改 agent 定义、templates/agent/memory-body.md 与其它 templates/agent/*、link.sh lint 规则集与 main spec agent-memory 既有 Requirement | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / tasks.md 2.1 | mapped |
| 不修改 tests/quality.sh / coverage.sh / mutation.sh；不改除 tests/test_ac47.sh 外的既有测试断言；不新增 tests/test_ac*.sh | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / tasks.md 2.4、3.8 | mapped |
| 不把流程落地到具体项目（mify / handoff / 协调 agent） | non-goal | proposal.md §Why、§Impact / design.md §Goals / Non-Goals | mapped |
| 不执行 git push | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / tasks.md 1.5 | mapped |
| SC1 目录与模板（`<记忆根>/evolution/` 布局、四模板字段一致、占位符路径） | success-criteria | spec.md Scenario:目录与模板 / tasks.md 1.1–1.6、3.1 | mapped |
| SC2 lesson 采集（detour/best-practice、必填字段与可选 metrics、三级判定、合并去重、MEMORY.md 只留指针） | success-criteria | spec.md Scenario:lesson 采集 / tasks.md 1.2、3.2 | mapped |
| SC3 规则升级（默认阈值 2/3、config 覆盖、rule 字段与状态枚举、target 三层、proposed 不生效） | success-criteria | spec.md Scenario:规则升级 / tasks.md 1.3、3.3 | mapped |
| SC4 复现验证（active 前 pass replay 或 waiver、replay 字段、method/artifact、fail 不得 active） | success-criteria | spec.md Scenario:复现验证 / tasks.md 1.4、3.4 | mapped |
| SC5 观察、回滚与提交（默认观察 3 次、regressions 处理、同 commit 与 mem 消息、不自动 push、sync 边界） | success-criteria | spec.md Scenario:观察、回滚与提交 / tasks.md 1.5、3.5 | mapped |
| SC6 流程门边界与基线回归（不新增运行时脚本、既有 lint/link 行为不变、tests/run.sh 48/48、test_ac47 同步） | success-criteria | spec.md Scenario:流程门边界与基线回归 / tasks.md 1.5、2.4、3.6、4.2 | mapped |
| SC7 文档与入口同步及新 capability（SKILL.md、README.md、memory-spec §4、delta spec Purpose + 7 Scenario） | success-criteria | spec.md Scenario:文档与入口同步 / tasks.md 2.1–2.3、3.7 | mapped |
