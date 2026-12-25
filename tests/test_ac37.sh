#!/usr/bin/env bash
# Scenario ac2 (SC2): canonical 规则 1/2/3 违规
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

repo="$TMP/repo"

write_agent() {
  local name="$1"; shift
  mkdir -p "$repo/agents"
  {
    printf '%s\n' '---'
    printf '%s\n' "name: $name"
    printf '%s\n' "$@"
    printf '%s\n' '---'
    printf '%s\n' ''
    printf '%s\n' '# agent body'
  } > "$repo/agents/$name.md"
}

expect_single_violation() {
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

# ---- 规则 1: description 缺失 / 为空 ----
write_agent "rule1-missing-desc" \
  'tools: read, grep' \
  'model: claude-sonnet-4-5'
expect_single_violation "rule1-missing-desc" 1

write_agent "rule1-empty-desc" \
  'description:' \
  'tools: read, grep'
expect_single_violation "rule1-empty-desc" 1

# ---- 规则 2: tools 为 map / 列表 / 含大写 / 含 inherit ----
write_agent "rule2-tools-map" \
  'description: 评审改动的 agent' \
  'tools: {read: true, grep: true}'
expect_single_violation "rule2-tools-map" 2

write_agent "rule2-tools-list" \
  'description: 评审改动的 agent' \
  'tools: [read, grep]'
expect_single_violation "rule2-tools-list" 2

write_agent "rule2-tools-upper" \
  'description: 评审改动的 agent' \
  'tools: Read, Grep'
expect_single_violation "rule2-tools-upper" 2

write_agent "rule2-tools-inherit" \
  'description: 评审改动的 agent' \
  'tools: read, inherit'
expect_single_violation "rule2-tools-inherit" 2

# AND: tools 含独立词 inherit 才违规，inherited 不算
write_agent "legal-tools-inherited" \
  'description: 评审改动的 agent' \
  'tools: inherited'
run_cmd "$LINK" lint --repo "$repo" --agent "legal-tools-inherited"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for tools: inherited, got: [$OUT]"

# AND: tools 空值不判违规
write_agent "legal-tools-empty" \
  'description: 评审改动的 agent' \
  'tools:'
run_cmd "$LINK" lint --repo "$repo" --agent "legal-tools-empty"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for empty tools, got: [$OUT]"

# ---- 规则 3: permission 含独立词 bash，大小写不敏感 ----
write_agent "rule3-perm-scalar" \
  'description: 评审改动的 agent' \
  'tools: read, grep' \
  'permission: bash'
expect_single_violation "rule3-perm-scalar" 3

write_agent "rule3-perm-upper" \
  'description: 评审改动的 agent' \
  'tools: read, grep' \
  'permission: Bash'
expect_single_violation "rule3-perm-upper" 3

write_agent "rule3-perm-list" \
  'description: 评审改动的 agent' \
  'tools: read, grep' \
  'permission: [read, bash]'
expect_single_violation "rule3-perm-list" 3

write_agent "rule3-perm-map" \
  'description: 评审改动的 agent' \
  'tools: read, grep' \
  'permission: {bash: deny}'
expect_single_violation "rule3-perm-map" 3

# AND: 规则 3 只匹配独立词 bash，bashful / mybash 合法
write_agent "legal-perm-bashful" \
  'description: 评审改动的 agent' \
  'tools: read, grep' \
  'permission: bashful'
run_cmd "$LINK" lint --repo "$repo" --agent "legal-perm-bashful"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for permission: bashful, got: [$OUT]"

write_agent "legal-perm-mybash" \
  'description: 评审改动的 agent' \
  'tools: read, grep' \
  'permission: mybash'
run_cmd "$LINK" lint --repo "$repo" --agent "legal-perm-mybash"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for permission: mybash, got: [$OUT]"
