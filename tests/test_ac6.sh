#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
# (a) home boundary: home is not a candidate, and search must not cross above home
mkdir -p "$TMP/.pi" "$HOME/.agents" "$HOME/workspace/nested"
cd "$HOME/workspace/nested"
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 2
rm -rf "$TMP/.pi"
# (b) discriminating config-dir search: git root at proj, .pi only at proj/sub, cwd deep
mkdir -p "$TMP/proj/sub/deep"
git -C "$TMP/proj" init -q -b main 2>/dev/null || git -C "$TMP/proj" init -q
mkdir -p "$TMP/proj/sub/.pi"
cd "$TMP/proj/sub/deep"
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
assert_file "$TMP/proj/sub/.pi/agent-memory/alpha"
assert_no_file "$TMP/proj/.pi/agent-memory/alpha"
# (c) git-root fallback when no config dir marker exists
mkdir -p "$TMP/g/x"
git -C "$TMP/g" init -q -b main 2>/dev/null || git -C "$TMP/g" init -q
cd "$TMP/g/x"
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
assert_file "$TMP/g/.pi/agent-memory/alpha"
# (d) linked worktree maps back to main checkout
mkdir -p "$TMP/main"
git -C "$TMP/main" init -q -b main 2>/dev/null || git -C "$TMP/main" init -q
printf 'x\n' > "$TMP/main/file.txt"
git_commit "$TMP/main" "init"
git -C "$TMP/main" worktree add -q "$TMP/wt" -b wtbranch
mkdir -p "$TMP/wt/.pi"
cd "$TMP/wt"
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
assert_file "$TMP/main/.pi/agent-memory/alpha"
assert_no_file "$TMP/wt/.pi/agent-memory/alpha"
# (e) linked worktree with .pi in a strict subdirectory maps the relative path too
mkdir -p "$TMP/main2"
git -C "$TMP/main2" init -q -b main 2>/dev/null || git -C "$TMP/main2" init -q
printf 'y\n' > "$TMP/main2/file.txt"
git_commit "$TMP/main2" "init"
git -C "$TMP/main2" worktree add -q "$TMP/wt2" -b wt2branch
mkdir -p "$TMP/wt2/sub/.pi"
cd "$TMP/wt2/sub"
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
assert_file "$TMP/main2/sub/.pi/agent-memory/alpha"
assert_no_file "$TMP/main2/.pi/agent-memory/alpha"
assert_no_file "$TMP/wt2/sub/.pi/agent-memory/alpha"
# (f) .agents is a valid positive marker too
mkdir -p "$TMP/ag/repo/.agents"
git -C "$TMP/ag" init -q -b main 2>/dev/null || git -C "$TMP/ag" init -q
cd "$TMP/ag/repo"
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
assert_file "$TMP/ag/repo/.pi/agent-memory/alpha"
assert_no_file "$TMP/ag/.pi/agent-memory/alpha"
# (g) nearest marker wins when markers are nested
mkdir -p "$TMP/n/proj/.pi" "$TMP/n/proj/sub/.pi" "$TMP/n/proj/sub/deep"
cd "$TMP/n/proj/sub/deep"
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
assert_file "$TMP/n/proj/sub/.pi/agent-memory/alpha"
assert_no_file "$TMP/n/proj/.pi/agent-memory/alpha"
