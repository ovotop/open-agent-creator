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
# dirty local edit to same line that a remote commit will change (rebase succeeds, autostash apply conflicts)
printf 'dirty local content\n' > "$dir/notes/example.md"
printf '远程改写 notes/example.md 内容。\n' > "$remote/notes/example.md"
git_commit "$remote" "remote change"
before=$(head_count "$dir")
run_cmd "$MEM" sync --scope user --agent alpha --message "尝试合并"
assert_rc 2
if git -C "$dir" log --all --pretty=%s | grep -q "尝试合并"; then
  fail "must not commit on autostash conflict"
fi
git -C "$dir" status --porcelain | grep -q '^UU' || fail "conflict markers expected in worktree"
assert_contains "$ERR" "conflict"
assert_contains "$ERR" "stash"
