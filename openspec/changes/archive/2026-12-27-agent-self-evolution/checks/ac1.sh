#!/usr/bin/env bash
# ac1: SC1 目录与模板 -- Scenario: 目录与模板
# 断言：evolution.md 与 templates/evolution/ 四个模板存在；evolution.md 含目录布局关键词；
# 四个模板含与规范一致的字段名；示例路径只用占位符，不出现 ~/、/home/ 或 /tmp/ 路径。
set -euo pipefail

EVOLUTION_MD="skills/open-agent-creator/references/evolution.md"
TEMPLATES_DIR="skills/open-agent-creator/templates/evolution"

fail=0

require_file() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    echo "FAIL: 缺少文件 $file" >&2
    fail=1
  fi
}

require_file "$EVOLUTION_MD"
for t in lesson rule replay config; do
  require_file "$TEMPLATES_DIR/$t.md"
done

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

# evolution.md：<记忆根>/evolution/ 下的目录布局与可选 config
for kw in \
  'evolution/lessons' \
  'evolution/rules' \
  'evolution/replays' \
  'config.md'; do
  require_text "$EVOLUTION_MD" "$kw" "目录布局关键词"
done
require_text "$EVOLUTION_MD" '可选' '可选 config.md 的说明'

# 四个模板的字段名与规范一致
for field in id agent scope kind date source status metrics complexity duration_min tokens; do
  require_field "$TEMPLATES_DIR/lesson.md" "$field"
done
for field in id agent scope status source_lessons replay_evidence waiver target since observation runs regressions; do
  require_field "$TEMPLATES_DIR/rule.md" "$field"
done
for field in id rule scenario date result method artifact baseline after metrics; do
  require_field "$TEMPLATES_DIR/replay.md" "$field"
done
for field in promotion_min_lessons observation_runs; do
  require_field "$TEMPLATES_DIR/config.md" "$field"
done

# 占位符：只用 <项目> / <用户目录> / <记忆根>，不出现 ~/、/home/、/tmp/ 路径
for f in "$EVOLUTION_MD" "$TEMPLATES_DIR/lesson.md" "$TEMPLATES_DIR/rule.md" \
  "$TEMPLATES_DIR/replay.md" "$TEMPLATES_DIR/config.md"; do
  if ! grep -F -q -e '<项目>' -e '<用户目录>' -e '<记忆根>' "$f"; then
    echo "FAIL: $f 未使用 <项目> / <用户目录> / <记忆根> 占位符" >&2
    fail=1
  fi
  if grep -F -q -e '~/' -e '/home/' -e '/tmp/' "$f"; then
    echo "FAIL: $f 出现绝对路径或以 ~ 开头的路径" >&2
    fail=1
  fi
done

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac1 目录与模板 -> evolution.md 布局与 templates/evolution/ 四模板字段一致且只用占位符路径"
