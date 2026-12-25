#!/usr/bin/env bash
# Scenario ac3 (SC3): canonical 规则 4 违规
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

repo="$TMP/repo"

write_agent() {
  local name="$1"; shift
  mkdir -p "$repo/agents"
  {
    printf '%s\n' '---'
    printf '%s\n' "name: $name"
    printf '%s\n' 'description: 评审改动的 agent'
    printf '%s\n' 'tools: read, grep'
    printf '%s\n' "$@"
    printf '%s\n' '---'
    printf '%s\n' ''
    printf '%s\n' '# agent body'
  } > "$repo/agents/$name.md"
}

expect_rule4_only() {
  local agent="$1"
  run_cmd "$LINK" lint --repo "$repo" --agent "$agent"
  assert_rc 1
  assert_contains "$OUT" "lint violation: $agent: 4:"
  local other
  for other in 1 2 3 6 7 8 9 10 11 12; do
    assert_not_contains "$OUT" ": $other:"
  done
}

# ---- 规则 4: memory 缺 scope / 缺 path / scope != project ----
write_agent "rule4-missing-scope" \
  'memory: {path: rule4-missing-scope}'
expect_rule4_only "rule4-missing-scope"

write_agent "rule4-missing-path" \
  'memory: {scope: project}'
expect_rule4_only "rule4-missing-path"

write_agent "rule4-scope-user" \
  'memory: {scope: user, path: rule4-scope-user}'
expect_rule4_only "rule4-scope-user"

# ---- 规则 4: path 含 /、含 \、以 ~ 开头、为 .、为 ..、!= stem ----
write_agent "rule4-path-slash" \
  'memory: {scope: project, path: a/b}'
expect_rule4_only "rule4-path-slash"

write_agent "rule4-path-backslash" \
  'memory: {scope: project, path: a\b}'
expect_rule4_only "rule4-path-backslash"

write_agent "rule4-path-tilde" \
  'memory: {scope: project, path: ~rule4-path-tilde}'
expect_rule4_only "rule4-path-tilde"

write_agent "rule4-path-dot" \
  'memory: {scope: project, path: .}'
expect_rule4_only "rule4-path-dot"

write_agent "rule4-path-dotdot" \
  'memory: {scope: project, path: ..}'
expect_rule4_only "rule4-path-dotdot"

write_agent "rule4-path-mismatch" \
  'memory: {scope: project, path: other-agent}'
expect_rule4_only "rule4-path-mismatch"

# ---- AND: 合法 {scope: project, path: <stem>} 通过 ----
write_agent "rule4-legal" \
  'memory: {scope: project, path: rule4-legal}'
run_cmd "$LINK" lint --repo "$repo" --agent "rule4-legal"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for legal memory, got: [$OUT]"

# ---- AND: 含点 stem（a.b.md + path: a.b）通过 ----
mkdir -p "$repo/agents"
cat > "$repo/agents/a.b.md" <<'EOF'
---
name: a.b
description: 评审改动的 agent
tools: read, grep
memory: {scope: project, path: a.b}
---

# agent body
EOF
run_cmd "$LINK" lint --repo "$repo" --agent "a.b"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for dotted stem, got: [$OUT]"
