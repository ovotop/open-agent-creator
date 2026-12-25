#!/usr/bin/env bash
# Scenario ac4 (SC4): Claude 目标文件规则 10/11 违规
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

repo="$TMP/repo"

write_agent() {
  local name="$1" targets="${2:-targets: [claude]}"
  mkdir -p "$repo/agents"
  {
    printf '%s\n' '---'
    printf '%s\n' "name: $name"
    printf '%s\n' 'description: 评审改动的 agent'
    printf '%s\n' 'tools: read, grep'
    printf '%s\n' "$targets"
    printf '%s\n' '---'
    printf '%s\n' ''
    printf '%s\n' '# agent body'
  } > "$repo/agents/$name.md"
}

# write_claude_target <name> <tools_line> [extra frontmatter lines...]
write_claude_target() {
  local name="$1" tools_line="$2"; shift 2
  mkdir -p "$HOME/.claude/agents"
  {
    printf '%s\n' '---'
    printf '%s\n' "name: $name"
    printf '%s\n' 'description: 评审改动的 agent'
    printf '%s\n' "$tools_line"
    printf '%s\n' 'model: sonnet'
    printf '%s\n' "$@"
    printf '%s\n' '---'
    printf '%s\n' ''
    printf '%s\n' '# claude target body'
  } > "$HOME/.claude/agents/$name.md"
}

expect_rule_only() {
  local agent="$1" rule="$2"
  run_cmd "$LINK" lint --repo "$repo" --agent "$agent"
  assert_rc 1
  assert_contains "$OUT" "lint violation: $agent: $rule:"
  local other
  for other in 1 2 3 4 6 7 8 9 10 11 12; do
    [ "$other" = "$rule" ] && continue
    assert_not_contains "$OUT" ": $other:"
  done
}

# ---- AND: render 落盘的合规 Claude 目标文件通过 ----
make_agent_repo "$repo"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_file "$HOME/.claude/agents/code-reviewer.md"
run_cmd "$LINK" lint --repo "$repo" --agent "code-reviewer"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for rendered claude target, got: [$OUT]"

# ---- AND: 手写合规 Claude 目标文件（name/description/tools: Read, Grep/model）通过 ----
write_agent "legal-claude-target"
write_claude_target "legal-claude-target" 'tools: Read, Grep'
run_cmd "$LINK" lint --repo "$repo" --agent "legal-claude-target"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for legal claude target, got: [$OUT]"

# ---- 规则 10: 白名单外 key 逐 key 单独夹具 ----
write_agent "rule10-hooks"
write_claude_target "rule10-hooks" 'tools: Read, Grep' \
  'hooks:' \
  '  PreToolUse:' \
  '    - matcher: Bash'
expect_rule_only "rule10-hooks" 10

write_agent "rule10-pretooluse"
write_claude_target "rule10-pretooluse" 'tools: Read, Grep' \
  'PreToolUse: true'
expect_rule_only "rule10-pretooluse" 10

write_agent "rule10-memory"
write_claude_target "rule10-memory" 'tools: Read, Grep' \
  'memory: {scope: project, path: rule10-memory}'
expect_rule_only "rule10-memory" 10

write_agent "rule10-permission"
write_claude_target "rule10-permission" 'tools: Read, Grep' \
  'permission: bash'
expect_rule_only "rule10-permission" 10

write_agent "rule10-targets"
write_claude_target "rule10-targets" 'tools: Read, Grep' \
  'targets: [claude]'
expect_rule_only "rule10-targets" 10

# ---- 规则 11: tools 写成 map / 列表形态 ----
write_agent "rule11-tools-map"
write_claude_target "rule11-tools-map" 'tools: {Read: true}'
expect_rule_only "rule11-tools-map" 11

write_agent "rule11-tools-list"
write_claude_target "rule11-tools-list" 'tools: [Read, Grep]'
expect_rule_only "rule11-tools-list" 11

# ---- 边界: targets 不含 claude -> 跳过 Claude 目标文件检查 ----
write_agent "skip-no-claude-target" 'targets: [pi]'
write_claude_target "skip-no-claude-target" 'tools: {Read: true}' \
  'hooks:'
run_cmd "$LINK" lint --repo "$repo" --agent "skip-no-claude-target"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout when targets excludes claude, got: [$OUT]"

# ---- 边界: targets 含 claude 但目标文件不存在 -> 跳过 ----
write_agent "skip-missing-target"
run_cmd "$LINK" lint --repo "$repo" --agent "skip-missing-target"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout when claude target missing, got: [$OUT]"

# ---- 边界: <HOME>/.claude 目录不存在 -> 跳过 ----
write_agent "skip-no-harness-dir"
write_claude_target "skip-no-harness-dir" 'tools: {Read: true}'
saved_home="$HOME"
export HOME="$TMP/home-nodir"
mkdir -p "$HOME"
run_cmd "$LINK" lint --repo "$repo" --agent "skip-no-harness-dir"
export HOME="$saved_home"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout when claude harness dir missing, got: [$OUT]"

# ---- 不早停: 全量 lint 报出所有坏目标文件 ----
run_cmd "$LINK" lint --repo "$repo"
assert_rc 1
assert_contains "$OUT" "lint violation: rule10-hooks: 10:"
assert_contains "$OUT" "lint violation: rule10-pretooluse: 10:"
assert_contains "$OUT" "lint violation: rule10-memory: 10:"
assert_contains "$OUT" "lint violation: rule10-permission: 10:"
assert_contains "$OUT" "lint violation: rule10-targets: 10:"
assert_contains "$OUT" "lint violation: rule11-tools-map: 11:"
assert_contains "$OUT" "lint violation: rule11-tools-list: 11:"
assert_not_contains "$OUT" "lint violation: legal-claude-target:"
assert_not_contains "$OUT" "lint violation: code-reviewer:"
