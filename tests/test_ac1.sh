#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
run_cmd "$MEM" init --scope user --agent alpha
assert_rc 0
dir="$HOME/.pi/agent/agent-memory/alpha"
assert_file "$dir"
git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || fail "not a git work tree"
remote=$(git -C "$dir" remote 2>/dev/null || true)
[ -z "$remote" ] || fail "expected no remote, got: $remote"
assert_contains "$OUT" "local-only"
