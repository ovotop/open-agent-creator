#!/usr/bin/env bash
# ac4: SC4 复现验证 -- Scenario: 复现验证
# 断言：evolution.md 与 templates/evolution/replay.md 含
# active 前 >=1 条 result: pass 的 replay 引用该 rule（或 waiver 显式豁免理由）；
# replay 必填字段 id/rule/scenario/date/result/method/baseline/after 与可选 artifact/metrics；
# result 取值 pass/fail、method 取值 replay/open-skill-ab-eval；
# 方法为复现真实历史任务（把做过的事再做一遍）并对比改前/改后
#（弯路不再出现、最佳实践被复用、ROI 不恶化）；
# method: open-skill-ab-eval 时把 result.json 路径记入 artifact；
# result: fail 不得升级 active。
set -euo pipefail

EVOLUTION_MD="skills/open-agent-creator/references/evolution.md"
REPLAY_TEMPLATE="skills/open-agent-creator/templates/evolution/replay.md"

fail=0

require_file() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    echo "FAIL: 缺少文件 $file" >&2
    fail=1
  fi
}

require_file "$EVOLUTION_MD"
require_file "$REPLAY_TEMPLATE"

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

require_any_text() {
  local file="$1" reason="$2"
  shift 2
  local pattern
  for pattern in "$@"; do
    if grep -F -q -- "$pattern" "$file"; then
      return 0
    fi
  done
  echo "FAIL: $file 缺少${reason}（期望包含其一: $*）" >&2
  fail=1
}

require_field() {
  local file="$1" field="$2"
  if ! grep -E -q "^[[:space:]]*${field}:" "$file"; then
    echo "FAIL: $file 缺少字段 ${field}:" >&2
    fail=1
  fi
}

# active 前 >=1 条 result: pass 的 replay 引用该 rule，或 waiver 显式豁免理由
require_text "$EVOLUTION_MD" '≥1 条 `result: pass`' 'active 前 >=1 条 result: pass replay 条款'
require_any_text "$EVOLUTION_MD" 'replay 引用该 rule 条款' 'replay 记录引用该 rule' '引用该 rule'
require_text "$EVOLUTION_MD" 'replay_evidence' 'replay 证据写进 replay_evidence 条款'
require_text "$EVOLUTION_MD" '`waiver`' 'waiver 豁免字段条款'
require_any_text "$EVOLUTION_MD" 'waiver 显式豁免理由说明' '显式豁免理由' '显式理由'

# replay 必填字段（evolution.md 表格标「是」，模板含对应 frontmatter 字段）
for field in id rule scenario date result method baseline after; do
  require_text "$EVOLUTION_MD" "\`${field}\` | 是" "replay 必填字段 ${field}"
  require_field "$REPLAY_TEMPLATE" "$field"
done

# replay 可选字段 artifact 与 metrics（表格标「否」，模板含对应字段）
for field in artifact metrics; do
  require_text "$EVOLUTION_MD" "\`${field}\` | 否" "replay 可选字段 ${field}"
  require_field "$REPLAY_TEMPLATE" "$field"
done

# result 取值 pass / fail
require_text "$EVOLUTION_MD" '`pass` 或 `fail`' 'result 取值 pass/fail'
require_text "$REPLAY_TEMPLATE" 'pass|fail' 'result 取值列表 pass|fail'

# method 取值 replay / open-skill-ab-eval
require_text "$EVOLUTION_MD" '`replay`' 'method 取值 replay'
require_text "$EVOLUTION_MD" '`open-skill-ab-eval`' 'method 取值 open-skill-ab-eval'
require_text "$REPLAY_TEMPLATE" 'replay|open-skill-ab-eval' 'method 取值列表 replay|open-skill-ab-eval'

# 方法为复现真实历史任务（把做过的事再做一遍）
for f in "$EVOLUTION_MD" "$REPLAY_TEMPLATE"; do
  require_text "$f" '把做过的事再做一遍' '复现真实历史任务说明'
  require_text "$f" '真实历史任务' '复现真实历史任务说明'
done

# 对比改前 / 改后：弯路不再出现、最佳实践被复用、ROI 不恶化
require_text "$EVOLUTION_MD" '改前' '改前 / 改后对比条款'
require_text "$EVOLUTION_MD" '改后' '改前 / 改后对比条款'
require_text "$EVOLUTION_MD" '`baseline`' 'baseline 字段语义'
require_text "$EVOLUTION_MD" '`after`' 'after 字段语义'
require_text "$EVOLUTION_MD" '弯路' '弯路不再出现条款'
require_any_text "$EVOLUTION_MD" '弯路不再出现条款' '弯路不再出现' '弯路不再'
require_text "$EVOLUTION_MD" '最佳实践被复用' '最佳实践被复用条款'
require_text "$EVOLUTION_MD" 'ROI 不恶化' 'ROI 不恶化条款'

require_text "$REPLAY_TEMPLATE" '改前' '改前 / 改后对比说明'
require_text "$REPLAY_TEMPLATE" '改后' '改前 / 改后对比说明'
require_text "$REPLAY_TEMPLATE" '弯路' '弯路不再出现说明'
require_text "$REPLAY_TEMPLATE" '最佳实践' '最佳实践被复用说明'
require_text "$REPLAY_TEMPLATE" 'ROI' 'ROI 不恶化说明'

# 可套 open-skill-ab-eval：method: open-skill-ab-eval 且 artifact 记其 result.json 路径
require_text "$EVOLUTION_MD" 'open-skill-ab-eval' 'open-skill-ab-eval 复用条款'
require_text "$EVOLUTION_MD" '`artifact`' 'artifact 字段语义'
require_text "$EVOLUTION_MD" 'result.json' 'result.json 路径记录条款'
require_text "$REPLAY_TEMPLATE" 'open-skill-ab-eval' 'open-skill-ab-eval 模板说明'
require_text "$REPLAY_TEMPLATE" 'result.json' 'result.json 路径模板说明'
require_text "$REPLAY_TEMPLATE" 'artifact' 'artifact 字段模板说明'

# result: fail 不得升级 active
require_text "$EVOLUTION_MD" '`result: fail`' 'result: fail 条款'
require_text "$EVOLUTION_MD" '不得升级 `active`' 'fail 不得升级 active 条款'
require_text "$REPLAY_TEMPLATE" 'result: fail' 'fail 不得升级 active 模板说明'
require_text "$REPLAY_TEMPLATE" '不得升级 `active`' 'fail 不得升级 active 模板说明'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac4 复现验证 -> active 前 >=1 条 result: pass replay 或 waiver、replay 字段与取值、复现真实任务与改前改后对比、open-skill-ab-eval 的 result.json、fail 不得升级 active 齐全"
