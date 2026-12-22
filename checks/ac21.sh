#!/usr/bin/env bash
# ac21: §7 local-only 降级 -- Scenario: 首次使用未配置远端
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

require '`memory.sh init` 不带 `--remote` 时，把记忆目录作为普通目录创建，并报告当前为 local-only（本地模式）' 'init 不带 --remote 时建普通目录并报告 local-only'
require '本地模式下 agent 的读写行为与已配置远端时一致' '本地模式下 agent 读写行为与已配置远端时一致'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac21 首次使用未配置远端 -> §7 写明 init 不带 --remote 建普通目录并报告 local-only，且 agent 读写行为与已配置远端时一致"
