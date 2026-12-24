#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
claude_dest="$HOME/.claude/agents/code-reviewer.md"
# content differs
printf 'drift\n' >> "$claude_dest"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "content differs"
assert_contains "$OUT" "+++"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
# missing file
rm -f "$claude_dest"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "missing file"
# extra file (agent targets exclude claude but stale claude file exists)
cat > "$repo/agents/solo.md" <<'AGENT'
---
name: solo
description: 只给 pi
tools: read
targets: [pi]
---

# solo
AGENT
git -C "$repo" add -A
git -C "$repo" -c user.name=test -c user.email=test@example.com commit -q -m "add solo"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
# remove claude file for code-reviewer again via render (render re-creates it), then check solo extra
printf 'stale\n' > "$HOME/.claude/agents/solo.md"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "extra file"
