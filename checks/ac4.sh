#!/usr/bin/env bash
# ac4: §1 三级判定决策树 -- Scenario: 同时像两层的经验
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 1 三级判定决策树") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 1 三级判定决策树'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §1 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '一条候选同时包含项目级事实与用户级偏好时' '「同时像两层」的候选描述（WHEN）'
require '拆成两条分别归属：项目级事实进项目级，个人偏好进用户级' '「拆成两条分别归属」的处置规则（THEN）'
require '禁止加权评分：不得为内容、受众、共享方式、生命周期打分后合并判定，也不得用评分在两问之间折中' '「禁止加权评分合并判定」的判定禁止项（AND）'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac4 同时像两层的经验 -> §1 要求拆成两条分别归属且禁止加权评分"
