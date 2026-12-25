#!/usr/bin/env bash
# Scenario ac6 (SC6): 规则 12 与边界行为
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

repo="$TMP/repo"
mkdir -p "$repo/agents"

write_agent() {
  local name="$1" targets="${2:-targets: [pi]}" body="${3:-# agent body}"
  mkdir -p "$repo/agents"
  {
    printf '%s\n' '---'
    printf '%s\n' "name: $name"
    printf '%s\n' 'description: 评审改动的 agent'
    printf '%s\n' 'tools: read, grep'
    printf '%s\n' "$targets"
    printf '%s\n' '---'
    printf '%s\n' ''
    printf '%s\n' "$body"
  } > "$repo/agents/$name.md"
}

write_bad_claude_target() {
  local name="$1"
  mkdir -p "$HOME/.claude/agents"
  {
    printf '%s\n' '---'
    printf '%s\n' "name: $name"
    printf '%s\n' 'description: 评审改动的 agent'
    printf '%s\n' 'tools: Read, Grep'
    printf '%s\n' 'not a key value'
    printf '%s\n' '---'
    printf '%s\n' ''
    printf '%s\n' '# claude target body'
  } > "$HOME/.claude/agents/$name.md"
}

write_bad_opencode_target() {
  local name="$1"
  mkdir -p "$HOME/.config/opencode/agent"
  {
    printf '%s\n' '---'
    printf '%s\n' "name: $name"
    printf '%s\n' 'description: 评审改动的 agent'
    printf '%s\n' 'mode: subagent'
    printf '%s\n' 'tools: {read: true}'
    printf '%s\n' 'not a key value'
    printf '%s\n' '---'
    printf '%s\n' ''
    printf '%s\n' '# opencode target body'
  } > "$HOME/.config/opencode/agent/$name.md"
}

assert_line_count() {
  local text="$1" needle="$2" expected="$3" n
  n=$(printf '%s\n' "$text" | grep -cF -- "$needle" || true)
  [ "$n" = "$expected" ] || fail "expected $expected lines matching '$needle', got $n in: [$text]"
}

# ---- WHEN: canonical frontmatter 首行不是 --- ----
cat > "$repo/agents/rule12-no-open.md" <<'EOF'
name: rule12-no-open
description: 评审改动的 agent
tools: read, grep
---

# agent body
EOF
run_cmd "$LINK" lint --repo "$repo" --agent "rule12-no-open"
assert_rc 1
assert_contains "$OUT" "lint violation: rule12-no-open: 12:"

# ---- WHEN: canonical frontmatter 缺闭合 --- ----
cat > "$repo/agents/rule12-no-close.md" <<'EOF'
---
name: rule12-no-close
description: 评审改动的 agent
tools: read, grep

# agent body
EOF
run_cmd "$LINK" lint --repo "$repo" --agent "rule12-no-close"
assert_rc 1
assert_contains "$OUT" "lint violation: rule12-no-close: 12:"

# ---- WHEN: canonical frontmatter 围栏内出现非法行 ----
cat > "$repo/agents/rule12-badline.md" <<'EOF'
---
name: rule12-badline
description: 评审改动的 agent
tools: read, grep
not a key value
---

# agent body
EOF
run_cmd "$LINK" lint --repo "$repo" --agent "rule12-badline"
assert_rc 1
assert_contains "$OUT" "lint violation: rule12-badline: 12:"
assert_line_count "$OUT" "lint violation: rule12-badline: 12:" 1

# ---- AND: 空行与 # 注释行合法（含续行）-> 无违规 ----
cat > "$repo/agents/rule12-legal.md" <<'EOF'
---
# 这是注释行
name: rule12-legal

description: >
  评审改动的 agent
tools: read, grep
targets: [pi]
---

# agent body
EOF
run_cmd "$LINK" lint --repo "$repo" --agent "rule12-legal"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for legal frontmatter with comment/blank/continuation, got: [$OUT]"

# ---- AND: Claude 目标文件写坏 -> 规则 12 ----
write_agent "rule12-claude-target" 'targets: [claude]'
write_bad_claude_target "rule12-claude-target"
run_cmd "$LINK" lint --repo "$repo" --agent "rule12-claude-target"
assert_rc 1
assert_contains "$OUT" "lint violation: rule12-claude-target: 12:"

# ---- AND: OpenCode 目标文件写坏 -> 规则 12 ----
write_agent "rule12-opencode-target" 'targets: [opencode]'
write_bad_opencode_target "rule12-opencode-target"
run_cmd "$LINK" lint --repo "$repo" --agent "rule12-opencode-target"
assert_rc 1
assert_contains "$OUT" "lint violation: rule12-opencode-target: 12:"

# ---- AND: Claude 目标文件缺闭合 --- -> 规则 12 ----
write_agent "rule12-claude-noclose" 'targets: [claude]'
mkdir -p "$HOME/.claude/agents"
cat > "$HOME/.claude/agents/rule12-claude-noclose.md" <<'EOF'
---
name: rule12-claude-noclose
description: 评审改动的 agent
tools: Read, Grep

# claude target body
EOF
run_cmd "$LINK" lint --repo "$repo" --agent "rule12-claude-noclose"
assert_rc 1
assert_contains "$OUT" "lint violation: rule12-claude-noclose: 12:"
assert_line_count "$OUT" "lint violation: rule12-claude-noclose:" 1

# ---- AND: Claude 目标文件围栏内首行即缩进行（无前置 key）-> 规则 12 ----
write_agent "rule12-claude-indent" 'targets: [claude]'
mkdir -p "$HOME/.claude/agents"
cat > "$HOME/.claude/agents/rule12-claude-indent.md" <<'EOF'
---
  name: rule12-claude-indent
