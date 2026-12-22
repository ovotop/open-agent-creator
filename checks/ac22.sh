#!/usr/bin/env bash
# ac22: §7 local-only 降级 -- Scenario: 事后补上远端
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 7 local-only 降级") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 7 local-only 降级'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §7 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '在本地模式的记忆目录上执行 `memory.sh init --remote <url>`，该目录转为同步模式' '事后 init --remote 转同步模式'
require '已有本地内容不被覆盖' '已有本地内容不被覆盖'
require '补远端不覆盖已有文件' '补远端不覆盖已有文件'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac22 事后补上远端 -> §7 写明本地模式目录执行 init --remote <url> 转为同步模式，且已有本地内容不被覆盖"
