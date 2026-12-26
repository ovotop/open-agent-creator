## 1. 进化规范与模板

- [x] 1.1 新建 `skills/open-agent-creator/references/evolution.md`：写明三级判定与落域（设备级不进；项目级/用户级）；`<记忆根>/evolution/{lessons,rules,replays}/` 与可选 `config.md` 目录约定；`evolution/` 随记忆仓入库并并入会话内提交点（lesson-only 变更也提交）、`memory.sh sync` 只覆盖 `MEMORY.md`/`notes/*` 不自动提交 `evolution/` 的已知边界；`evolution/rules/R-*.md` 为 `MEMORY.md` 合法指针目标且既有 lint 规则 7 不检查其断链；`MEMORY.md` 只留指针与不含指令词的摘要；路径示例用 `<项目>` / `<用户目录>` / `<记忆根>` 占位，不写绝对路径或 `~` 开头路径
- [x] 1.2 在 `evolution.md` 写明 lesson 记录格式（必填 `id`/`agent`/`scope`/`kind`/`date`/`source`/`status`，可选 `related_rule` 与 `metrics`（`complexity`/`duration_min`/`tokens`）；`kind` 取值 `detour`/`best-practice`；`status` 取值 `open`/`promoted`/`merged`/`dropped`）与采集/归并规则（来源日常任务、同主题合并去重、落 `lessons/`）
- [x] 1.3 在 `evolution.md` 写明 rule 记录格式（必填 `id`/`agent`/`scope`/`status`/`source_lessons`/`target`/`since`/`observation`（`runs`/`regressions`），可选/条件字段 `replay_evidence` 与 `waiver`；状态枚举 `proposed`/`active`/`deprecated`/`rolled-back`；`target` 落点三层：记忆/notes、agent 正文或流程文档、脚本/lint 硬约束；`proposed` 不得直接生效）与升级阈值（同类 lesson ≥ `promotion_min_lessons` 默认 2，或 ≥1 条 lesson + 复现强证据；`evolution/config.md` 可覆盖 `promotion_min_lessons` 与 `observation_runs` 默认 3）
- [x] 1.4 在 `evolution.md` 写明 replay 记录格式（必填 `id`/`rule`/`scenario`/`date`/`result`/`method`/`baseline`/`after`，可选 `artifact`/`metrics`；`result` 取值 `pass`/`fail`；`method` 取值 `replay`/`open-skill-ab-eval`）与复现验证规则（active 前 ≥1 条 pass 或 `waiver`；复现真实历史任务对比改前/改后：弯路不再出现、最佳实践被复用、ROI 不恶化；可套 `open-skill-ab-eval` 并记 `result.json` 路径；fail 不得 active）
- [x] 1.5 在 `evolution.md` 写明生效观察/回滚/提交规则（默认观察 `observation_runs` 3 次真实任务；`regressions` > 0 或新 lesson 证明有害/过期 → 置 `deprecated`/`rolled-back` 并回滚 `target`；rule 升级 + `target` 改动 + 来源 lesson + replay 同一次 commit、消息 `mem(<agent>): <一句话>`；不自动 push）与 gate 边界（流程决策点，不新增运行时校验脚本；既有 `memory.sh lint`/`link.sh` 规则不变）
- [x] 1.6 新建 `skills/open-agent-creator/templates/evolution/lesson.md`、`rule.md`、`replay.md`、`config.md`：frontmatter 字段与规范逐项一致，路径示例用占位符，无绝对路径 / `~` 开头路径

## 2. 文档、入口与基线测试同步

- [x] 2.1 更新 `skills/open-agent-creator/references/memory-spec.md` §4：目录树在 `<agent>/` 下补 `evolution/` 并加一段指向 `references/evolution.md`，声明会话内提交点触发集显式包含 `evolution/`（扩展 §6 触发集；`memory.sh sync` 只覆盖 `MEMORY.md`/`notes/*`）与 `evolution/rules/R-*.md` 为 `MEMORY.md` 合法指针目标（§5「展开内容放在 `notes/`」的显式例外；既有 lint 规则 7 只扫 `](notes/...)` 不检查其断链）；§3/§5/§6/§8/§9 原文不变
- [x] 2.2 更新 `skills/open-agent-creator/references/README.md`：去掉「框架占位」与不存在的计划文件，列出实际交付的 `memory-spec.md`、`three-end-matrix.md`、`evolution.md` 及各自一句话职责
- [x] 2.3 更新 `skills/open-agent-creator/SKILL.md`：`这个 skill 负责什么` 补自我进化摘要并指向 `references/evolution.md` 与 `templates/evolution/`；勾选 `- [x] 自我进化流程（lesson → rule → eval → gate）`；目录树补 `references/evolution.md` 与 `templates/evolution/`
- [x] 2.4 更新 `tests/test_ac47.sh`：`DELTA_SPEC` 改指 `openspec/changes/archive/2026-12-26-agent-memory-adapters/specs/agent-memory/spec.md`；把 `- [x] 自我进化流程` 断言改为 `- [x] 自我进化流程` 并同步注释；其它断言不改

## 3. Structural 验证脚本

- [x] 3.1 新建 `openspec/changes/agent-self-evolution/checks/ac1.sh`（SC1）：断言 evolution.md 与四个模板存在、目录布局关键词、模板字段名、占位符存在且无 `~/` 与 `/home/` 等绝对路径
- [x] 3.2 新建 `checks/ac2.sh`（SC2）：断言 lesson kind/必填字段/可选 metrics/三级判定/合并去重/lessons 目录/`MEMORY.md` 指针与指令词边界条款存在
- [x] 3.3 新建 `checks/ac3.sh`（SC3）：断言默认阈值 2/3、config 覆盖键、rule 字段与状态枚举、target 三层、`proposed` 不生效条款存在
- [x] 3.4 新建 `checks/ac4.sh`（SC4）：断言 active 前 pass replay 或 waiver、replay 字段与 method/artifact、fail 不得 active、复现真实任务对比改前/改后条款存在
- [x] 3.5 新建 `checks/ac5.sh`（SC5）：断言观察默认 3 次、regressions 处理与 deprecated/rolled-back、同 commit 与 `mem(<agent>): <一句话>`、不自动 push 条款存在
- [x] 3.6 新建 `checks/ac6.sh`（SC6）：断言 `skills/open-agent-creator/scripts/` 不含新增文件、规范写明不新增运行时校验脚本与既有 lint 边界，并运行 `bash tests/run.sh` 断言退出 0 与 `48 total, 48 passed`
- [x] 3.7 新建 `checks/ac7.sh`（SC7）：断言 SKILL.md 勾选串/摘要/目录、README 三个实际参考文件、memory-spec §4 含 `evolution/` 与两条边界声明、delta spec 含 `## Purpose` 与恰好 7 个 `#### Scenario:`
- [x] 3.8 新建 `checks/run_all.sh`：按字典序逐条运行 `checks/ac*.sh`，失败即非零退出；脚本幂等、对仓库只读、可从仓库根直接 `bash` 执行

## 4. 验证与回归

- [x] 4.1 运行 `bash openspec/changes/agent-self-evolution/checks/run_all.sh` 全过
- [x] 4.2 运行 `bash tests/run.sh` 确认 48/48 全绿且工作区无意外改动
- [x] 4.3 运行 `git diff --stat` 核对仅改动契约 Scope 内文件与 change 目录产物（arch 阶段按 W4 单次提交）
