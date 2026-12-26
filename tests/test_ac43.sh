#!/usr/bin/env bash
# Scenario ac2 (SC2): Claude 适配器渲染与幂等合并
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

EXPECTED_CMD='bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook'
EXPECTED_CMD_JSON='bash \"$HOME/.config/open-agent-creator/memory-inject.sh\" --format claude-hook'
RESOLVER="$HOME/.config/open-agent-creator/memory-inject.sh"
SETTINGS="$HOME/.claude/settings.json"

reset_home() {
  rm -rf "$HOME"
  mkdir -p "$HOME"
  make_harnesses
}

# check_settings <mode>: python assertion helper for settings.json shape.
check_settings() {
  python3 - "$SETTINGS" "$EXPECTED_CMD" "$1" <<'PY'
import json
import sys

path, cmd, mode = sys.argv[1], sys.argv[2], sys.argv[3]
with open(path, encoding="utf-8") as fh:
    data = json.load(fh)
canon = {"matcher": ".*", "hooks": [{"type": "command", "command": cmd}]}
entries = data["hooks"]["SubagentStart"]
managed = [
    h
    for e in entries
    if isinstance(e, dict)
    for h in (e.get("hooks") if isinstance(e.get("hooks"), list) else [])
    if isinstance(h, dict) and h.get("command") == cmd
]
if mode == "canonical-only":
    assert entries == [canon], entries
elif mode == "single-managed":
    assert len(managed) == 1, managed
    assert entries[-1] == canon, entries
elif mode == "merge":
    assert data["theme"] == "dark", data
    assert data["permissions"] == {"allow": ["Bash(ls)"]}, data
    assert data["other"] is True, data
    assert data["hooks"]["PreToolUse"] == [
        {"matcher": "Bash", "hooks": [{"type": "command", "command": "echo pre"}]}
    ], data["hooks"]["PreToolUse"]
    assert len(entries) == 3, entries
    assert entries[0] == {
        "matcher": "custom",
        "hooks": [{"type": "command", "command": "echo user"}],
    }, entries[0]
    assert entries[1] == {
        "matcher": ".*",
        "hooks": [{"type": "command", "command": "echo keep-me"}],
    }, entries[1]
    assert entries[2] == canon, entries[2]
    assert len(managed) == 1, managed
elif mode == "theme-only":
    assert data["theme"] == "dark", data
    assert list(data.keys()) == ["theme", "hooks"], list(data.keys())
    assert entries == [canon], entries
else:
    raise SystemExit("unknown mode: %s" % mode)
PY
}

assert_resolver() {
  assert_file "$RESOLVER"
  [ -x "$RESOLVER" ] || fail "resolver copy must be executable: $RESOLVER"
  cmp -s "$RESOLVER" "$INJECT" || fail "resolver copy content must equal repo memory-inject.sh"
}

# ============================================================================
# WHEN: 存在 claude 目标 agent 时执行 link.sh render
# THEN: 写入可执行解析器副本；settings.json 缺失则创建并写入恰好一条规范条目
# ============================================================================
reset_home
repo="$TMP/repo-claude"
make_agent_repo "$repo" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_resolver
assert_file "$SETTINGS"
check_settings canonical-only || fail "fresh settings.json must contain exactly one canonical SubagentStart entry"
assert_contains "$OUT" "rendered claude ->"

# ---- AND: 渲染出的 Claude target 文件 frontmatter 不新增 memory/hooks 字段（lint 规则 10 不变）----
claude_dest="$HOME/.claude/agents/code-reviewer.md"
assert_file "$claude_dest"
assert_not_contains "$(cat "$claude_dest")" "memory:"
assert_not_contains "$(cat "$claude_dest")" "hooks:"
assert_not_contains "$(cat "$claude_dest")" "targets:"
run_cmd "$LINK" lint --repo "$repo"
assert_rc 0
[ -z "$OUT" ] || fail "rendered claude target must still pass lint rule 10, got: [$OUT]"

# ============================================================================
# WHEN: 仅存在 opencode 目标 agent（无 claude 目标）时执行 render
# THEN: 仍写入解析器副本，但不写 Claude settings
# ============================================================================
reset_home
repo_oc="$TMP/repo-opencode-only"
make_agent_repo "$repo_oc" "targets: [opencode]"
run_cmd "$LINK" render --repo "$repo_oc"
assert_rc 0
assert_resolver
assert_no_file "$SETTINGS"
assert_no_file "$HOME/.claude/agents/code-reviewer.md"
assert_file "$HOME/.config/opencode/agent/code-reviewer.md"

