#!/usr/bin/env bash
# Scenario ac6 (SC6): 模板与文档同步
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

SKILL_DIR="$ROOT/skills/open-agent-creator"
BODY="$SKILL_DIR/templates/agent/memory-body.md"
SPEC="$SKILL_DIR/references/memory-spec.md"
MATRIX="$SKILL_DIR/references/three-end-matrix.md"
SKILL="$SKILL_DIR/SKILL.md"
MAIN_SPEC="$ROOT/openspec/specs/agent-memory/spec.md"
DELTA_SPEC="$ROOT/openspec/changes/archive/2026-12-26-agent-memory-adapters/specs/agent-memory/spec.md"

# ============================================================================
# WHEN: 检查交付的模板与规范文档
# ============================================================================
for f in "$BODY" "$SPEC" "$MATRIX" "$SKILL" "$MAIN_SPEC" "$DELTA_SPEC"; do
  assert_file "$f"
done

body=$(cat "$BODY")
spec=$(cat "$SPEC")
matrix=$(cat "$MATRIX")
skill=$(cat "$SKILL")
main_spec=$(cat "$MAIN_SPEC")
delta_spec=$(cat "$DELTA_SPEC")

# ============================================================================
# THEN: templates/agent/memory-body.md 的跨端说明为“三端均自动注入项目级、
#       用户级仍按路径读取”，并保留逐字覆盖句与三问/四行/归并纪律
# ============================================================================
read_section=$(awk '/^## 开工先读什么/{flag=1} flag && /^## / && !/^## 开工先读什么/{exit} flag' "$BODY")
[ -n "$read_section" ] || fail "memory-body.md must keep the '## 开工先读什么' section"

# 跨端说明：三端均自动注入项目级、用户级仍按路径读取
assert_contains "$read_section" "跨端差异"
assert_contains "$read_section" "三端均自动注入项目级"
assert_contains "$read_section" "Claude Code 与 OpenCode"
assert_contains "$read_section" "用户级不被自动注入"
assert_contains "$read_section" "仍按上面的路径读取"
# 被推翻的旧说法不得残留
assert_not_contains "$body" "不注入任何记忆"
assert_not_contains "$body" "Claude Code 与 OpenCode 不注入"
# 项目级路径在前、用户级在后
proj_idx=$(printf '%s' "$read_section" | grep -bo '项目级' | head -1 | cut -d: -f1)
user_idx=$(printf '%s' "$read_section" | grep -bo '用户级' | head -1 | cut -d: -f1)
[ -n "$proj_idx" ] && [ -n "$user_idx" ] || fail "read section must mention both 项目级 and 用户级"
[ "$proj_idx" -lt "$user_idx" ] || fail "project-level path must come before user-level path in read section"

# 逐字覆盖句（含原文引号字符一致）
assert_contains "$body" '忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`'
# 禁止直接往 MEMORY.md 追加
assert_contains "$body" '禁止直接往 `MEMORY.md` 追加'

# 三问纪律
assert_contains "$body" "三问"
assert_contains "$body" "换一台机器还成立吗"
assert_contains "$body" "换一个仓库还成立吗"
# 四行纪律
assert_contains "$body" "四行"
assert_contains "$body" "内容、受众、共享方式、生命周期"
# 归并纪律
assert_contains "$body" "## 何时归并"
assert_contains "$body" "mem(<agent>): <一句话>"
assert_contains "$body" "不被注入"

# ============================================================================
# AND: references/memory-spec.md 增补三端自动注入适配契约（§3 唯一注入槽与
#      §8 软链政策不变，路径示例用 <用户目录>/... 占位）
# ============================================================================
adapter_section=$(awk '/^## 9 三端自动注入适配/{flag=1} flag' "$SPEC")
[ -n "$adapter_section" ] || fail "memory-spec.md must add a '## 9 三端自动注入适配' section"

# 关键契约词
assert_contains "$adapter_section" "memory-inject.sh"
assert_contains "$adapter_section" "SubagentStart"
assert_contains "$adapter_section" "additionalContext"
assert_contains "$adapter_section" "hookSpecificOutput"
assert_contains "$adapter_section" "settings.json"
assert_contains "$adapter_section" "受管"
assert_contains "$adapter_section" "open-agent-memory.js"
assert_contains "$adapter_section" "experimental.chat.system.transform"
assert_contains "$adapter_section" "200 行"
assert_contains "$adapter_section" "16384"
assert_contains "$adapter_section" "fail-open"
assert_contains "$adapter_section" "规则 8"
assert_contains "$adapter_section" "JSONC"
assert_contains "$adapter_section" "<用户目录>/"

# 新增节路径示例一律用 <用户目录>/... 占位，不写 ~/. 或绝对路径
assert_not_contains "$adapter_section" "~/."
assert_not_contains "$adapter_section" "/home/"

# §3 唯一注入槽不变
sec3=$(awk '/^## 3 两个存储域/{flag=1} /^## 4 /{flag=0} flag' "$SPEC")
[ -n "$sec3" ] || fail "memory-spec.md must keep section 3"
assert_contains "$sec3" '唯一注入槽：`memory: {scope: project, path: <agent>}`'
assert_contains "$sec3" "注入槽只给项目级"
assert_contains "$sec3" "用户级记忆不被自动注入，靠 agent 正文指示读取"

