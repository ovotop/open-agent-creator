#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
printf 'keep me\n' > "$dir/MEMORY.md"
# reentry without --remote reports current form (local-only)
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
assert_contains "$OUT" "local-only"
remote="$TMP/remote.git"
make_remote_repo "$remote"
printf '# r1\n' > "$remote/README.md"
git_commit "$remote" "r1"
run_cmd "$MEM" init --scope user --agent alpha --remote "$remote"
assert_rc 0
[ "$(git -C "$dir" remote get-url origin)" = "$remote" ] || fail "origin not set"
[ "$(git -C "$dir" rev-parse origin/main)" = "$(git -C "$remote" rev-parse HEAD)" ] || fail "fetch did not update origin/main to remote tip"
# repeat with same origin is idempotent
snapshot_before=$(find "$dir" -path "$dir/.git" -prune -o -print | sort)
run_cmd "$MEM" init --scope user --agent alpha --remote "$remote"
assert_rc 0
assert_contains "$OUT" "sync mode"
[ "$(git -C "$dir" remote get-url origin)" = "$remote" ] || fail "origin changed on same-remote reentry"
[ ! -e "$dir/README.md" ] || fail "same-remote reentry must not pull remote files into worktree"
snapshot_after=$(find "$dir" -path "$dir/.git" -prune -o -print | sort)
[ "$snapshot_before" = "$snapshot_after" ] || fail "same-remote reentry changed worktree files"
# reentry without --remote reports sync mode
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
assert_contains "$OUT" "sync mode"
# a different valid remote is set + fetched
remote2="$TMP/remote2.git"
make_remote_repo "$remote2"
printf '# r2\n' > "$remote2/README.md"
git_commit "$remote2" "r2"
run_cmd "$MEM" init --scope user --agent alpha --remote "$remote2"
assert_rc 0
[ "$(git -C "$dir" remote get-url origin)" = "$remote2" ] || fail "origin not updated to remote2"
[ "$(git -C "$dir" rev-parse origin/main)" = "$(git -C "$remote2" rev-parse HEAD)" ] || fail "fetch not performed for remote2"
[ "$(cat "$dir/MEMORY.md")" = "keep me" ] || fail "content changed on reentry"
# fetch failure exits 2, keeps local content, and a later good fetch still works
run_cmd "$MEM" init --scope user --agent alpha --remote "$TMP/nonexistent-remote"
assert_rc 2
[ "$(cat "$dir/MEMORY.md")" = "keep me" ] || fail "content lost on fetch failure"
run_cmd "$MEM" init --scope user --agent alpha --remote "$remote2"
assert_rc 0
[ "$(git -C "$dir" remote get-url origin)" = "$remote2" ] || fail "origin not restored to remote2"
# project reentry is idempotent and reports its form
mkdir -p "$TMP/proj/.pi"
cd "$TMP/proj"
git init -q -b main 2>/dev/null || git init -q
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
assert_contains "$OUT" "project scope"