# ============================================================================
# WHEN: 无 claude/opencode 目标（targets: [pi]）时执行 render
# THEN: 不生成解析器副本、不动 settings
# ============================================================================
reset_home
printf '{"theme": "dark"}\n' > "$SETTINGS"
settings_before=$(cat "$SETTINGS")
repo_pi="$TMP/repo-pi-only"
make_agent_repo "$repo_pi" "targets: [pi]"
run_cmd "$LINK" render --repo "$repo_pi"
assert_rc 0
assert_no_file "$RESOLVER"
[ "$(cat "$SETTINGS")" = "$settings_before" ] || fail "pi-only render must not modify settings.json"

# ============================================================================
# AND: 多个 claude/opencode 目标 agent 时解析器副本只写一次（去重）
# ============================================================================
reset_home
repo_multi="$TMP/repo-multi"
make_agent_repo "$repo_multi" "targets: [claude, opencode]"
cat > "$repo_multi/agents/other.md" <<'AGENT'
---
name: other
description: 另一个 agent
tools: read, bash
model: claude-opus-4-1
memory: {scope: project, path: other}
targets: [claude, opencode]
---

# other
AGENT
git_commit "$repo_multi" "add other"
run_cmd "$LINK" render --repo "$repo_multi"
assert_rc 0
assert_resolver
check_settings single-managed || fail "multiple agents must still yield one managed SubagentStart entry"
resolver_lines=$(printf '%s\n' "$OUT" | grep -cF "$RESOLVER" || true)
[ "$resolver_lines" = "1" ] || fail "resolver copy must be written once (dedup), saw $resolver_lines output line(s): [$OUT]"

# ============================================================================
# AND: 嵌套 hook 项级幂等合并
# 仅 command 完全等于期望命令的嵌套项视为受管并移除，随后追加一条规范条目；
# 保留用户其他顶层键、其他 hooks、其他条目及混合条目中用户的其它 hooks
# ============================================================================
reset_home
repo_merge="$TMP/repo-merge"
make_agent_repo "$repo_merge" "targets: [claude]"
cat > "$SETTINGS" <<JSON
{
  "theme": "dark",
  "permissions": {"allow": ["Bash(ls)"]},
  "hooks": {
    "PreToolUse": [
      {"matcher": "Bash", "hooks": [{"type": "command", "command": "echo pre"}]}
    ],
    "SubagentStart": [
      {"matcher": "custom", "hooks": [{"type": "command", "command": "echo user"}]},
      {"matcher": ".*", "hooks": [
        {"type": "command", "command": "echo keep-me"},
        {"type": "command", "command": "$EXPECTED_CMD_JSON"}
      ]},
      {"matcher": ".*", "hooks": [{"type": "command", "command": "$EXPECTED_CMD_JSON"}]}
    ]
  },
  "other": true
}
JSON
run_cmd "$LINK" render --repo "$repo_merge"
assert_rc 0
check_settings merge || fail "settings merge must preserve user keys/hooks/entries and append one canonical entry"

# ---- 重复 render 幂等：不产生重复受管条目，settings 语义不变 ----
cp "$SETTINGS" "$TMP/settings.first"
run_cmd "$LINK" render --repo "$repo_merge"
assert_rc 0
python3 - "$TMP/settings.first" "$SETTINGS" <<'PY' || fail "repeated render must be idempotent"
import json
import sys
with open(sys.argv[1], encoding="utf-8") as fh:
    a = json.load(fh)
with open(sys.argv[2], encoding="utf-8") as fh:
    b = json.load(fh)
assert a == b, (a, b)
PY
check_settings merge || fail "second render must keep merged shape stable"

# ---- 已有其他顶层键但无 hooks 键：创建 hooks.SubagentStart，保留用户键 ----
reset_home
repo_theme="$TMP/repo-theme"
make_agent_repo "$repo_theme" "targets: [claude]"
printf '{"theme": "dark"}\n' > "$SETTINGS"
run_cmd "$LINK" render --repo "$repo_theme"
assert_rc 0
check_settings theme-only || fail "settings without hooks key must get hooks.SubagentStart while preserving other keys"

