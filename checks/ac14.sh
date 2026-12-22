#!/usr/bin/env bash
# ac14: §5 写入两段 -- Scenario: 索引里的指令句
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"
MEMORY="skills/open-agent-creator/templates/agent/MEMORY.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 5 写入两段") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 5 写入两段'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §5 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '`MEMORY.md` 中出现「必须」「禁止」「你应该」这类指令性语句时，该文件被判定为不合规' '指令性语句出现在 MEMORY.md 时判定为不合规'
require '指令只写在 agent 正文中' '指令只写在 agent 正文中'

if [[ ! -f "$MEMORY" ]]; then
  echo "FAIL: 缺少模板文件 $MEMORY" >&2
  fail=1
else
  for word in '必须' '禁止' '你应该'; do
    if grep -F -q -- "$word" "$MEMORY"; then
      echo "FAIL: $MEMORY 出现指令性词语 '$word'" >&2
      fail=1
    fi
  done
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac14 索引里的指令句 -> §5 写明指令性语句判定不合规且指令只写在正文，模板 MEMORY.md 不含必须/禁止/你应该"
