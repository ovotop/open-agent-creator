#!/usr/bin/env bash
# ac12: §5 写入两段 -- Scenario: 设备相关的本地内容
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

require '只在本机成立且需要随记忆目录落地的信息写入被忽略的 `local/` 目录' '本机信息写入被忽略的 local/ 目录'
require '`local/` 不进入 `MEMORY.md`、不被注入、不产生提交' 'local/ 不进入 MEMORY.md、不被注入、不产生提交'

if [[ ! -f "$GITIGNORE" ]]; then
  echo "FAIL: 缺少模板文件 $GITIGNORE" >&2
  fail=1
else
  lines="$(wc -l <"$GITIGNORE" | tr -d '[:space:]')"
  if [[ "$lines" != "2" ]]; then
    echo "FAIL: $GITIGNORE 总行数不是 2（实际: $lines）" >&2
    fail=1
  fi
  second="$(sed -n '2p' "$GITIGNORE")"
  if [[ "$second" != "local/" ]]; then
    echo "FAIL: $GITIGNORE 第二行不是 local/（实际: $second）" >&2
    fail=1
  fi
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac12 设备相关的本地内容 -> §5 写明 local/ 用途与不进入 MEMORY.md/不注入/不提交，模板 .gitignore 恰好两行且第二行为 local/"
