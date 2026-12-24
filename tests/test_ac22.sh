#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
# (1) MEMORY.md itself is a symlink
write_good_memory "$dir"
mv "$dir/MEMORY.md" "$dir/real.md"
ln -s real.md "$dir/MEMORY.md"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "8:"
assert_contains "$OUT" "symlink"
# (2) memory root/dir itself is a symlink
rm -rf "$dir"
mkdir -p "$TMP/realmem"
write_good_memory "$TMP/realmem"
ln -s "$TMP/realmem" "$dir"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "8:"
assert_contains "$OUT" "symlink"
rm -f "$dir"
write_good_memory "$dir"
# (3) path component symlink ($HOME/.pi)
rm -rf "$HOME/.pi"
mkdir -p "$TMP/realpi"
ln -s "$TMP/realpi" "$HOME/.pi"
mkdir -p "$HOME/.pi/agent/agent-memory/alpha"
write_good_memory "$HOME/.pi/agent/agent-memory/alpha"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 1
assert_contains "$OUT" "8:"
# (4) user domain does NOT run root-resolution sub-check
rm -f "$HOME/.pi"
mkdir -p "$HOME/.pi/agent/agent-memory/alpha" "$TMP/projA/.pi"
write_good_memory "$HOME/.pi/agent/agent-memory/alpha"
cd "$TMP/projA"
run_cmd "$MEM" lint --scope user --agent alpha
assert_rc 0
assert_not_contains "$OUT" "root pi would select"
# (5) project domain: resolved dir is not pi's selected root
mkdir -p "$TMP/projB/.pi/agent-memory/alpha"
write_good_memory "$TMP/projB/.pi/agent-memory/alpha"
run_cmd "$MEM" lint --scope project --agent alpha --project-root "$TMP/projB"
assert_rc 1
assert_contains "$OUT" "8:"
assert_contains "$OUT" "not the root pi would select"
# (6) project domain in linked worktree: mapped main-checkout root is accepted
mkdir -p "$TMP/main"
git -C "$TMP/main" init -q -b main 2>/dev/null || git -C "$TMP/main" init -q
printf 'x\n' > "$TMP/main/file.txt"
git_commit "$TMP/main" "init"
git -C "$TMP/main" worktree add -q "$TMP/wt" -b wtbranch
mkdir -p "$TMP/wt/.pi"
mkdir -p "$TMP/main/.pi/agent-memory/alpha"
write_good_memory "$TMP/main/.pi/agent-memory/alpha"
cd "$TMP/wt"
run_cmd "$MEM" lint --scope project --agent alpha
assert_rc 0
