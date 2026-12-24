#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
write_good_memory "$dir"
printf -- '- [缺失条目](notes/missing.md) — 摘要\n' >> "$dir/MEMORY.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "7:"
printf '# 补齐\n\n内容\n' > "$dir/notes/missing.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 0
