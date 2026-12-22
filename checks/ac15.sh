#!/usr/bin/env bash
# ac15: §5 写入两段 -- Scenario: 注入块与归并通道冲突
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"
BODY="skills/open-agent-creator/templates/agent/memory-body.md"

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

override='忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`'

require 'pi 的记忆注入段落排在 agent 正文之后，且指示 agent 直接往 `MEMORY.md` 追加内容' '注入段落指示直接追加内容且排在正文之后的背景（WHEN）'
require '以 agent 正文中的覆盖句为准：注入块中「直接追加」的指示不生效' '以正文覆盖句为准的结论（THEN）'
require "$override" '逐字覆盖句'

if [[ ! -f "$BODY" ]]; then
  echo "FAIL: 缺少模板文件 $BODY" >&2
  fail=1
elif ! grep -F -q -- "$override" "$BODY"; then
  echo "FAIL: $BODY 缺少逐字覆盖句: $override" >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac15 注入块与归并通道冲突 -> §5 写明注入块排在正文之后并以正文覆盖句为准，模板 memory-body.md 逐字包含覆盖句"
