#!/usr/bin/env bash
# ac7: SC7 文档与入口同步 -- Scenario: 文档与入口同步
# 断言：SKILL.md 勾选「自我进化流程（lesson → rule → eval → gate）」、补自我进化摘要
# 并指向 references/evolution.md 与 templates/evolution/、目录树补 evolution.md 与
# templates/evolution/；references/README.md 列出实际交付的参考文件
#（memory-spec.md、three-end-matrix.md、evolution.md），无「框架占位」与不存在的计划文件；
# references/memory-spec.md §4 目录树含 evolution/ 并指向 evolution.md，且声明两条边界
#（会话内提交点触发集显式包含 evolution/ 变更 + memory.sh sync 只覆盖 MEMORY.md / notes/*
# 不自动提交；evolution/rules/R-*.md 是 MEMORY.md 合法指针目标 + §5 显式例外 + lint 规则 7
# 只扫 ](notes/...)）；delta spec 含 ## Purpose（>=50 字符）且 #### Scenario: 恰好 7 个。
set -euo pipefail

SKILL_MD="skills/open-agent-creator/SKILL.md"
README_MD="skills/open-agent-creator/references/README.md"
MEMORY_SPEC="skills/open-agent-creator/references/memory-spec.md"
DELTA_SPEC="openspec/changes/agent-self-evolution/specs/agent-evolution/spec.md"

fail=0

require_file() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    echo "FAIL: 缺少文件 $file" >&2
    fail=1
  fi
}

require_file "$SKILL_MD"
require_file "$README_MD"
require_file "$MEMORY_SPEC"
require_file "$DELTA_SPEC"

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

