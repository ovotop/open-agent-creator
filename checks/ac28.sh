#!/usr/bin/env bash
# ac28: 交付的规范文档自身合规 -- Scenario: 工具名与模型映射表
set -euo pipefail

FILE="skills/open-agent-creator/references/three-end-matrix.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少映射表文件 $FILE" >&2
  exit 1
fi

fail=0

headings="$(grep -E '^## ' "$FILE" || true)"
expected="$(printf '%s\n' \
  '## frontmatter 字段映射表' \
  '## 工具名映射表' \
  '## 模型映射表')"
if [[ "$headings" != "$expected" ]]; then
  echo "FAIL: $FILE 的 H2 章节与契约的三个标题（frontmatter 字段映射表 / 工具名映射表 / 模型映射表）不符" >&2
  fail=1
fi

section_of() {
  awk -v heading="$1" '
    index($0, heading) == 1 { in_section = 1; next }
    in_section && /^## / { exit }
    in_section { print }
  ' "$FILE"
}

check_table() {
  local heading="$1"
  local first_column="$2"
  local section
  section="$(section_of "$heading")"
  if [[ -z "$section" ]]; then
    echo "FAIL: $FILE 缺少 H2 章节 '$heading'" >&2
    fail=1
    return
  fi

  local header
  header="$(grep -E '^\|' <<<"$section" | head -1)"
  local column
  for column in "$first_column" 'Claude Code' 'OpenCode' '证据等级'; do
    if ! grep -F -q -- "$column" <<<"$header"; then
      echo "FAIL: '$heading' 表头缺少列 '$column'" >&2
      fail=1
    fi
  done

  local rows=0
  local line first_cell evidence cell
  while IFS= read -r line; do
    [[ "$line" == \|* ]] || continue
    grep -F -q -- '证据等级' <<<"$line" && continue
    if grep -E -q '^\|[[:space:]:|-]+\|$' <<<"$line"; then
      continue
    fi
    rows=$((rows + 1))

    first_cell="$(awk -F'|' '{ c = $2; gsub(/^[ \t]+|[ \t]+$/, "", c); print c }' <<<"$line")"
    evidence="$(awk -F'|' '{ c = $(NF-1); gsub(/^[ \t]+|[ \t]+$/, "", c); print c }' <<<"$line")"

    if [[ "$evidence" != "本机实测" && "$evidence" != "未验证" ]] && ! grep -E -q '^源码行号 .+' <<<"$evidence"; then
      echo "FAIL: '$heading' 行 '${first_cell}' 的证据等级取值不在允许集合内: '$evidence'" >&2
      fail=1
    fi

    # 行内有任何一端标注未验证时，该行不得冒充实测
    local has_unverified=0
    local i nf
    nf="$(awk -F'|' '{ print NF }' <<<"$line")"
    for ((i = 2; i <= nf - 1; i++)); do
      cell="$(awk -F'|' -v i="$i" '{ c = $i; gsub(/^[ \t]+|[ \t]+$/, "", c); print c }' <<<"$line")"
      if grep -F -q -- '未验证' <<<"$cell"; then
        has_unverified=1
      fi
    done
    if [[ "$has_unverified" -eq 1 && "$evidence" != "未验证" ]]; then
      echo "FAIL: '$heading' 行 '${first_cell}' 含未验证的端，证据等级却标为 '$evidence'" >&2
      fail=1
    fi
  done <<<"$section"

  if [[ "$rows" -lt 1 ]]; then
    echo "FAIL: '$heading' 没有数据行" >&2
    fail=1
  fi
}

check_table '## 工具名映射表' 'canonical/pi 工具名'
check_table '## 模型映射表' 'canonical/pi 模型'

tools_section="$(section_of '## 工具名映射表')"
for tool in read grep find ls edit write bash; do
  if ! grep -F -q -- "\`$tool\`" <<<"$tools_section"; then
    echo "FAIL: 工具名映射表缺少 canonical/pi 工具名 '$tool'" >&2
    fail=1
  fi
done

if ! grep -F -q -- '未验证项待实测补证据' <<<"$tools_section"; then
  echo "FAIL: 工具名映射表下方缺少说明 '未验证项待实测补证据'" >&2
  fail=1
fi

models_section="$(section_of '## 模型映射表')"
if ! grep -F -q -- '未验证项待实测补证据' <<<"$models_section"; then
  echo "FAIL: 模型映射表下方缺少说明 '未验证项待实测补证据'" >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac28 工具名与模型映射表 -> 两张表表头含证据等级列，每行取值限于源码行号/本机实测/未验证，未经实测的条目显式标 未验证"
