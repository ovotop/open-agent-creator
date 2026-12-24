#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
run_cmd "$LINK" --check --repo "$repo"
assert_rc 0
[ -z "$OUT" ] || fail "check should be silent when consistent, got: [$OUT]"
