#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
write_good_memory "$HOME/.pi/agent/agent-memory/alpha"
# project domain missing -> exit 2
run_cmd "$MEM" lint --scope both --agent alpha
assert_rc 2
mkdir -p "$TMP/proj/.pi"
cd "$TMP/proj"
git init -q -b main 2>/dev/null || git init -q
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
write_good_memory "$TMP/proj/.pi/agent-memory/alpha"
run_cmd "$MEM" lint --scope both --agent alpha
assert_rc 0
rm -rf "$TMP/proj/.pi/agent-memory/alpha"
run_cmd "$MEM" lint --scope both --agent alpha
assert_rc 2
