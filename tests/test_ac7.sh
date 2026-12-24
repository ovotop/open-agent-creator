#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
mkdir -p "$TMP/proj"
git -C "$TMP/proj" init -q -b main 2>/dev/null || git -C "$TMP/proj" init -q
run_cmd "$MEM" init --scope project --agent alpha --remote "$TMP/remote.git"
assert_rc 2
run_cmd "$MEM" init --scope user --agent alpha --local
assert_rc 2
run_cmd "$MEM" init --scope user --agent alpha --project-root "$TMP/proj"
assert_rc 2
