#!/usr/bin/env bash
# Scenario ac5 (SC5): OpenCode 目标文件规则 6/7/8/9 违规
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

repo="$TMP/repo"

write_agent() {
  local name="$1" targets="${2:-targets: [opencode]}"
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

# write_opencode_target <stem> <frontmatter lines...>
write_opencode_target() {
  local name="$1"; shift
  mkdir -p "$HOME/.config/opencode/agent"
  {
    printf '%s\n' '---'
    printf '%s\n' "$@"
    printf '%s\n' '---'
    printf '%s\n' ''
    printf '%s\n' '# opencode target body'
  } > "$HOME/.config/opencode/agent/$name.md"
}

write_legal_opencode_target() {
  local name="$1"
  write_opencode_target "$name" \
    "name: $name" \
    'description: 评审改动的 agent' \
    'mode: subagent' \
    'tools: {read: true, grep: true}' \
    'model: anthropic/claude-sonnet-4-5'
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

# ---- AND: render 落盘的合规 OpenCode 目标文件通过 ----
make_agent_repo "$repo"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_file "$HOME/.config/opencode/agent/code-reviewer.md"
run_cmd "$LINK" lint --repo "$repo" --agent "code-reviewer"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for rendered opencode target, got: [$OUT]"

# ---- AND: 手写合规 OpenCode 目标文件通过 ----
write_agent "legal-opencode-target"
write_legal_opencode_target "legal-opencode-target"
run_cmd "$LINK" lint --repo "$repo" --agent "legal-opencode-target"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for legal opencode target, got: [$OUT]"

# ---- AND: 合法 bool map: {read: false} 通过 ----
write_agent "legal-bool-false"
write_opencode_target "legal-bool-false" \
  'name: legal-bool-false' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: {read: false}'
run_cmd "$LINK" lint --repo "$repo" --agent "legal-bool-false"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for tools {read: false}, got: [$OUT]"

# ---- AND: 合法空 map tools: {} 通过 ----
write_agent "legal-empty-map"
write_opencode_target "legal-empty-map" \
  'name: legal-empty-map' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: {}'
run_cmd "$LINK" lint --repo "$repo" --agent "legal-empty-map"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for tools {}, got: [$OUT]"

# ---- 规则 6: tools 写成 CSV 或其它非 map 形态 ----
write_agent "rule6-csv"
write_opencode_target "rule6-csv" \
  'name: rule6-csv' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: read, grep'
expect_rule_only "rule6-csv" 6

write_agent "rule6-single"
write_opencode_target "rule6-single" \
  'name: rule6-single' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: read'
expect_rule_only "rule6-single" 6

write_agent "rule6-list"
write_opencode_target "rule6-list" \
  'name: rule6-list' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: [read, grep]'
expect_rule_only "rule6-list" 6

write_agent "rule6-bad-bool"
write_opencode_target "rule6-bad-bool" \
  'name: rule6-bad-bool' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: {read: yes}'
expect_rule_only "rule6-bad-bool" 6

# ---- 规则 7: 白名单外 key 逐 key 单独夹具 ----
write_agent "rule7-targets"
write_opencode_target "rule7-targets" \
  'name: rule7-targets' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: {read: true}' \
  'targets: [opencode]'
expect_rule_only "rule7-targets" 7

write_agent "rule7-memory"
write_opencode_target "rule7-memory" \
  'name: rule7-memory' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: {read: true}' \
  'memory: {scope: project, path: rule7-memory}'
expect_rule_only "rule7-memory" 7

write_agent "rule7-permission"
write_opencode_target "rule7-permission" \
  'name: rule7-permission' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: {read: true}' \
  'permission: bash'
expect_rule_only "rule7-permission" 7

# ---- 规则 8: mode 缺失或 != subagent ----
write_agent "rule8-missing"
write_opencode_target "rule8-missing" \
  'name: rule8-missing' \
  'description: 评审改动的 agent' \
  'tools: {read: true}'
expect_rule_only "rule8-missing" 8

write_agent "rule8-primary"
write_opencode_target "rule8-primary" \
  'name: rule8-primary' \
  'description: 评审改动的 agent' \
  'mode: primary' \
  'tools: {read: true}'
expect_rule_only "rule8-primary" 8

# ---- 规则 9: name 缺失或 != 目标文件名 stem ----
write_agent "rule9-missing"
write_opencode_target "rule9-missing" \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: {read: true}'
expect_rule_only "rule9-missing" 9

write_agent "rule9-wrong"
write_opencode_target "rule9-wrong" \
  'name: wrong' \
  'description: 评审改动的 agent' \
  'mode: subagent' \
  'tools: {read: true}'
expect_rule_only "rule9-wrong" 9

# ---- 边界: targets 不含 opencode -> 跳过 OpenCode 目标文件检查 ----
write_agent "skip-no-opencode-target" 'targets: [claude]'
write_opencode_target "skip-no-opencode-target" \
  'name: wrong' \
  'mode: primary' \
  'tools: read, grep' \
  'targets: [opencode]'
run_cmd "$LINK" lint --repo "$repo" --agent "skip-no-opencode-target"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout when targets excludes opencode, got: [$OUT]"

# ---- 边界: targets 含 opencode 但目标文件不存在 -> 跳过 ----
write_agent "skip-missing-target"
run_cmd "$LINK" lint --repo "$repo" --agent "skip-missing-target"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout when opencode target missing, got: [$OUT]"

# ---- 边界: <HOME>/.config/opencode 目录不存在 -> 跳过 ----
write_agent "skip-no-harness-dir"
write_opencode_target "skip-no-harness-dir" \
  'name: wrong' \
  'tools: read, grep'
saved_home="$HOME"
export HOME="$TMP/home-nodir"
mkdir -p "$HOME"
run_cmd "$LINK" lint --repo "$repo" --agent "skip-no-harness-dir"
export HOME="$saved_home"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout when opencode harness dir missing, got: [$OUT]"

# ---- 不早停: 全量 lint 报出所有坏目标文件 ----
run_cmd "$LINK" lint --repo "$repo"
assert_rc 1
assert_contains "$OUT" "lint violation: rule6-csv: 6:"
assert_contains "$OUT" "lint violation: rule6-single: 6:"
assert_contains "$OUT" "lint violation: rule6-list: 6:"
assert_contains "$OUT" "lint violation: rule6-bad-bool: 6:"
assert_contains "$OUT" "lint violation: rule7-targets: 7:"
assert_contains "$OUT" "lint violation: rule7-memory: 7:"
assert_contains "$OUT" "lint violation: rule7-permission: 7:"
assert_contains "$OUT" "lint violation: rule8-missing: 8:"
assert_contains "$OUT" "lint violation: rule8-primary: 8:"
assert_contains "$OUT" "lint violation: rule9-missing: 9:"
assert_contains "$OUT" "lint violation: rule9-wrong: 9:"
assert_not_contains "$OUT" "lint violation: legal-opencode-target:"
assert_not_contains "$OUT" "lint violation: legal-bool-false:"
assert_not_contains "$OUT" "lint violation: legal-empty-map:"
assert_not_contains "$OUT" "lint violation: code-reviewer:"
assert_not_contains "$OUT" "lint violation: skip-no-opencode-target:"
assert_not_contains "$OUT" "lint violation: skip-missing-target:"
