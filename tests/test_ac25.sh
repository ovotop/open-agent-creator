#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo"
make_harnesses
before_status=$(git -C "$repo" status --porcelain)
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
pi_dest="$HOME/.pi/agent/agents/code-reviewer.md"
claude_dest="$HOME/.claude/agents/code-reviewer.md"
oc_dest="$HOME/.config/opencode/agent/code-reviewer.md"
assert_symlink "$pi_dest"
[ "$pi_dest" -ef "$repo/agents/code-reviewer.md" ] || fail "pi symlink does not target canonical"
assert_file "$claude_dest"
assert_file "$oc_dest"
claude=$(cat "$claude_dest")
oc=$(cat "$oc_dest")
canonical=$(cat "$repo/agents/code-reviewer.md")
assert_contains "$claude" "tools: Read, Grep, Glob, Edit, Write, Bash"
assert_contains "$claude" "model: sonnet"
assert_not_contains "$claude" "memory:"
assert_not_contains "$claude" "targets:"
assert_contains "$oc" "mode: subagent"
assert_contains "$oc" "tools: {read: true, grep: true, glob: true, list: true, edit: true, write: true, bash: true}"
assert_contains "$oc" "model: anthropic/claude-sonnet-4-5"
assert_not_contains "$oc" "memory:"
assert_not_contains "$oc" "targets:"
assert_contains "$canonical" "memory:"
assert_contains "$(cat "$pi_dest")" "memory:"
[ ! -d "$repo/dist" ] || fail "must not create dist/"
after_status=$(git -C "$repo" status --porcelain)
[ "$after_status" = "$before_status" ] || fail "git working tree changed: [$before_status] -> [$after_status]"
git -C "$repo" diff --cached --quiet || fail "git index changed"
# default --repo is current directory
cd "$repo"
run_cmd "$LINK" render
assert_rc 0
assert_symlink "$pi_dest"
