#!/usr/bin/env bash
# ac5: SC5 观察、回滚与提交 -- Scenario: 观察、回滚与提交
# 断言：evolution.md 与 templates/evolution/rule.md 含
# 默认观察 observation.runs 达 observation_runs（默认 3）次真实任务；
# 回归条件 observation.regressions > 0，或新 lesson 证明该规则有害 / 过期；
# 出现回归时状态置 deprecated 或 rolled-back 并回滚 target 改动；
# rule 升级、target 改动、来源 lesson 与 replay 记录放同一次 commit，
# 并入会话内提交点，lesson-only 变更也在会话内提交；
# memory.sh sync 只覆盖 MEMORY.md 与 notes/*、不自动提交 evolution/，
# sync 前先在会话内完成会话内提交；提交信息 mem(<agent>): <一句话>；不自动执行 push。
set -euo pipefail

EVOLUTION_MD="skills/open-agent-creator/references/evolution.md"
RULE_TEMPLATE="skills/open-agent-creator/templates/evolution/rule.md"

fail=0

require_file() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    echo "FAIL: 缺少文件 $file" >&2
    fail=1
  fi
}

require_file "$EVOLUTION_MD"
require_file "$RULE_TEMPLATE"

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

require_text() {
  local file="$1" pattern="$2" reason="$3"
  if ! grep -F -q -- "$pattern" "$file"; then
    echo "FAIL: $file 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

# 默认观察：observation.runs 达 observation_runs（默认 3）次真实任务
for f in "$EVOLUTION_MD" "$RULE_TEMPLATE"; do
  require_text "$f" '默认观察' '默认观察条款'
  require_text "$f" '`observation.runs`' 'observation.runs 字段语义'
  require_text "$f" 'observation_runs' '观察次数键 observation_runs'
  require_text "$f" '（默认 3）' 'observation_runs 默认 3'
  require_text "$f" '真实任务' '观察期真实任务条款'
done

# 回归条件：observation.regressions > 0，或新 lesson 证明该规则有害 / 过期
for f in "$EVOLUTION_MD" "$RULE_TEMPLATE"; do
  require_text "$f" '`observation.regressions` > 0' 'regressions > 0 回归条件'
  require_text "$f" '新 lesson 证明该规则有害 / 过期' '新 lesson 证明规则有害 / 过期回归条件'
done

# 出现回归时状态置 deprecated 或 rolled-back 并回滚 target 改动
for f in "$EVOLUTION_MD" "$RULE_TEMPLATE"; do
  require_text "$f" '状态置 `deprecated` 或 `rolled-back`' '回归时状态置 deprecated 或 rolled-back'
  require_text "$f" '回滚 `target` 改动' '回滚 target 改动条款'
done

# 同一次 commit：rule 升级、target 改动、来源 lesson 与 replay 记录，并入会话内提交点
for f in "$EVOLUTION_MD" "$RULE_TEMPLATE"; do
  require_text "$f" '同一次 commit' '同一次 commit 条款'
  require_text "$f" 'rule 升级、`target` 改动、来源 lesson 与 replay 记录' '同一次 commit 包含的四类变更'
  require_text "$f" '并入会话内提交点' '并入会话内提交点条款'
  require_text "$f" 'lesson-only' 'lesson-only 变更也在会话内提交条款'
  require_text "$f" '会话内提交' '会话内提交条款'
done

# memory.sh sync 边界、提交信息与不自动 push
for f in "$EVOLUTION_MD" "$RULE_TEMPLATE"; do
  require_text "$f" '`memory.sh sync`' 'memory.sh sync 边界条款'
  require_text "$f" '`MEMORY.md` 与 `notes/*`' 'sync 只覆盖 MEMORY.md 与 notes/*'
  require_text "$f" '不自动提交 `evolution/`' 'sync 不自动提交 evolution/'
  require_text "$f" 'sync 前先在会话内完成' 'sync 前先完成会话内提交顺序'
  require_text "$f" '`mem(<agent>): <一句话>`' '提交信息格式 mem(<agent>): <一句话>'
  require_text "$f" '不自动执行 `git push`' '不自动 push 条款'
done

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac5 观察、回滚与提交 -> 默认观察 3 次真实任务、回归条件与状态/回滚、同一次 commit 并入会话内提交点、lesson-only 也提交、sync 边界与提交信息、不自动 push 齐全"
