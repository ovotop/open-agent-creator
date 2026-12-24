#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
pi_dest="$HOME/.pi/agent/agents/code-reviewer.md"
rm -f "$pi_dest"
ln -s "$TMP/does-not-exist.md" "$pi_dest"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "symlink"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -f "$pi_dest"
ln -s "$HOME/.claude/agents/code-reviewer.md" "$pi_dest"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "symlink"
