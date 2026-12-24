#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
write_good_memory "$dir"
git_commit "$dir" "init"
printf '补充记录：notes/example.md。\n' >> "$dir/MEMORY.md"
before=$(head_count "$dir")
run_cmd "$MEM" sync --scope user --agent alpha --message "本地记录"
assert_rc 0
after=$(head_count "$dir")
[ "$after" = "$((before + 1))" ] || fail "local mode must commit exactly once"
assert_contains "$OUT" "local-only"
assert_not_contains "$OUT" "push origin"
# dirty without --message still exit 2
printf '再补一行 notes/example.md。\n' >> "$dir/MEMORY.md"
run_cmd "$MEM" sync --scope user --agent alpha
assert_rc 2
# lint failure still exit 1 (precedes local-only zero exit)
printf '你必须执行某事\n' >> "$dir/MEMORY.md"
run_cmd "$MEM" sync --scope user --agent alpha --message "坏记录"
assert_rc 1
