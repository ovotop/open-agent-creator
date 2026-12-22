#!/usr/bin/env bash
# ac7: §3 两个存储域 -- Scenario: 用户级记忆的位置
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

require '`<用户目录>/.pi/agent/agent-memory/<agent>/`' '用户级记忆路径 `<用户目录>/.pi/agent/agent-memory/<agent>/`'
require '每个 agent 一个独立 git clone' '每个 agent 一个独立 git clone'
require '该目录本身是一个独立的 git 工作副本' '独立 git 工作副本'
require '远端地址只存在于它自己的 `.git/config`' '远端地址只在该 clone 的 `.git/config`'
require 'agent 定义仓库中不包含任何该远端的默认值' 'agent 定义仓库不 bake 默认远端地址'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac7 用户级记忆的位置 -> §3 给出用户目录路径、独立 git clone 与远端只在该 clone 配置"
