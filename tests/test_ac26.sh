#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo"
make_harnesses
run_cmd "$LINK" render --repo "$repo" --harness pi
assert_rc 0
assert_symlink "$HOME/.pi/agent/agents/code-reviewer.md"
assert_no_file "$HOME/.claude/agents/code-reviewer.md"
assert_no_file "$HOME/.config/opencode/agent/code-reviewer.md"
run_cmd "$LINK" render --repo "$repo" --harness vim
assert_rc 2
