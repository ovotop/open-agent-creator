# Cross-Check: agent-portability-lint

| Contract item | Type | Landed in | Status |
|---|---|---|---|
| skills/open-agent-creator/scripts/link.sh | scope | proposal.md §What Changes / specs/agent-memory/spec.md Requirement:可移植性 lint / tasks.md §1 | mapped |
| tests/test_ac36.sh | scope | proposal.md §What Changes / tasks.md 2.1 | mapped |
| tests/test_ac37.sh | scope | proposal.md §What Changes / tasks.md 2.2 | mapped |
| tests/test_ac38.sh | scope | proposal.md §What Changes / tasks.md 2.3 | mapped |
| tests/test_ac39.sh | scope | proposal.md §What Changes / tasks.md 2.4 | mapped |
| tests/test_ac40.sh | scope | proposal.md §What Changes / tasks.md 2.5 | mapped |
| tests/test_ac41.sh | scope | proposal.md §What Changes / tasks.md 2.6 | mapped |
| skills/open-agent-creator/SKILL.md（三处白名单：第 27 行、第 83 行、下一步新增调研待办） | scope | proposal.md §What Changes / design.md §Goals / Non-Goals、§Decisions / tasks.md §4 | mapped |
| tests/coverage.sh | scope | proposal.md §What Changes / specs/agent-memory/spec.md Requirement:可移植性 lint 的质量门 / tasks.md 3.1 | mapped |
| tests/mutation.sh | scope | proposal.md §What Changes / specs/agent-memory/spec.md Requirement:可移植性 lint 的质量门 / tasks.md 3.2 | mapped |
| tests/quality.sh | scope | proposal.md §What Changes / specs/agent-memory/spec.md Requirement:可移植性 lint 的质量门 / tasks.md 3.3 | mapped |
| 不改 C1a/C1b 已交付的规范、模板、`memory.sh`；`openspec/specs/agent-memory/spec.md` 只新增 Requirement；例外 `SKILL.md` 三处白名单 | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals | mapped |
| 不实现规则 5（`MEMORY.md` 超 200 行/16KB）——归 `memory.sh lint` | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / spec.md Requirement:可移植性 lint | mapped |
| 不实现规则 12b（Claude 项目记忆以 cwd 为基准）静态检查——文档约束 | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / spec.md Requirement:可移植性 lint | mapped |
| 不改 `render` / `--check` / `--report` 既有行为与退出码；不执行 `git push` | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / tasks.md 1.6 | mapped |
| 不引入 PyYAML / coverage.py 等第三方依赖；不测量未改动的 `memory.sh` | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / tasks.md 3.1 | mapped |
| SC1 合规源与合规目标零违规（含 `--repo` 缺省 cwd） | success-criteria | specs/agent-memory/spec.md Scenario:合规源与合规目标零违规 / tasks.md 2.1 | mapped |
| SC2 canonical 规则 1/2/3 违规（含空值不报） | success-criteria | specs/agent-memory/spec.md Scenario:canonical 规则 1/2/3 违规 / tasks.md 2.2 | mapped |
| SC3 canonical 规则 4 违规（含含点 stem 通过） | success-criteria | specs/agent-memory/spec.md Scenario:canonical 规则 4 违规 / tasks.md 2.3 | mapped |
| SC4 Claude 目标文件规则 10/11 违规（含列表形态） | success-criteria | specs/agent-memory/spec.md Scenario:Claude 目标文件规则 10/11 违规 / tasks.md 2.4 | mapped |
| SC5 OpenCode 目标文件规则 6/7/8/9 违规（含 `{read: false}` 与 `{}` 合法） | success-criteria | specs/agent-memory/spec.md Scenario:OpenCode 目标文件规则 6/7/8/9 违规 / tasks.md 2.5 | mapped |
| SC6 规则 12 与边界行为（注释合法、targets 收窄、缺失/额外文件跳过、退出 2、不早停） | success-criteria | specs/agent-memory/spec.md Scenario:规则 12 与边界行为 / tasks.md 2.6 | mapped |
| SC7 脚本代码质量门（覆盖率 >80%、测试强度 >60%，stdlib trace + 自写变异 runner） | success-criteria | specs/agent-memory/spec.md Requirement:可移植性 lint 的质量门 Scenario:覆盖率与测试强度达标 / tasks.md 3.1–3.4 | mapped |