# ============================================================================
# AND: 非法输入退出 2、stderr 含 error:、不写 settings 文件
# ============================================================================
bad_settings() {
  local desc="$1" content="$2"
  reset_home
  printf '%s' "$content" > "$SETTINGS"
  cp "$SETTINGS" "$TMP/settings.bak"
  run_cmd "$LINK" render --repo "$repo_theme"
  assert_rc 2
  assert_contains "$ERR" "error: "
  cmp -s "$SETTINGS" "$TMP/settings.bak" || fail "$desc: settings.json must not be modified"
  assert_no_file "$RESOLVER"
}

bad_settings "invalid JSON" '{not json'
bad_settings "JSONC line comment" '{
  // comment
  "hooks": {}
}
'
bad_settings "root not object" '[1, 2, 3]'
bad_settings "hooks not object" '{"hooks": []}'
bad_settings "hooks null" '{"hooks": null}'
bad_settings "SubagentStart not array" '{"hooks": {"SubagentStart": {}}}'
bad_settings "SubagentStart null" '{"hooks": {"SubagentStart": null}}'
bad_settings "SubagentStart element not object" '{"hooks": {"SubagentStart": ["oops"]}}'

# ============================================================================
# AND: --harness 过滤与 --agent 收窄按目标决定适配器产物
# ============================================================================
reset_home
repo_filter="$TMP/repo-filter"
make_agent_repo "$repo_filter" "targets: [claude, opencode]"

# --harness pi: 不创建副本、不动 settings
printf '{"theme": "dark"}\n' > "$SETTINGS"
settings_before=$(cat "$SETTINGS")
run_cmd "$LINK" render --repo "$repo_filter" --harness pi
assert_rc 0
assert_no_file "$RESOLVER"
[ "$(cat "$SETTINGS")" = "$settings_before" ] || fail "--harness pi must not modify settings.json"
assert_no_file "$HOME/.claude/agents/code-reviewer.md"
assert_no_file "$HOME/.config/opencode/agent/code-reviewer.md"

# --harness claude: 正常写入副本与 settings
run_cmd "$LINK" render --repo "$repo_filter" --harness claude
assert_rc 0
assert_resolver
assert_file "$SETTINGS"
check_settings theme-only || fail "--harness claude must merge canonical entry and preserve theme"
assert_file "$HOME/.claude/agents/code-reviewer.md"
assert_no_file "$HOME/.config/opencode/agent/code-reviewer.md"

# --harness opencode: 只写副本，不写 settings
reset_home
run_cmd "$LINK" render --repo "$repo_filter" --harness opencode
assert_rc 0
assert_resolver
assert_no_file "$SETTINGS"
assert_file "$HOME/.config/opencode/agent/code-reviewer.md"
assert_no_file "$HOME/.claude/agents/code-reviewer.md"

# --agent 按该 agent 的 targets 决定适配器产物
reset_home
repo_agent="$TMP/repo-agent"
make_agent_repo "$repo_agent" "targets: [claude]"
cat > "$repo_agent/agents/oc-only.md" <<'AGENT'
---
name: oc-only
description: 只给 opencode
tools: read
memory: {scope: project, path: oc-only}
targets: [opencode]
---

# oc-only
AGENT
cat > "$repo_agent/agents/pi-only.md" <<'AGENT'
---
name: pi-only
description: 只给 pi
tools: read
memory: {scope: project, path: pi-only}
targets: [pi]
---

# pi-only
AGENT
git_commit "$repo_agent" "add oc-only and pi-only"

# --agent pi-only: 不创建副本、不动 settings
run_cmd "$LINK" render --repo "$repo_agent" --agent pi-only
assert_rc 0
assert_no_file "$RESOLVER"
assert_no_file "$SETTINGS"

# --agent oc-only: 写副本（opencode 需要），不写 settings
run_cmd "$LINK" render --repo "$repo_agent" --agent oc-only
assert_rc 0
assert_resolver
assert_no_file "$SETTINGS"

# --agent code-reviewer: 写副本并写 settings
run_cmd "$LINK" render --repo "$repo_agent" --agent code-reviewer
assert_rc 0
assert_resolver
assert_file "$SETTINGS"
check_settings canonical-only || fail "--agent claude target must write canonical settings entry"

# ============================================================================
# AND: 目标 harness 目录不存在时沿用 skipped 语义（不写适配器产物）
# ============================================================================
reset_home
rm -rf "$HOME/.claude"
repo_skip="$TMP/repo-skip"
make_agent_repo "$repo_skip" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo_skip"
assert_rc 0
assert_contains "$OUT" "skipped claude"
assert_no_file "$RESOLVER"
assert_no_file "$SETTINGS"
