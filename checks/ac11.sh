#!/usr/bin/env bash
# ac11: §5 写入两段 -- Scenario: 未验证的观察
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"
GITIGNORE="skills/open-agent-creator/templates/agent/.gitignore"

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

require '会话中产生的尚未验证的观察一律写入草稿文件 `scratch.md`' '会话中产生的尚未验证的观察写入草稿文件 scratch.md'
require '`scratch.md` 被记忆仓库忽略且不被注入' 'scratch.md 被忽略且不被注入'

if [[ ! -f "$GITIGNORE" ]]; then
  echo "FAIL: 缺少模板文件 $GITIGNORE" >&2
  fail=1
elif ! grep -F -x -q -- 'scratch.md' "$GITIGNORE"; then
  echo "FAIL: $GITIGNORE 未包含忽略项 scratch.md" >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac11 未验证的观察 -> §5 写明草稿文件 scratch.md 被忽略且不被注入，模板 .gitignore 忽略 scratch.md"
