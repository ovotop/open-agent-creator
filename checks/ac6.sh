#!/usr/bin/env bash
# ac6: §3 两个存储域 -- Scenario: 项目级记忆的位置
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 3 两个存储域") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 3 两个存储域'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §3 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '`<项目>/.pi/agent-memory/<agent>/`' '项目级记忆路径 `<项目>/.pi/agent-memory/<agent>/`'
require '项目级记忆位于项目仓库内' '项目级记忆位于项目仓库内的前提'
require '被项目仓库跟踪即表示与协作者共享' '被项目仓库跟踪即共享的规则'
require '被 git 忽略即表示仅本地' '被 git 忽略即仅本地的规则'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac6 项目级记忆的位置 -> §3 给出项目仓库内路径并写明跟踪=共享、忽略=仅本地"
