#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
mkdir -p "$TMP/proj"
cd "$TMP/proj"
git init -q -b main 2>/dev/null || git init -q
printf 'node_modules' > .gitignore   # deliberately no trailing newline
before=$(cat .gitignore)
run_cmd "$MEM" init --scope project --agent alpha
assert_rc 0
assert_file "$TMP/proj/.pi/agent-memory/alpha"
[ "$(cat .gitignore)" = "$before" ] || fail "project .gitignore was modified by default"
[ ! -e "$HOME/.claude" ] || fail "claude path should not be created"
[ ! -e "$HOME/.pi/agent/agent-memory/alpha" ] || fail "user memory path should not be created"
run_cmd "$MEM" init --scope project --agent beta --local
assert_rc 0
grep -Fqx '.pi/agent-memory/beta/' .gitignore || fail "expected standalone beta entry in .gitignore: [$(cat .gitignore)]"
grep -Fqx 'node_modules' .gitignore || fail "existing .gitignore line got glued: [$(cat .gitignore)]"
[ ! -e "$HOME/.claude" ] || fail "claude path should not be created"
