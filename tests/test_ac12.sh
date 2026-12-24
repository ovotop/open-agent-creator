#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" sync --scope project --agent alpha
assert_rc 2
assert_contains "$ERR" "scope"
