#!/usr/bin/env bash
# ac20: §6 提交与冲突规则 -- Scenario: 跨设备冲突
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 6 提交与冲突规则") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 6 提交与冲突规则'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §6 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '同步的 `git pull --rebase` 产生冲突时，流程以非零状态中止且不产生提交' 'rebase 冲突时非零中止且不提交'
require '冲突现场保留给人裁决' '冲突现场保留给人裁决'
require '不自动合并 `MEMORY.md`，不自动合并记忆内容' '不自动合并 MEMORY.md 与记忆内容'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac20 跨设备冲突 -> §6 写明 rebase 冲突以非零状态中止且不产生提交，冲突现场保留给人裁决且不自动合并记忆内容"
