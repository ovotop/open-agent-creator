#!/usr/bin/env bash
# ac3: §1 三级判定决策树 -- Scenario: 换仓库仍成立的经验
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

require '是 → 进入第 2 问' '第一问判「是」后进入第二问的分支'
require '是 → 用户级' '第二问的「是 → 用户级」分支'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac3 换仓库仍成立的经验 -> §1 两问皆「是」归入用户级"
