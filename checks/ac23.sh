#!/usr/bin/env bash
# ac23: §8 软链政策 -- Scenario: 无依据的软链
set -euo pipefail

FILE="skills/open-agent-creator/references/memory-spec.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少规范文件 $FILE" >&2
  exit 1
fi

fail=0

expected_headings=(
  "## 1 三级判定决策树"
  "## 2 四行自洽校验"
  "## 3 两个存储域"
  "## 4 目录树与项目根解析"
  "## 5 写入两段"
  "## 6 提交与冲突规则"
  "## 7 local-only 降级"
  "## 8 软链政策"
)

actual_headings="$(grep -E '^## ' "$FILE" || true)"
expected_joined="$(printf '%s\n' "${expected_headings[@]}")"

if [[ "$actual_headings" != "$expected_joined" ]]; then
  echo "FAIL: $FILE 的 H2 章节与契约的 8 个标题不符" >&2
  echo "期望:" >&2
  printf '%s\n' "$expected_joined" >&2
  echo "实际:" >&2
  printf '%s\n' "$actual_headings" >&2
  fail=1
fi

for word in '可以考虑' '也许' '尽量'; do
  if grep -F -q -- "$word" "$FILE"; then
    echo "FAIL: $FILE 含模糊措辞 '$word'" >&2
    fail=1
  fi
done

section="$(awk '
  index($0, "## 8 软链政策") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 8 软链政策'" >&2
  exit 1
fi

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: §8 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '只有同时具备源码级或本机实测证据、且 `link --check` 有断言能发现它未生效的软链才允许使用' '软链的两条准入条件（证据 + link --check 断言）'
require '任一条不满足时，该软链不被采用' '准入条件任一条不满足时该软链不被采用'
require '某条共享路径只能靠软链实现，且该软链没有证据支撑时，该软链不被采用' '无证据支撑的软链不被采用'
require '某条共享路径只能靠软链实现，且该软链不生效时表现为静默空读取时，该软链不被采用' '不生效且表现为静默空读取的软链不被采用'
require '改用拷贝，由漂移检查（`link --check`）发现不一致' '改用拷贝并由 link --check 负责漂移检查'
require 'pi 的记忆根、路径段、`MEMORY.md` 三层都拒绝软链' 'pi 记忆根/路径段/MEMORY.md 三层拒绝软链'
require '唯一被授权的软链是 pi 的 agent 定义文件' '唯一被授权的软链是 pi 的 agent 定义文件'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac23 无依据的软链 -> §8 写明软链准入条件、pi 三层拒绝软链与唯一授权落点，无依据或不生效的软链改用拷贝并由 link --check 发现漂移"
