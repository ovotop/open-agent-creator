#!/usr/bin/env bash
# ac10: §3 两个存储域 -- Scenario: 项目级记忆的坏写入范围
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

require '注入槽只给项目级' '注入槽只给项目级的规则'
require 'agent 在注入槽内追加了错误内容时' 'agent 在注入槽内追加错误内容的前提（WHEN）'
require '该内容落在项目仓库中，可被代码评审发现并回滚' '坏写入落在项目仓库可评审可回滚'
require '不落在未经评审的个人仓库' '坏写入不落在未经评审的个人仓库'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac10 项目级记忆的坏写入范围 -> §3 写明注入槽只给项目级、坏写入落在项目仓可 review 可回滚且不落个人仓"
