# rule 记录模板

> 落盘路径：`<记忆根>/evolution/rules/R-<短名>.md`；`<记忆根>` 取 `<项目>/.pi/agent-memory/<agent>/`（项目级）或 `<用户目录>/.pi/agent/agent-memory/<agent>/`（用户级）之一。新规则一律先 `proposed`，`proposed` 不得直接生效，过复现验证门（或写 `waiver`）后才置 `active`。字段说明见 `references/evolution.md` §3。
> 提交纪律：rule 升级、`target` 改动、来源 lesson 与 replay 记录放同一次 commit，并入会话内提交点；lesson-only 变更同样在会话内提交；提交信息 `mem(<agent>): <一句话>`；`memory.sh sync` 只覆盖 `MEMORY.md` 与 `notes/*`，不自动提交 `evolution/`，sync 前先在会话内完成 `evolution/` 提交；不自动执行 `git push`。

---
id: R-<短名>
agent: <agent>
scope: <project|user>
status: <proposed|active|deprecated|rolled-back>
source_lessons: [L-<日期>-<短名>]
replay_evidence: [V-<短名>]
waiver: <显式豁免理由；有 replay 证据时留空>
target: <落点三层之一并写明具体位置：记忆/`notes/`、agent 正文或流程文档、脚本/lint 硬约束>
since: <YYYY-MM-DD>
observation:
  runs: 0
  regressions: 0
---

## 规则

<祈使句：改后要怎么做>

## 为什么

<来源 lesson 与依据>

## 生效与回滚

<target 改动位置；观察期：`observation.runs` 默认观察达 `observation_runs`（默认 3）次真实任务；出现回归（`observation.regressions` > 0，或新 lesson 证明该规则有害 / 过期）时状态置 `deprecated` 或 `rolled-back` 并回滚 `target` 改动>
