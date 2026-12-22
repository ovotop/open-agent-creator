#!/usr/bin/env bash
# ac17: §6 提交与冲突规则 -- Scenario: 两个提交点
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

require '记忆内容的提交只有两个提交点' '记忆内容的提交只有两个提交点'
require '提交点一：agent 会话内提交' '提交点一：agent 会话内提交'
require '提交点二：`memory.sh sync` 同步时提交' '提交点二：memory.sh sync 同步时提交'
require '提交前先跑 lint' '会话内提交前跑 lint'
require '工作区干净时不提交' '工作区干净时不提交'
require '工作区存在未提交的记忆变更（`MEMORY.md` 或 `notes/*`）且不是会话内改动时，只有 `memory.sh sync` 能提交' '非会话内改动的脏变更只有 sync 能提交'
require '必须由调用方给出 `--message <一句话>`' 'sync 提交必须由调用方给出 --message'
require '未给 `--message` 且工作区有未提交的记忆变更时，`memory.sh sync` 以非零状态退出（退出码 2），不提交' '缺 --message 且有脏变更时非零退出且不提交'
require '同步提交不自行编造提交信息' 'sync 不自行编造提交信息'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac17 两个提交点 -> §6 写明两个提交点：会话内自提交带 lint 且干净不提交，sync 仅在脏且给定 --message 时提交，缺 --message 以退出码 2 非零退出不提交"
