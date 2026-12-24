#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo"
mkdir -p "$HOME/.claude/agents"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_contains "$OUT" "skipped"
assert_contains "$OUT" "harness dir not found"
assert_contains "$OUT" "harness dir not found"
assert_contains "$OUT" "skipped pi"
assert_file "$HOME/.claude/agents/code-reviewer.md"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 0
assert_contains "$OUT" "skipped"
assert_contains "$OUT" "harness dir not found"
