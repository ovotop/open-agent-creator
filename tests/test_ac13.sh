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
printf 'local line\n' > "$dir/notes/example.md"
git_commit "$dir" "mem(alpha): local change"
printf 'remote line\n' > "$remote/notes/example.md"
git_commit "$remote" "remote conflicting change"
printf '补充：notes/example.md 未提交。\n' >> "$dir/MEMORY.md"
before=$(head_count "$dir")
run_cmd "$MEM" sync --scope user --agent alpha --message "合并"
assert_rc 2
after=$(head_count "$dir")
[ "$after" = "$before" ] || fail "must not commit on conflict"
assert_contains "$ERR" "conflict"
assert_contains "$ERR" "autostash"
sha=$(printf '%s\n' "$ERR" | grep -oE 'autostash [0-9a-f]{7,40}' | awk '{print $2}' | head -1)
[ -n "$sha" ] || fail "stderr did not report autostash location: $ERR"
git -C "$dir" cat-file -t "$sha" >/dev/null 2>&1 || fail "reported autostash object missing: $sha"
git -C "$dir" show "$sha:MEMORY.md" | grep -q "未提交" || fail "dirty MEMORY.md change not preserved in autostash"
if [ ! -e "$dir/.git/rebase-merge" ] && [ ! -e "$dir/.git/rebase-apply" ]; then
  git -C "$dir" status --porcelain | grep -Eq '^(UU|AA|DD|U|.U)' || fail "conflict scene not preserved"
fi