require_text() {
  local file="$1" pattern="$2" reason="$3"
  if ! grep -F -q -- "$pattern" "$file"; then
    echo "FAIL: $file 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require_text_in() {
  local text="$1" pattern="$2" reason="$3"
  if ! printf '%s\n' "$text" | grep -F -q -- "$pattern"; then
    echo "FAIL: ${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

forbid_text() {
  local file="$1" pattern="$2" reason="$3"
  if grep -F -q -- "$pattern" "$file"; then
    echo "FAIL: $file 不得出现${reason}（发现: $pattern）" >&2
    fail=1
  fi
}

# ============================================================================
# SKILL.md：勾选待办、补自我进化摘要、指向规范与模板、目录树同步
# ============================================================================
require_text "$SKILL_MD" '- [x] 自我进化流程（lesson → rule → eval → gate）' '已勾选的自我进化待办'
forbid_text "$SKILL_MD" '- [ ] 自我进化流程' '未勾选的自我进化待办'

responsibility_section=$(awk '/^## 这个 skill 负责什么/{flag=1} flag && /^## / && !/^## 这个 skill 负责什么/{exit} flag' "$SKILL_MD")
[ -n "$responsibility_section" ] || { echo "FAIL: SKILL.md 缺少 '## 这个 skill 负责什么' 节" >&2; fail=1; }
require_text_in "$responsibility_section" '自我进化' 'SKILL.md「这个 skill 负责什么」缺自我进化摘要'
require_text_in "$responsibility_section" '`references/evolution.md`' 'SKILL.md 自我进化摘要指向规范'
require_text_in "$responsibility_section" '`templates/evolution/`' 'SKILL.md 自我进化摘要指向模板'

toc_section=$(awk '/^## 目录/{flag=1} flag && /^## / && !/^## 目录/{exit} flag' "$SKILL_MD")
[ -n "$toc_section" ] || { echo "FAIL: SKILL.md 缺少 '## 目录' 节" >&2; fail=1; }
require_text_in "$toc_section" 'evolution.md' 'SKILL.md 目录树补 references/evolution.md'
require_text_in "$toc_section" 'templates/evolution/' 'SKILL.md 目录树补 templates/evolution/'

# ============================================================================
# references/README.md：列出实际交付的三个参考文件，去掉框架占位与不存在的计划文件
# ============================================================================
for ref in 'memory-spec.md' 'three-end-matrix.md' 'evolution.md'; do
  require_text "$README_MD" "$ref" "实际交付的参考文件 $ref"
done
forbid_text "$README_MD" '框架占位' '「框架占位」字样'
forbid_text "$README_MD" '计划文件' '「计划文件」字样'
forbid_text "$README_MD" 'init-contract.md' '不存在的计划文件 init-contract.md'
forbid_text "$README_MD" 'portability-lint.md' '不存在的计划文件 portability-lint.md'

# ============================================================================
# references/memory-spec.md §4：目录树含 evolution/、指向 evolution.md、两条边界
# ============================================================================
sec4=$(awk '/^## 4 /{flag=1} flag && /^## / && !/^## 4 /{exit} flag' "$MEMORY_SPEC")
[ -n "$sec4" ] || { echo "FAIL: memory-spec.md 缺少 §4 目录树与项目根解析" >&2; fail=1; }

require_text_in "$sec4" 'evolution/' '§4 目录树与说明中的 evolution/'
require_text_in "$sec4" 'references/evolution.md' '§4 指向 references/evolution.md'

# 边界一：会话内提交点触发集显式包含 evolution/ 变更（扩展 §6 触发集；
#        memory.sh sync 只覆盖 MEMORY.md / notes/*，不自动提交 evolution/）
require_text_in "$sec4" '会话内提交点' '§4 会话内提交点边界'
require_text_in "$sec4" '扩展 §6 触发集' '§4 扩展 §6 触发集声明'
require_text_in "$sec4" '`memory.sh sync`' '§4 memory.sh sync 边界'
require_text_in "$sec4" '`MEMORY.md` 与 `notes/*`' '§4 sync 只覆盖 MEMORY.md 与 notes/*'
require_text_in "$sec4" '不自动提交 `evolution/`' '§4 sync 不自动提交 evolution/'

# 边界二：evolution/rules/R-*.md 是 MEMORY.md 合法指针目标（§5 显式例外；
#        既有 lint 规则 7 只扫 ](notes/...)，不检查其断链）
require_text_in "$sec4" '`evolution/rules/R-*.md`' '§4 evolution/rules/R-*.md 指针目标声明'
require_text_in "$sec4" '合法指针目标' '§4 合法指针目标声明'
require_text_in "$sec4" '显式例外' '§4 §5 显式例外声明'
require_text_in "$sec4" '规则 7' '§4 lint 规则 7 边界'
require_text_in "$sec4" '](notes/...)' '§4 lint 规则 7 只扫 ](notes/...) 的说明'

# §4 路径示例只用占位符，不出现 ~/ 或绝对路径
if printf '%s\n' "$sec4" | grep -F -q -e '~/' -e '/home/'; then
  echo "FAIL: memory-spec.md §4 出现绝对路径或以 ~ 开头的路径" >&2
  fail=1
fi

# ============================================================================
# delta spec：## Purpose（>=50 字符）与恰好 7 个 #### Scenario:
# ============================================================================
require_text "$DELTA_SPEC" '## Purpose' 'capability 的 `## Purpose` 节'

purpose=$(awk '/^## Purpose/{flag=1} flag && /^## / && !/^## Purpose/{exit} flag' "$DELTA_SPEC" | tail -n +2 | tr -d '[:space:]')
purpose_len=${#purpose}
if [[ "$purpose_len" -lt 50 ]]; then
  echo "FAIL: delta spec 的 ## Purpose 正文少于 50 字符（实际 ${purpose_len}）" >&2
  fail=1
fi

scenario_count=$(grep -c '^#### Scenario:' "$DELTA_SPEC" || true)
if [[ "$scenario_count" -ne 7 ]]; then
  echo "FAIL: delta spec 的 #### Scenario: 应恰好 7 个（实际 ${scenario_count}）" >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac7 文档与入口同步 -> SKILL.md 勾选/摘要/目录、README 实际参考文件表、memory-spec §4 目录树与两条边界、delta spec Purpose 与 7 个 Scenario 齐全"
