#!/usr/bin/env bash
# ac8: §4 目录树与项目根解析 -- Scenario: 项目根的解析
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 4 目录树与项目根解析") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 4 目录树与项目根解析'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §4 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '按以下顺序解析项目级记忆的仓库根' '解析项目级记忆仓库根的入口（WHEN）'
require '从当前目录往上找最近一个含项目配置目录或 `.agents` 的祖先目录' '从当前目录往上找最近含项目配置目录或 .agents 的祖先'
require '到 home 为止（home 本身不是候选，也不越过 home 向上找）' '到 home 为止且 home 本身不是候选'
require '找不到才退回最近 git 根' '找不到才退回最近 git 根'
require '位于 linked worktree 时映射回主 checkout 的同名相对路径' 'linked worktree 映射回主 checkout 的同名相对路径'
require '不得用 git toplevel 代替上述规则' '不得用 git toplevel 代替上述规则'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac8 项目根的解析 -> §4 写明向上查找到 home 为止、退回 git 根、worktree 映射且禁用 git toplevel"
