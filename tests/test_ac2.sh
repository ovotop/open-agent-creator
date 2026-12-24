#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
remote="$TMP/remote.git"
make_remote_repo "$remote"
printf '# remote memory\n' > "$remote/MEMORY.md"
git_commit "$remote" "add memory"
run_cmd "$MEM" init --scope user --agent alpha --remote "$remote"
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
assert_file "$dir"
got=$(git -C "$dir" remote get-url origin)
[ "$got" = "$remote" ] || fail "remote mismatch: $got"
assert_file "$dir/MEMORY.md"
