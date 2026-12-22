#!/usr/bin/env bash
# ac27: 交付的规范文档自身合规 -- Scenario: 三端 frontmatter 映射
set -euo pipefail

FILE="skills/open-agent-creator/references/three-end-matrix.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少映射表文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## frontmatter 字段映射表") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## frontmatter 字段映射表'" >&2
  exit 1
fi

fail=0

for column in 'pi' 'Claude Code' 'OpenCode' '证据等级'; do
  if ! grep -F -q -- "$column" <<<"$(grep -E '^\|' <<<"$section" | head -1)"; then
    echo "FAIL: frontmatter 字段映射表表头缺少列 '$column'" >&2
    fail=1
  fi
done

if ! grep -F -q -- '未验证项待实测补证据' <<<"$section"; then
  echo "FAIL: frontmatter 字段映射表下方缺少说明 '未验证项待实测补证据'" >&2
  fail=1
fi

fields_seen=""

while IFS= read -r line; do
  [[ "$line" == \|* ]] || continue
  grep -F -q -- '证据等级' <<<"$line" && continue
  if grep -E -q '^\|[[:space:]:|-]+\|$' <<<"$line"; then
    continue
  fi

  first_cell="$(awk -F'|' '{ c = $2; gsub(/^[ \t]+|[ \t]+$/, "", c); print c }' <<<"$line")"
  evidence="$(awk -F'|' '{ c = $(NF-1); gsub(/^[ \t]+|[ \t]+$/, "", c); print c }' <<<"$line")"
  field="${first_cell//\`/}"
  fields_seen+="$field"$'\n'

  if [[ "$evidence" != "本机实测" && "$evidence" != "未验证" ]] && ! grep -E -q '^源码行号 .+' <<<"$evidence"; then
    echo "FAIL: 字段 '$field' 的证据等级取值不在允许集合内: '$evidence'" >&2
    fail=1
  fi

  case "$field" in
    memory)
      if [[ "$evidence" != "未验证" ]]; then
        echo "FAIL: 字段 'memory'（含 Claude 以 cwd 为基准的记忆与目录软链容忍）无源码引用，必须标 未验证，实际: '$evidence'" >&2
        fail=1
      fi
      if ! grep -F -q -- 'cwd' <<<"$line" || ! grep -F -q -- '软链' <<<"$line"; then
        echo "FAIL: 字段 'memory' 行缺少 Claude 以 cwd 为基准且允许目录软链的说明" >&2
        fail=1
      fi
      ;;
    tools)
      if [[ "$evidence" != "未验证" ]]; then
        echo "FAIL: 字段 'tools'（含 OpenCode 的 {tool: bool} map）无源码引用，必须标 未验证，实际: '$evidence'" >&2
        fail=1
      fi
      if ! grep -F -q -- '{tool: bool}' <<<"$line"; then
        echo "FAIL: 字段 'tools' 行缺少 OpenCode 的 {tool: bool} map 说明" >&2
        fail=1
      fi
      ;;
    targets)
      if [[ "$evidence" != "未验证" ]]; then
        echo "FAIL: 字段 'targets'（含 OpenCode 未知 key 的 providerOptions 行为）无源码引用，必须标 未验证，实际: '$evidence'" >&2
        fail=1
      fi
      if ! grep -F -q -- 'providerOptions' <<<"$line"; then
        echo "FAIL: 字段 'targets' 行缺少 OpenCode 未知 key 作为 providerOptions 发往模型 API 的说明" >&2
        fail=1
      fi
      ;;
  esac
done <<<"$section"

for f in name description tools permission memory model mode skills targets; do
  if ! grep -F -x -q -- "$f" <<<"$fields_seen"; then
    echo "FAIL: frontmatter 字段映射表缺少字段 '$f' 的行" >&2
    fail=1
  fi
done

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac27 三端 frontmatter 映射 -> frontmatter 字段映射表覆盖 9 个字段，每行标注证据等级，无源码引用的三行显式标 未验证"
