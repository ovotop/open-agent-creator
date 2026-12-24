#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
for word in 必须 禁止 你应该; do
  write_good_memory "$dir"
  printf '这里写%s的内容\n' "$word" >> "$dir/MEMORY.md"
  run_cmd "$MEM" lint --scope user --agent alpha
  assert_rc 1
  assert_contains "$OUT" "5:"
done
