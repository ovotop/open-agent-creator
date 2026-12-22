#!/usr/bin/env bash
# ac16: §6 提交与冲突规则 -- Scenario: 记忆内容变更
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

require '`MEMORY.md` 或由 `MEMORY.md` 指针引用的 `notes/*` 展开文件发生变化时产生一次提交' 'MEMORY.md 或 notes/* 展开文件变化时产生一次提交'
require '提交信息固定形如 `mem(<agent>): <一句话>`' '提交信息形如 mem(<agent>): <一句话>'
require '草稿文件的变化不产生提交' '草稿文件的变化不产生提交'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac16 记忆内容变更 -> §6 写明 MEMORY.md/notes/* 变化产生一次提交、提交信息形如 mem(<agent>): <一句话> 且草稿变化不提交"