description: 评审改动的 agent
tools: read, grep
---

# claude target body
EOF
run_cmd "$LINK" lint --repo "$repo" --agent "rule12-claude-indent"
assert_rc 1
assert_contains "$OUT" "lint violation: rule12-claude-indent: 12:"
assert_contains "$OUT" "indented line without preceding key"
assert_line_count "$OUT" "lint violation: rule12-claude-indent:" 1

# ---- AND: OpenCode 目标文件首行不是 --- -> 规则 12（连带规则允许）----
write_agent "rule12-opencode-nofence" 'targets: [opencode]'
mkdir -p "$HOME/.config/opencode/agent"
{
  printf '%s\n' 'name: rule12-opencode-nofence'
  printf '%s\n' 'mode: subagent'
  printf '%s\n' ''
  printf '%s\n' '# opencode target body'
} > "$HOME/.config/opencode/agent/rule12-opencode-nofence.md"
run_cmd "$LINK" lint --repo "$repo" --agent "rule12-opencode-nofence"
assert_rc 1
assert_contains "$OUT" "lint violation: rule12-opencode-nofence: 12:"

# ---- AND: targets: [pi] 时不查 Claude/OpenCode 目标文件（即使写坏）----
write_agent "skip-targets-pi" 'targets: [pi]'
write_bad_claude_target "skip-targets-pi"
write_bad_opencode_target "skip-targets-pi"
run_cmd "$LINK" lint --repo "$repo" --agent "skip-targets-pi"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout when targets excludes claude/opencode, got: [$OUT]"

# ---- AND: targets 含该端但目标文件不存在 -> 跳过 ----
write_agent "skip-claude-missing" 'targets: [claude]'
write_agent "skip-opencode-missing" 'targets: [opencode]'
run_cmd "$LINK" lint --repo "$repo" --agent "skip-claude-missing"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout when claude target missing, got: [$OUT]"
run_cmd "$LINK" lint --repo "$repo" --agent "skip-opencode-missing"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout when opencode target missing, got: [$OUT]"

# ---- AND: targets: [pi] 时存在额外 Claude 文件也不报（额外文件归 --check）----
mkdir -p "$HOME/.claude/agents"
printf 'not a fence\nname: stray-extra\n' > "$HOME/.claude/agents/stray-extra.md"
write_agent "skip-extra-claude" 'targets: [pi]'
run_cmd "$LINK" lint --repo "$repo" --agent "skip-extra-claude"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty stdout for extra non-target file, got: [$OUT]"

# ---- AND: targets 取值非法 -> 退出 2 ----
write_agent "bad-targets-vim" 'targets: [pi, vim]'
run_cmd "$LINK" lint --repo "$repo" --agent "bad-targets-vim"
assert_rc 2
[ -z "$OUT" ] || fail "expected empty stdout for invalid targets value, got: [$OUT]"

write_agent "bad-targets-empty" 'targets: []'
run_cmd "$LINK" lint --repo "$repo" --agent "bad-targets-empty"
assert_rc 2
[ -z "$OUT" ] || fail "expected empty stdout for empty targets, got: [$OUT]"

# ---- AND: targets 非法先于规则检查（同时有规则 1 违规也只退 2 无 lint 输出）----
cat > "$repo/agents/bad-targets-before-rules.md" <<'EOF'
---
name: bad-targets-before-rules
targets: [pi, vim]
---
EOF
run_cmd "$LINK" lint --repo "$repo" --agent "bad-targets-before-rules"
assert_rc 2
[ -z "$OUT" ] || fail "expected no lint output when targets invalid, got: [$OUT]"

# ---- AND: 全量 lint 中某 agent targets 非法 -> 先退 2，不输出任何规则违规 ----
repo_bad="$TMP/repo-bad-targets"
mkdir -p "$repo_bad/agents"
cat > "$repo_bad/agents/aaa-rule12-bad.md" <<'EOF'
---
not a key value
---
EOF
cat > "$repo_bad/agents/zzz-bad-targets.md" <<'EOF'
---
name: zzz-bad-targets
description: 评审改动的 agent
targets: [pi, nope]
---
EOF
run_cmd "$LINK" lint --repo "$repo_bad"
assert_rc 2
[ -z "$OUT" ] || fail "expected no lint output when any agent targets invalid, got: [$OUT]"

# ---- AND: --repo 不存在 -> 退出 2 ----
run_cmd "$LINK" lint --repo "$TMP/no-such-repo"
assert_rc 2

# ---- AND: --agent 不存在 -> 退出 2 ----
run_cmd "$LINK" lint --repo "$repo" --agent "no-such-agent"
assert_rc 2

# ---- AND: 未知参数 -> 退出 2 ----
run_cmd "$LINK" lint --repo "$repo" --bogus
assert_rc 2

# ---- AND: 多 agent / 多条违规逐条输出且不早停 ----
multi="$TMP/repo-multi"
mkdir -p "$multi/agents"
cat > "$multi/agents/alpha.md" <<'EOF'
---
name: alpha
tools: read, grep
permission: bash
not a key value
---
EOF
cat > "$multi/agents/beta.md" <<'EOF'
---
name: beta
tools: read, grep
not a key value
---
EOF
run_cmd "$LINK" lint --repo "$multi"
assert_rc 1
assert_contains "$OUT" "lint violation: alpha: 1:"
assert_contains "$OUT" "lint violation: alpha: 3:"
assert_contains "$OUT" "lint violation: alpha: 12:"
assert_contains "$OUT" "lint violation: beta: 1:"
assert_contains "$OUT" "lint violation: beta: 12:"
assert_line_count "$OUT" "lint violation:" 5
