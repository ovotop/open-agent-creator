#!/usr/bin/env bash
# ac19: §6 提交与冲突规则 -- Scenario: 推送从不自动执行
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

require '同步流程完成时，`memory.sh sync` 只打印一条可复制的 push 命令给人执行' '同步流程完成时只打印可复制的 push 命令给人执行'
require '流程本身不执行推送' '流程本身不执行推送'
require '`AGENTS.md` 禁止 agent push' 'AGENTS.md 禁止 agent push 的依据'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac19 推送从不自动执行 -> §6 写明 sync 只打印可复制的 push 命令给人执行、流程本身不执行推送，依据是 AGENTS.md 禁止 agent push"
