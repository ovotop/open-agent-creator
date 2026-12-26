# Cross-Check: agent-memory-adapters

| Contract item | Type | Landed in | Status |
|---|---|---|---|
| skills/open-agent-creator/scripts/memory-inject.sh | scope | proposal.md §What Changes / spec.md Scenario:统一解析器的读取与限幅 / tasks.md §1 | mapped |
| skills/open-agent-creator/scripts/link.sh | scope | proposal.md §What Changes / spec.md Scenario:Claude 适配器渲染与幂等合并、OpenCode 插件注入与映射时序、适配器产物漂移检查 / tasks.md §2–§3 | mapped |
| skills/open-agent-creator/templates/agent/memory-body.md | scope | proposal.md §What Changes / spec.md Scenario:模板与文档同步 / tasks.md 4.1 | mapped |
| skills/open-agent-creator/references/memory-spec.md | scope | proposal.md §What Changes / spec.md Scenario:模板与文档同步 / tasks.md 4.2 | mapped |
| skills/open-agent-creator/references/three-end-matrix.md | scope | proposal.md §What Changes / spec.md Scenario:模板与文档同步 / tasks.md 4.3 | mapped |
| skills/open-agent-creator/SKILL.md | scope | proposal.md §What Changes / spec.md Scenario:模板与文档同步 / tasks.md 4.4 | mapped |
| openspec/specs/agent-memory/spec.md | scope | proposal.md §What Changes / spec.md（Requirement:三端记忆注入适配器、记忆注入适配器的质量门）/ tasks.md 4.5 | mapped |
| tests/test_ac42.sh | scope | proposal.md §What Changes / tasks.md 5.1 | mapped |
| tests/test_ac43.sh | scope | proposal.md §What Changes / tasks.md 5.2 | mapped |
| tests/test_ac44.sh | scope | proposal.md §What Changes / tasks.md 5.3 | mapped |
| tests/test_ac45.sh | scope | proposal.md §What Changes / tasks.md 5.4 | mapped |
| tests/test_ac46.sh | scope | proposal.md §What Changes / tasks.md 5.5 | mapped |
| tests/test_ac47.sh | scope | proposal.md §What Changes / tasks.md 5.6 | mapped |
| tests/test_ac48.sh | scope | proposal.md §What Changes / tasks.md 5.7 | mapped |
| tests/coverage.sh | scope | proposal.md §What Changes / spec.md Requirement:记忆注入适配器的质量门 / tasks.md 6.1 | mapped |
| tests/mutation.sh | scope | proposal.md §What Changes / spec.md Requirement:记忆注入适配器的质量门 / tasks.md 6.2 | mapped |
| tests/lib.sh | scope | proposal.md §What Changes / tasks.md 6.3 | mapped |
| 不引入 OpenViking 或任何外部记忆服务/MCP 记忆后端；不实现 provider 配置层 | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals | mapped |
| 不启用 Claude 原生 `memory` 字段，不建任何记忆目录软链（`memory-spec.md` §8 不变） | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / spec.md Scenario:Claude 适配器渲染与幂等合并 | mapped |
| 不覆盖 Claude `--agent <name>` 作为主线程启动的场景；不覆盖不用插件系统的旧版 OpenCode | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals | mapped |
| 不清理已移除 agent 的旧产物；不改 `link.sh lint` 规则集与编号；不改 `memory.sh` 既有命令；不改 `--report` 既有输出口径 | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals / tasks.md 2.4 | mapped |
| 不执行 `git push` | non-goal | proposal.md §Impact / design.md §Goals / Non-Goals | mapped |
| SC1 统一解析器的读取与限幅 / 退 2 / 软链口径 / 与 memory.sh 一致性 | success-criteria | spec.md Scenario:统一解析器的读取与限幅 / tasks.md 5.1 | mapped |
| SC2 Claude 适配器渲染与幂等合并（含 opencode-only 也部署解析器副本、JSONC/形状不符退 2、target 不变） | success-criteria | spec.md Scenario:Claude 适配器渲染与幂等合并 / tasks.md 5.2 | mapped |
| SC3 Claude hook 行为与 fail-open（claude-hook 模式永不非零退出） | success-criteria | spec.md Scenario:Claude 子 agent 启动注入与 fail-open / tasks.md 5.3 | mapped |
| SC4 OpenCode 渲染与插件注入/映射时序/fail-open/不累积 | success-criteria | spec.md Scenario:OpenCode 插件注入与映射时序 / tasks.md 5.4 | mapped |
| SC5 `link.sh --check` 漂移检测（含 skipped、extra、收窄） | success-criteria | spec.md Scenario:适配器产物漂移检查 / tasks.md 5.5 | mapped |
| SC6 模板与文档同步（memory-body/memory-spec/matrix/SKILL/主 spec） | success-criteria | spec.md Scenario:模板与文档同步 / tasks.md 5.6 | mapped |
| SC7 回归与质量门（双脚本覆盖率 >80%、强度 >60%、ac36–ac48 杀手集） | success-criteria | spec.md Requirement:记忆注入适配器的质量门 Scenario:双脚本覆盖率与测试强度达标 / tasks.md 5.7、6.1–6.3 | mapped |
