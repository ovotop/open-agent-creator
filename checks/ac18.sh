#!/usr/bin/env bash
# ac18: §7 local-only 降级 -- Scenario: 本地模式的同步
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 7 local-only 降级") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 7 local-only 降级'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §7 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '记忆目录未配置远端时执行 `memory.sh sync`' '未配置远端时执行同步的前提'
require '跳过拉取与推送打印，只跑检查，以及给了 `--message` 时的提交' '本地模式同步跳过拉取与推送打印，只跑检查与按需提交'
require '本地模式只豁免拉取与推送打印；工作区脏且缺 `--message` 时仍以非零状态退出（退出码 2）' '本地模式脏工作区缺 --message 仍以退出码 2 非零退出'
require '以零状态退出，并说明当前为本地模式' '其余情况以零状态退出并说明当前为本地模式'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac18 本地模式的同步 -> §7 写明无远端时跳过拉取与推送打印、只跑检查与按需提交，脏且缺 --message 以退出码 2 非零退出，其余零退出并说明本地模式"