# §8 软链政策不变：仍默认禁用，不含 Claude/OpenCode 记忆软链授权
sec8=$(awk '/^## 8 软链政策/{flag=1} /^## 9 /{flag=0} flag' "$SPEC")
[ -n "$sec8" ] || fail "memory-spec.md must keep section 8"
assert_contains "$sec8" "软链默认禁用"
assert_contains "$sec8" "Claude 侧与 OpenCode 侧不建任何记忆软链"
assert_contains "$sec8" "唯一被授权的软链是 pi 的 agent 定义文件"
assert_not_contains "$sec8" "Claude 侧允许"
assert_not_contains "$sec8" "OpenCode 侧允许"
assert_not_contains "$sec8" "授权 Claude"
assert_not_contains "$sec8" "授权 OpenCode"
assert_not_contains "$sec8" "记忆软链可用"

# 既有的覆盖句定义仍与模板逐字一致
assert_contains "$spec" '覆盖句逐字为：忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`'

# ============================================================================
# AND: references/three-end-matrix.md 的 memory 行给出源码级/实测证据与
#      停用原生 memory 的原因
# ============================================================================
mem_row=$(grep -F '| `memory` |' "$MATRIX" | head -1)
[ -n "$mem_row" ] || fail "three-end-matrix.md must keep a '| \`memory\` |' row"
assert_not_contains "$mem_row" "未验证"
assert_contains "$mem_row" "本机实测"
assert_contains "$mem_row" "agent-memory.js"
assert_contains "$mem_row" "SubagentStart"
assert_contains "$mem_row" "experimental.chat.system.transform"

# 表下事实说明：pi 源码 / Claude 实测与停用原因 / OpenCode 实测 / 三端适配器现状
assert_contains "$matrix" "agent-memory.js"
assert_contains "$matrix" "200 行"
assert_contains "$matrix" "16KB"
assert_contains "$matrix" "拒绝软链"
assert_contains "$matrix" "2.1.274"
assert_contains "$matrix" 'user`/`project`/`local'
assert_contains "$matrix" "sanitize"
assert_contains "$matrix" "25000"
assert_contains "$matrix" "cwd"
assert_contains "$matrix" "第二真相源"
assert_contains "$matrix" "additionalContext"
assert_contains "$matrix" "settings.json"
assert_contains "$matrix" "1.18.31"
assert_contains "$matrix" "命中 0"
assert_contains "$matrix" "experimental.chat.system.transform"
assert_contains "$matrix" "sessionID"
assert_contains "$matrix" "system: string[]"
assert_contains "$matrix" "memory-inject.sh"
assert_contains "$matrix" "open-agent-memory.js"
assert_contains "$matrix" "link.sh"
assert_contains "$matrix" "fail-open"
assert_contains "$matrix" "16384"
assert_not_contains "$matrix" "~/."
assert_not_contains "$matrix" "/home/"

# ============================================================================
# AND: SKILL.md 勾选调研待办并补适配器摘要
# ============================================================================
assert_contains "$skill" "- [x] 调研 Claude Code / OpenCode 的记忆如何与 pi 兼容"
assert_not_contains "$skill" "- [ ] 调研 Claude Code / OpenCode 的记忆如何与 pi 兼容"
# 自我进化流程已勾选（ac6 同步：归档后的 SKILL.md）
assert_contains "$skill" "- [x] 自我进化流程"
assert_not_contains "$skill" "不注入任何记忆"
assert_not_contains "$skill" "Claude Code 与 OpenCode 不注入"

mem_section=$(awk '/^## 记忆与部署/{flag=1} flag && /^## / && !/^## 记忆与部署/{exit} flag' "$SKILL")
[ -n "$mem_section" ] || fail "SKILL.md must keep the '## 记忆与部署' section"
assert_contains "$mem_section" "适配器"
assert_contains "$mem_section" "三端都自动注入项目级"
assert_contains "$mem_section" "link.sh"
assert_contains "$mem_section" "memory-inject.sh"
assert_contains "$mem_section" "SubagentStart"
assert_contains "$mem_section" "experimental.chat.system.transform"
assert_contains "$mem_section" "用户级不被自动注入"

# ============================================================================
# AND: 主 spec 既有 Scenario「正文指示覆盖三个问题」仍存在且不与
#      “Claude/OpenCode 不注入”冲突；change delta spec 含
#      「三端记忆注入适配器」Requirement（主 spec 合并由 archive 执行）
# ============================================================================
assert_contains "$main_spec" "#### Scenario: 正文指示覆盖三个问题"
assert_contains "$main_spec" "含跨端差异说明"
assert_contains "$main_spec" '忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`'
assert_not_contains "$main_spec" "不注入任何记忆"
assert_not_contains "$main_spec" "Claude Code 与 OpenCode 不注入"

# 主 spec 的“示例路径的写法”场景与新增文档一致（占位符、无绝对路径）
assert_contains "$main_spec" "#### Scenario: 示例路径的写法"
assert_contains "$main_spec" "用占位符表达跨端位置"

# change delta spec 承载新增 Requirement（archive 时合并入主 spec）
assert_contains "$delta_spec" "### Requirement: 三端记忆注入适配器"
assert_contains "$delta_spec" "#### Scenario: 模板与文档同步"
