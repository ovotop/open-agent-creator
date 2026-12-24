#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
write_good_memory "$dir"
{
  printf '# 索引\n'
  for i in $(seq 1 205); do printf '行 %s\n' "$i"; done
} > "$dir/MEMORY.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "3:"
write_good_memory "$dir"
{
  printf '# 索引\n'
  for i in $(seq 1 150); do printf '%0120d\n' "$i"; done
} > "$dir/MEMORY.md"
[ "$(wc -c < "$dir/MEMORY.md")" -gt 16384 ] || fail "fixture should exceed 16KB"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "3:"
