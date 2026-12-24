#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
remote="$TMP/remote.git"
make_remote_repo "$remote"
write_good_memory "$remote"
git_commit "$remote" "initial memory"
run_cmd "$MEM" init --scope user --agent alpha --remote "$remote"
assert_rc 0
printf '# 远端新增\n\n内容\n' > "$remote/notes/remote.md"
git_commit "$remote" "remote note"
dir="$HOME/.pi/agent/agent-memory/alpha"
before=$(head_count "$dir")
printf '补充记录：参考 notes/example.md。\n' >> "$dir/MEMORY.md"
run_cmd "$MEM" sync --scope user --agent alpha --message "整理部署步骤"
assert_rc 0
after=$(head_count "$dir")
[ "$after" = "$((before + 2))" ] || fail "expected pull commit + mem commit ($before -> $after)"
assert_file "$dir/notes/remote.md"
assert_contains "$(git -C "$dir" log --pretty=%s)" "remote note"
msg=$(git -C "$dir" log -1 --pretty=%s)
[ "$msg" = "mem(alpha): 整理部署步骤" ] || fail "unexpected commit message: $msg"
local_commits=$(git -C "$dir" rev-list --count origin/main..HEAD)
[ "$local_commits" = "1" ] || fail "expected exactly one local commit, got $local_commits"
assert_contains "$OUT" "push origin"
assert_contains "$OUT" "alpha"
