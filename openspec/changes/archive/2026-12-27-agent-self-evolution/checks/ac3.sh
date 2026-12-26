#!/usr/bin/env bash
# ac3: SC3 规则升级 -- Scenario: 规则升级
# 断言：evolution.md 与 templates/evolution/{rule,config}.md 含默认阈值
# promotion_min_lessons（默认 2）与 observation_runs（默认 3）、强证据替代路径
#（>=1 条 lesson + >=1 条 result: pass 的 replay）、config 覆盖键；
# rule 必填字段 id/agent/scope/status/source_lessons/target/since/observation
#（含 runs、regressions）；状态枚举 proposed/active/deprecated/rolled-back；
# target 落点三层（记忆/notes、agent 正文或流程文档、脚本/lint）；
# proposed 不得直接生效。
set -euo pipefail

EVOLUTION_MD="skills/open-agent-creator/references/evolution.md"
RULE_TEMPLATE="skills/open-agent-creator/templates/evolution/rule.md"
CONFIG_TEMPLATE="skills/open-agent-creator/templates/evolution/config.md"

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
require_file "$CONFIG_TEMPLATE"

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

require_field() {
  local file="$1" field="$2"
  if ! grep -E -q "^[[:space:]]*${field}:" "$file"; then
    echo "FAIL: $file 缺少字段 ${field}:" >&2
    fail=1
  fi
}

require_field_value() {
  local file="$1" field="$2" value="$3"
  if ! grep -E -q "^[[:space:]]*${field}:[[:space:]]*${value}[[:space:]]*$" "$file"; then
    echo "FAIL: $file 字段 ${field}: 缺少默认值 ${value}" >&2
    fail=1
  fi
}

# 默认阈值：promotion_min_lessons（默认 2）与 observation_runs（默认 3）
for kw in 'promotion_min_lessons' 'observation_runs' '默认阈值' '覆盖'; do
  require_text "$EVOLUTION_MD" "$kw" "阈值条款关键词"
done
require_text "$EVOLUTION_MD" '（默认 2）' 'promotion_min_lessons 默认 2'
require_text "$EVOLUTION_MD" '（默认 3）' 'observation_runs 默认 3'
require_text "$EVOLUTION_MD" '| `promotion_min_lessons` | `2` |' 'config 默认值 2'
require_text "$EVOLUTION_MD" '| `observation_runs` | `3` |' 'config 默认值 3'

# 强证据替代路径：>=1 条 lesson + >=1 条 result: pass 的 replay 强证据
require_text "$EVOLUTION_MD" '≥1 条 lesson' '强证据路径 lesson 条数'
require_text "$EVOLUTION_MD" 'result: pass' '强证据路径 replay 通过结果'
require_text "$EVOLUTION_MD" '强证据' '强证据条款'

# 可在 evolution/config.md 覆盖两个键
require_text "$EVOLUTION_MD" 'evolution/config.md' 'config 覆盖文件路径'
require_text "$EVOLUTION_MD" '覆盖 `promotion_min_lessons` 与 `observation_runs`' 'config 可覆盖的两个键'

# rule 卡必填字段（evolution.md 表格标「是」，模板含对应 frontmatter 字段）
for field in id agent scope status source_lessons target since observation; do
  require_text "$EVOLUTION_MD" "\`${field}\` | 是" "rule 必填字段 ${field}"
  require_field "$RULE_TEMPLATE" "$field"
done
for field in runs regressions; do
  require_text "$EVOLUTION_MD" "\`${field}\`" "observation 子字段 ${field}"
  require_field "$RULE_TEMPLATE" "$field"
done
require_text "$EVOLUTION_MD" 'runs: 0' 'observation.runs 初始值'
require_text "$EVOLUTION_MD" 'regressions: 0' 'observation.regressions 初始值'
require_field_value "$RULE_TEMPLATE" 'runs' '0'
require_field_value "$RULE_TEMPLATE" 'regressions' '0'

# 状态枚举：proposed / active / deprecated / rolled-back
for state in proposed active deprecated rolled-back; do
  require_text "$EVOLUTION_MD" "\`${state}\`" "状态枚举 ${state}"
  require_text "$RULE_TEMPLATE" "$state" "状态枚举 ${state}"
done
require_text "$RULE_TEMPLATE" 'proposed|active|deprecated|rolled-back' '状态枚举取值列表'

# target 落点三层：记忆/notes、agent 正文或流程文档、脚本/lint 硬约束
for kw in 'notes/' 'agent 正文' '流程文档' '脚本' 'lint'; do
  require_text "$EVOLUTION_MD" "$kw" "target 落点三层关键词"
  require_text "$RULE_TEMPLATE" "$kw" "target 落点三层关键词"
done
require_text "$EVOLUTION_MD" '落点三层' 'target 落点三层条款'
require_text "$RULE_TEMPLATE" '落点三层' 'target 落点三层说明'

# proposed 不得直接生效
require_text "$EVOLUTION_MD" '`proposed` 不得直接生效' 'proposed 不得直接生效条款'
require_text "$RULE_TEMPLATE" '`proposed` 不得直接生效' 'proposed 不得直接生效条款'

# config 模板：覆盖键与默认值
require_field_value "$CONFIG_TEMPLATE" 'promotion_min_lessons' '2'
require_field_value "$CONFIG_TEMPLATE" 'observation_runs' '3'
require_text "$CONFIG_TEMPLATE" '覆盖' 'config 覆盖默认阈值说明'
require_text "$CONFIG_TEMPLATE" '默认值' 'config 缺省用默认值说明'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac3 规则升级 -> 默认阈值 2/3、config 覆盖键、rule 必填字段与状态枚举、target 三层、proposed 不直接生效齐全"
