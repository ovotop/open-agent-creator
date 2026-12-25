#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env
repo="$TMP/repo"
make_agent_repo "$repo"
make_harnesses
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_file "$HOME/.pi/agent/agents/code-reviewer.md"
assert_file "$HOME/.claude/agents/code-reviewer.md"
assert_file "$HOME/.config/opencode/agent/code-reviewer.md"

# THEN: 合规源与合规目标零违规 -> 退出 0 且 stdout 无输出
run_cmd "$LINK" lint --repo "$repo"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout, got: [$OUT]"

# AND: --repo 缺省当前目录
# 往 cwd 的 agents/ 写入一个违规 canonical（缺 description），不带 --repo 时应被扫到，
# 以此证明默认目录就是当前目录。
cd "$repo" || exit 1
cat > "$repo/agents/bad.md" <<'EOF'
---
name: bad
tools: read, grep
---

# bad agent body
EOF
run_cmd "$LINK" lint
assert_rc 1
assert_contains "$OUT" "lint violation: bad: 1:"
