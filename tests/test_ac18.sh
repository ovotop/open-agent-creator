#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
write_good_memory "$dir"
rm -f "$dir/.gitignore"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "4:"
printf 'scratch.md\n' > "$dir/.gitignore"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "4:"
printf 'scratch.md\nlocal/\n' > "$dir/.gitignore"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 0
