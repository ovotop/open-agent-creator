#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo" "targets: [pi, vim]"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 2
# empty list
sed -i 's/^targets: .*/targets: []/' "$repo/agents/code-reviewer.md"
run_cmd "$LINK" render --repo "$repo"
assert_rc 2
run_cmd "$LINK" --check --repo "$repo"
assert_rc 2
