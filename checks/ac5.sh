#!/usr/bin/env bash
# ac5: §2 四行自洽校验 -- Scenario: 落层后的自洽校验
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 2 四行自洽校验") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 2 四行自洽校验'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §2 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '候选判定归属某一层后' '「已判定归属某一层」的前提（WHEN）'
require '用四行核对它的内容、受众、共享方式与生命周期是否都与该层一致' '「用四行核对」的总要求'
require '| 行 | 项目级 | 用户级 |' '四行校验表的表头（项目级 / 用户级两列）'
require '| 内容 | 这个仓库的事实 | 这个人的偏好' '内容行的两层取值'
require '| 受众 | 仓库协作者 | agent 使用者 |' '受众行的两层取值'
require '| 共享方式 | 项目仓 commit → PR review | 独立仓 remote |' '共享方式行的两层取值'
require '| 生命周期 | 随项目归档失效 | 跨项目长期 |' '生命周期行的两层取值'
require '结果是拆成两条而不是改判到另一层' '不自洽时拆成两条而不是改判的规则'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac5 落层后的自洽校验 -> §2 四行校验表齐备且不自洽时拆成两条而不是改判"
