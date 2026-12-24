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
run_cmd "$MEM" sync --scope user --agent alpha
assert_rc 0
after=$(head_count "$dir")
[ "$after" = "$before" ] || fail "clean worktree must not create commit"
assert_contains "$OUT" "push origin"
