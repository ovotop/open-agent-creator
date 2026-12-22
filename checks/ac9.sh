#!/usr/bin/env bash
# ac9: §3 两个存储域 -- Scenario: 注入的用户级记忆缺失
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

require '`memory: {scope: project, path: <agent>}`' '唯一注入槽 `memory: {scope: project, path: <agent>}`'
require '某 agent 的用户级记忆存在但项目级不存在时' '用户级记忆存在但项目级不存在的前提（WHEN）'
require '自动注入内容为空' '项目级缺失时自动注入内容为空'
require '该 agent 的正文仍指示它读取用户级记忆' '正文仍指示读取用户级记忆'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac9 注入的用户级记忆缺失 -> §3 写明唯一注入槽指向项目级、项目级缺失时注入为空且正文仍指示读用户级"
