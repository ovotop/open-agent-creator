#!/usr/bin/env bash
# ac1: §1 三级判定决策树 -- Scenario: 换机器就不成立的经验
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 1 三级判定决策树") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 1 三级判定决策树'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §1 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '换一台机器还成立吗？' '第一问「换一台机器还成立吗？」'
require '否 → 设备级（走本体配置，不进 `MEMORY.md`）' '第一问的「否 → 设备级」分支'
require '不写入任何 `MEMORY.md`' '设备级不写入任何 MEMORY.md 的规则'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac1 换机器就不成立的经验 -> §1 第一问归入设备级且不写入任何 MEMORY.md"
