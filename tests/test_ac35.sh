#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
big=$(python3 -c 'print("x" * 2200)')
make_agent_repo "$repo" "targets: [pi, claude, opencode]" "$big"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
run_cmd "$LINK" --check --repo "$repo" --report
assert_rc 0
assert_contains "$OUT" "考虑改为提交生成物"
assert_contains "$OUT" "time_ms="
token=$(printf '%s\n' "$OUT" | grep -o 'token_estimate=[0-9]*' | head -1 | cut -d= -f2)
[ "$token" -ge 500 ] || fail "fixture should produce >=500 tokens, got $token"
