#!/usr/bin/env bash
# ac2: SC2 lesson 采集 -- Scenario: lesson 采集
# 断言：evolution.md 与 templates/evolution/lesson.md 含 kind 取值 detour / best-practice；
# lesson 必填字段与可选 related_rule / metrics / complexity / duration_min / tokens；
# scope 沿用三级判定（project / user，设备级不进）；同主题合并去重不重复建条目；
# 记录落 evolution/lessons/；MEMORY.md 只留指针与摘要且不含指令性语句（必须 / 禁止 / 你应该）。
set -euo pipefail

EVOLUTION_MD="skills/open-agent-creator/references/evolution.md"
LESSON_TEMPLATE="skills/open-agent-creator/templates/evolution/lesson.md"

fail=0

require_file() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    echo "FAIL: 缺少文件 $file" >&2
    fail=1
  fi
}

require_file "$EVOLUTION_MD"
require_file "$LESSON_TEMPLATE"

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

# kind 取值：detour（弯路 / 避坑指南）与 best-practice（最佳实践）
for kw in 'detour' 'best-practice' '避坑' '最佳实践'; do
  require_text "$EVOLUTION_MD" "$kw" "kind 取值或说明"
  require_text "$LESSON_TEMPLATE" "$kw" "kind 取值或说明"
done

# lesson 必填字段：evolution.md 表格标「是」，模板含对应 frontmatter 字段
for field in id agent scope kind date source status; do
  require_text "$EVOLUTION_MD" "\`${field}\` | 是" "lesson 必填字段 ${field}"
  require_field "$LESSON_TEMPLATE" "$field"
done

# 可选字段 related_rule 与 metrics（complexity / duration_min / tokens）
for field in related_rule metrics; do
  require_text "$EVOLUTION_MD" "\`${field}\` | 否" "lesson 可选字段 ${field}"
  require_field "$LESSON_TEMPLATE" "$field"
done
for field in complexity duration_min tokens; do
  require_text "$EVOLUTION_MD" "$field" "metrics 指标 ${field}"
  require_field "$LESSON_TEMPLATE" "$field"
done
require_text "$EVOLUTION_MD" '任务复杂度' 'complexity 说明'
require_text "$EVOLUTION_MD" '耗时' 'duration_min 说明'
require_text "$EVOLUTION_MD" '消耗' 'tokens 说明'

# scope 沿用三级判定：项目级 / 用户级二选一，设备级不进
require_text "$EVOLUTION_MD" '三级判定' '三级判定条款'
require_text "$EVOLUTION_MD" '设备级不进' '设备级不进 evolution 条款'
require_text "$EVOLUTION_MD" 'project' 'scope 取值 project'
require_text "$EVOLUTION_MD" 'user' 'scope 取值 user'
require_text "$LESSON_TEMPLATE" 'project' 'scope 取值 project'
require_text "$LESSON_TEMPLATE" 'user' 'scope 取值 user'

# 同主题合并去重，不重复建条目
require_text "$EVOLUTION_MD" '同主题' '同主题归并条款'
require_any_text "$EVOLUTION_MD" '合并去重（合并 / 去重 / 不重复）' '合并' '去重' '不重复'

# 记录落 <记忆根>/evolution/lessons/
require_text "$EVOLUTION_MD" 'evolution/lessons/' 'lesson 落盘目录 evolution/lessons/'
require_text "$LESSON_TEMPLATE" 'evolution/lessons/' 'lesson 落盘目录 evolution/lessons/'

# MEMORY.md 只留指针与不含指令性语句的摘要
require_text "$EVOLUTION_MD" 'MEMORY.md' 'MEMORY.md 指针条款'
require_text "$EVOLUTION_MD" '指针' 'MEMORY.md 指针条款'
require_text "$EVOLUTION_MD" '摘要' 'MEMORY.md 摘要条款'
require_text "$EVOLUTION_MD" '指令性语句' 'MEMORY.md 禁指令性语句条款'
for kw in '必须' '禁止' '你应该'; do
  require_text "$EVOLUTION_MD" "$kw" "指令性语句示例 ${kw}"
done

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac2 lesson 采集 -> kind 取值、必填字段与 ROI 指标、三级判定 scope、合并去重、evolution/lessons/ 落盘与 MEMORY.md 指针摘要条款齐全"
