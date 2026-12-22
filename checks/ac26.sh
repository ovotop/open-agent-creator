#!/usr/bin/env bash
# ac26: 交付的规范文档自身合规 -- Scenario: canonical 样例可直接加载
set -euo pipefail

FILE="skills/open-agent-creator/templates/agent/agent.example.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少 canonical 样例 $FILE" >&2
  exit 1
fi

frontmatter="$(awk '
  NR == 1 && $0 == "---" { in_fm = 1; next }
  in_fm && $0 == "---" { exit }
  in_fm { print }
' "$FILE")"

if [[ -z "$frontmatter" ]]; then
  echo "FAIL: $FILE 缺少以 --- 包围的 frontmatter" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$frontmatter"; then
    echo "FAIL: $FILE 的 frontmatter 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require 'memory: {scope: project, path: <agent>}' '项目级记忆槽'
require 'targets: [pi, claude, opencode]' '三端 targets 声明'

for field in name description model; do
  if ! grep -E -q "^${field}: .+" <<<"$frontmatter"; then
    echo "FAIL: $FILE 的 frontmatter 缺少 '${field}: <值>' 行" >&2
    fail=1
  fi
done

if ! grep -E -q '^tools: [a-z0-9_-]+(, [a-z0-9_-]+)+$' <<<"$frontmatter"; then
  echo "FAIL: $FILE 的 frontmatter 缺少小写逗号分隔的 tools 行（期望形如 'tools: read, grep, find, ls, edit, write, bash'）" >&2
  fail=1
fi

if grep -F -q -- 'permission: bash' "$FILE"; then
  echo "FAIL: $FILE 含会导致整份文件被拒的字段 'permission: bash'" >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac26 canonical 样例可直接加载 -> agent.example.md 的 frontmatter 含 name/description/model 行、声明三端 targets 与项目级记忆槽，tools 为小写 CSV，且不含 permission: bash"
