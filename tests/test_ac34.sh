#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
run_cmd "$LINK" --check --repo "$repo" --report
assert_rc 0
assert_contains "$OUT" "time_ms="
assert_contains "$OUT" "token_estimate="
assert_contains "$OUT" "估算值"
token=$(printf '%s\n' "$OUT" | grep -o 'token_estimate=[0-9]*' | head -1 | cut -d= -f2)
claude_bytes=$(wc -c < "$HOME/.claude/agents/code-reviewer.md" | tr -d ' ')
expected=$((claude_bytes / 4))
[ "$token" = "$expected" ] || fail "token estimate $token != floor($claude_bytes/4)=$expected"
assert_not_contains "$OUT" "考虑改为提交生成物"
