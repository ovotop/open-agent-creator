#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
write_good_memory "$dir"
printf 'draft content\n' > "$dir/scratch.md"
before_mem=$(cat "$dir/MEMORY.md")
remote="$TMP/remote.git"
make_remote_repo "$remote"
printf '# remote\n' > "$remote/README.md"
git_commit "$remote" "remote init"
run_cmd "$MEM" init --scope user --agent alpha --remote "$remote"
assert_rc 0
got=$(git -C "$dir" remote get-url origin)
[ "$got" = "$remote" ] || fail "remote not set: $got"
git -C "$dir" rev-parse -q --verify origin/main >/dev/null 2>&1 || fail "fetch not performed (no origin/main ref)"
assert_file "$dir/MEMORY.md"
[ "$(cat "$dir/MEMORY.md")" = "$before_mem" ] || fail "MEMORY.md overwritten"
assert_file "$dir/notes/example.md"
assert_file "$dir/scratch.md"
