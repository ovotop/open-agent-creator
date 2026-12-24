#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo" "targets: [pi]"
mkdir -p "$repo/agents"
cat > "$repo/agents/other.md" <<'AGENT'
---
name: other
description: 另一个 agent
tools: read, bash
model: claude-opus-4-1
memory: {scope: project, path: other}
targets: [pi, claude, opencode]
---

# other
AGENT
git -C "$repo" add -A
git -C "$repo" -c user.name=test -c user.email=test@example.com commit -q -m "add other"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_symlink "$HOME/.pi/agent/agents/code-reviewer.md"
assert_no_file "$HOME/.claude/agents/code-reviewer.md"
assert_no_file "$HOME/.config/opencode/agent/code-reviewer.md"
assert_file "$HOME/.config/opencode/agent/other.md"
oc=$(cat "$HOME/.config/opencode/agent/other.md")
assert_not_contains "$oc" "targets:"
assert_not_contains "$oc" "memory:"
assert_not_contains "$(cat "$HOME/.claude/agents/other.md")" "memory:"
