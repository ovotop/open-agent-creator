#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
write_good_memory "$dir"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 0
mkdir -p "$TMP/proj/.pi"
cd "$TMP/proj"
git init -q -b main 2>/dev/null || git init -q
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
write_good_memory "$TMP/proj/.pi/agent-memory/alpha"
run_cmd "$MEM" lint --scope project --agent alpha
assert_rc 0
