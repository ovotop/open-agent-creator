#!/usr/bin/env bash
# ac13: §5 写入两段 -- Scenario: 归并后的经验
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"
MEMORY="skills/open-agent-creator/templates/agent/MEMORY.md"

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

require '经剪枝去重后被判定为持久经验的观察写入 `MEMORY.md` 或由 `MEMORY.md` 指针引用的展开文件' '经剪枝去重后的持久经验写入 MEMORY.md 或指针引用的展开文件'
require '`MEMORY.md` 是薄索引' 'MEMORY.md 是薄索引'
require '展开内容放在 `notes/` 展开文件' '展开内容放在 notes/ 展开文件'
require '`MEMORY.md` 保持在 200 行与 16KB 之内' 'MEMORY.md 保持在 200 行与 16KB 之内'

if [[ ! -f "$MEMORY" ]]; then
  echo "FAIL: 缺少模板文件 $MEMORY" >&2
  fail=1
else
  if ! grep -F -q -- '- [部署步骤](notes/deploy.md)' "$MEMORY"; then
    echo "FAIL: $MEMORY 缺少指针格式示例 '- [部署步骤](notes/deploy.md)'" >&2
    fail=1
  fi
  if ! grep -F -q -- '本文件保持在 200 行与 16KB 之内' "$MEMORY"; then
    echo "FAIL: $MEMORY 缺少 200 行与 16KB 限额说明" >&2
    fail=1
  fi
  if ! grep -F -q -- '写入纪律见正文' "$MEMORY"; then
    echo "FAIL: $MEMORY 缺少顶部提示 '写入纪律见正文'" >&2
    fail=1
  fi
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac13 归并后的经验 -> §5 写明薄索引 + notes/ 展开文件与 200 行/16KB 限额，模板 MEMORY.md 含指针示例、限额说明与顶部提示"
