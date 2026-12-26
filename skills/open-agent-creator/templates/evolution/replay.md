# replay 记录模板

> 落盘路径：`<记忆根>/evolution/replays/V-<短名>.md`；`<记忆根>` 取 `<项目>/.pi/agent-memory/<agent>/`（项目级）或 `<用户目录>/.pi/agent/agent-memory/<agent>/`（用户级）之一。复现真实历史任务，对比改前与改后。字段说明见 `references/evolution.md` §3。

---
id: V-<短名>
rule: R-<短名>
scenario: <被复现的真实历史任务 / 会话 / handoff 的可定位引用>
date: <YYYY-MM-DD>
result: <pass|fail>
method: <replay|open-skill-ab-eval>
artifact: <评测产物路径；method 为 open-skill-ab-eval 时记 result.json 路径>
baseline: <改前表现 / 指标>
after: <改后表现 / 指标>
metrics:
  complexity: <低|中|高>
  duration_min: <分钟>
  tokens: <token 数>
---

## 复现场景

<把做过的事再做一遍：复现哪个历史任务，怎么复现>

## 改前改后对比

<baseline 与 after 的具体表现 / 指标，包括弯路是否不再出现、最佳实践是否被复用、ROI 是否恶化>

## 判据

<pass 或 fail 的判据，以及结论；`result: fail` 时该 rule 不得升级 `active`（回到 `proposed`，按新 lesson 继续积累）>
