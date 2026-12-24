#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
remote="$TMP/remote.git"
make_remote_repo "$remote"
write_good_memory "$remote"
git_commit "$remote" "initial memory"
run_cmd "$MEM" init --scope user --agent alpha --remote "$remote"
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
before=$(head_count "$dir")
origin_before=$(git -C "$dir" rev-parse origin/main)
# advance remote so any pull/fetch would be observable
printf '# 远端推进\n' > "$remote/notes/remote.md"
git_commit "$remote" "remote advance"
printf '补充记录：notes/example.md。\n' >> "$dir/MEMORY.md"
run_cmd "$MEM" sync --scope user --agent alpha
assert_rc 2
after=$(head_count "$dir")
[ "$after" = "$before" ] || fail "must not create commit without --message"
origin_after=$(git -C "$dir" rev-parse origin/main)
[ "$origin_after" = "$origin_before" ] || fail "must not pull/fetch before dirty check"
assert_no_file "$dir/notes/remote.md"
assert_contains "$ERR" "--message"
