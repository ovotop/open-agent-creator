#!/usr/bin/env bash
# ac25: 示例路径的写法 -- Scenario: 示例路径的写法
set -euo pipefail

ROOT="skills/open-agent-creator"

if [[ ! -d "$ROOT" ]]; then
  echo "FAIL: 缺少目录 $ROOT" >&2
  exit 1
fi

fail=0
found_placeholder=0
found_file=0

while IFS= read -r file; do
  found_file=1
  for bad in '/home/' '/Users/' '~/'; do
    if grep -F -q -- "$bad" "$file"; then
      echo "FAIL: $file 含绝对路径或以用户目录缩写开头的路径 '$bad'" >&2
      fail=1
    fi
  done
  if grep -F -q -- '<用户目录>' "$file" || grep -F -q -- '<项目>' "$file"; then
    found_placeholder=1
  fi
done < <(find "$ROOT" -type f -name '*.md' | sort)

if [[ "$found_file" -ne 1 ]]; then
  echo "FAIL: $ROOT 下没有找到任何 .md 文件" >&2
  exit 1
fi

if [[ "$found_placeholder" -ne 1 ]]; then
  echo "FAIL: 交付的 .md 中没有任何占位符路径（期望出现 <用户目录> 或 <项目>）" >&2
  fail=1
fi

# 每个给出记忆路径示例的文件都必须用占位符表达项目级与用户级位置
for file in \
  "$ROOT/SKILL.md" \
  "$ROOT/references/memory-spec.md" \
  "$ROOT/templates/agent/memory-body.md" \
  "$ROOT/templates/agent/agent.example.md"; do
  if [[ ! -f "$file" ]]; then
    echo "FAIL: 缺少文件 $file" >&2
    fail=1
    continue
  fi
  for placeholder_path in '<项目>/.pi/agent-memory/' '<用户目录>/.pi/agent/agent-memory/'; do
    if ! grep -F -q -- "$placeholder_path" "$file"; then
      echo "FAIL: $file 缺少用占位符表达的记忆路径 '$placeholder_path'" >&2
      fail=1
    fi
  done
done

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac25 示例路径的写法 -> 交付的 .md 均不含 /home/、/Users/、~/，SKILL.md 与规范、模板用 <项目>/<用户目录> 占位符表达项目级与用户级记忆位置"
