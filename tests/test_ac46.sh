#!/usr/bin/env bash
# Scenario ac5 (SC5): 适配器产物漂移检查
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

EXPECTED_CMD='bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook'
RESOLVER="$HOME/.config/open-agent-creator/memory-inject.sh"
SETTINGS="$HOME/.claude/settings.json"
PLUGIN="$HOME/.config/opencode/plugins/open-agent-memory.js"

reset_home() {
  rm -rf "$HOME"
  mkdir -p "$HOME"
  make_harnesses
}

# mutate_settings <mode>: 从已渲染的 settings.json 派生受管条目/用户键的变体
mutate_settings() {
  python3 - "$SETTINGS" "$EXPECTED_CMD" "$1" <<'PY'
import json
import sys

path, cmd, mode = sys.argv[1], sys.argv[2], sys.argv[3]
with open(path, encoding="utf-8") as fh:
    data = json.load(fh)
entries = data["hooks"]["SubagentStart"]
canon = {"matcher": ".*", "hooks": [{"type": "command", "command": cmd}]}


def is_managed(item):
    return isinstance(item, dict) and item.get("command") == cmd


if mode == "drop-managed":
    data["hooks"]["SubagentStart"] = [
        e for e in entries
        if not any(is_managed(h) for h in (e.get("hooks") if isinstance(e.get("hooks"), list) else []))
    ]
elif mode == "change-command":
    for e in entries:
        for h in e.get("hooks", []):
            if is_managed(h):
                h["command"] = cmd + " --extra"
elif mode == "duplicate":
    entries.append(json.loads(json.dumps(canon)))
elif mode == "mixed-only":
    data["hooks"]["SubagentStart"] = [
        {"matcher": ".*", "hooks": [
            {"type": "command", "command": "echo user"},
            {"type": "command", "command": cmd},
        ]}
    ]
elif mode == "add-theme":
    data["theme"] = "dark"
elif mode == "add-other-hook":
    data.setdefault("hooks", {})["PreToolUse"] = [
        {"matcher": "Bash", "hooks": [{"type": "command", "command": "echo pre"}]}
    ]
elif mode == "add-user-entry":
    entries.insert(0, {"matcher": "custom", "hooks": [
        {"type": "command", "command": "echo user"}]})
else:
    raise SystemExit("unknown mode: %s" % mode)
with open(path, "w", encoding="utf-8") as fh:
    json.dump(data, fh, ensure_ascii=False, indent=2)
    fh.write("\n")
PY
}

# write_managed_settings: 写入只含一条规范受管 hook 的 settings.json（用于 stale 产物夹具）
write_managed_settings() {
  mkdir -p "$(dirname "$SETTINGS")"
  python3 - "$SETTINGS" "$EXPECTED_CMD" <<'PY'
import json
import sys

path, cmd = sys.argv[1], sys.argv[2]
data = {"hooks": {"SubagentStart": [
    {"matcher": ".*", "hooks": [{"type": "command", "command": cmd}]}
]}}
with open(path, "w", encoding="utf-8") as fh:
    json.dump(data, fh, ensure_ascii=False, indent=2)
    fh.write("\n")
PY
}

# ============================================================================
# WHEN: 执行 link.sh --check
# THEN: 解析器副本、Claude 受管 hook 条目、OpenCode 插件一致时静默退出 0
# ============================================================================
reset_home
repo="$TMP/repo-ok"
make_agent_repo "$repo" "targets: [pi, claude, opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_file "$RESOLVER"
assert_file "$SETTINGS"
assert_file "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 0
[ -z "$OUT" ] || fail "consistent adapters must be silent on --check, got: [$OUT]"

# ============================================================================
# THEN: 解析器副本缺失或内容被改 -> 退出 1 并输出具体漂移说明
# ============================================================================
# ---- claude 目标仓库：解析器副本缺失 ----
reset_home
repo="$TMP/repo-res-missing"
make_agent_repo "$repo" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -f "$RESOLVER"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "resolver"
assert_contains "$OUT" "missing"

# ---- claude 目标仓库：解析器副本篡改（带 diff）----
reset_home
repo="$TMP/repo-res-tamper"
make_agent_repo "$repo" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
printf '# tampered\n' >> "$RESOLVER"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "resolver"
assert_contains "$OUT" "content differs"
assert_contains "$OUT" "+++"

# ---- claude 目标仓库：解析器副本被替换为悬空软链（不可读）----
reset_home
repo="$TMP/repo-res-dangling"
make_agent_repo "$repo" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -f "$RESOLVER"
ln -s /nonexistent "$RESOLVER"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "resolver"
assert_contains "$OUT" "unreadable"
assert_contains "$OUT" "无法读取"
assert_not_contains "$OUT" "Traceback"
assert_not_contains "$ERR" "Traceback"

# ---- claude 目标仓库：解析器副本被替换为目录（不可读）----
reset_home
repo="$TMP/repo-res-dir"
make_agent_repo "$repo" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -f "$RESOLVER"
mkdir -p "$RESOLVER"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "resolver"
assert_contains "$OUT" "unreadable"
assert_contains "$OUT" "无法读取"
assert_not_contains "$OUT" "Traceback"
assert_not_contains "$ERR" "Traceback"

# ---- opencode-only 仓库：解析器副本篡改 ----
reset_home
repo="$TMP/repo-oc-res"
make_agent_repo "$repo" "targets: [opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_no_file "$SETTINGS"
printf '# tampered\n' >> "$RESOLVER"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "resolver"
assert_contains "$OUT" "content differs"

# ============================================================================
# THEN: Claude settings 受管 hook 条目缺失/被改/重复/混合 -> 退出 1
# ============================================================================
# ---- settings.json 整个缺失 ----
reset_home
repo="$TMP/repo-settings-missing"
make_agent_repo "$repo" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -f "$SETTINGS"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "claude-hook"
assert_contains "$OUT" "missing"

claude_drift_case() {
  local mode="$1" expected_kw="$2" extra_kw="${3-}"
  reset_home
  local repo="$TMP/repo-claude-$mode"
  rm -rf "$repo"
  make_agent_repo "$repo" "targets: [claude]"
  run_cmd "$LINK" render --repo "$repo"
  assert_rc 0
  mutate_settings "$mode"
  run_cmd "$LINK" --check --repo "$repo"
  assert_rc 1
  assert_contains "$OUT" "claude-hook"
  assert_contains "$OUT" "$expected_kw"
  if [ -n "$extra_kw" ]; then
    assert_contains "$OUT" "$extra_kw"
  fi
}

# ---- 删除受管条目 ----
claude_drift_case drop-managed "missing"
# ---- 受管命令被改（不再完全等于期望命令）----
claude_drift_case change-command "missing"
# ---- 历史重复受管项 ----
claude_drift_case duplicate "content differs" "duplicate"
# ---- 混合条目（用户 hook + 受管 hook）缺规范条目 ----
claude_drift_case mixed-only "content differs" "+++"

# ============================================================================
# THEN: OpenCode 插件文件缺失或内容被改 -> 退出 1
# ============================================================================
# ---- 缺失 ----
reset_home
repo="$TMP/repo-oc-missing"
make_agent_repo "$repo" "targets: [opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -f "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "opencode-plugin"
assert_contains "$OUT" "missing"

# ---- 篡改（带 diff）----
reset_home
repo="$TMP/repo-oc-tamper"
make_agent_repo "$repo" "targets: [opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
printf '// tampered\n' >> "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "opencode-plugin"
assert_contains "$OUT" "content differs"
assert_contains "$OUT" "+++"

# ---- 被替换为悬空软链（不可读）----
reset_home
repo="$TMP/repo-oc-dangling"
make_agent_repo "$repo" "targets: [opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -f "$PLUGIN"
ln -s /nonexistent "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "opencode-plugin"
assert_contains "$OUT" "unreadable"
assert_contains "$OUT" "无法读取"
assert_not_contains "$OUT" "Traceback"
assert_not_contains "$ERR" "Traceback"

# ---- 被替换为目录（不可读）----
reset_home
repo="$TMP/repo-oc-dir"
make_agent_repo "$repo" "targets: [opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -f "$PLUGIN"
mkdir -p "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "opencode-plugin"
assert_contains "$OUT" "unreadable"
assert_contains "$OUT" "无法读取"
assert_not_contains "$OUT" "Traceback"
assert_not_contains "$ERR" "Traceback"

# ============================================================================
# AND: 目标 agent 文件被替换为悬空软链 -> 退出 1 且有漂移说明、无 traceback
# ============================================================================
reset_home
repo="$TMP/repo-target-dangling"
make_agent_repo "$repo" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
target_agent="$HOME/.claude/agents/code-reviewer.md"
rm -f "$target_agent"
ln -s /nonexistent "$target_agent"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "claude/code-reviewer.md"
assert_contains "$OUT" "unreadable"
assert_contains "$OUT" "无法读取"
assert_not_contains "$OUT" "Traceback"
assert_not_contains "$ERR" "Traceback"

# ============================================================================
# AND: 用户 settings 其他键/其他 hooks/SubagentStart 用户条目的改动不误报
# ============================================================================
reset_home
repo="$TMP/repo-user-settings"
make_agent_repo "$repo" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
for mode in add-theme add-other-hook add-user-entry; do
  mutate_settings "$mode"
  run_cmd "$LINK" --check --repo "$repo"
  assert_rc 0
  [ -z "$OUT" ] || fail "user settings change ($mode) must not report drift, got: [$OUT]"
done

# ============================================================================
# AND: harness 目录不存在时沿用 skipped，对应端适配器不检查
# ============================================================================
# ---- claude harness 目录缺失：即使受管条目缺失也不报 drift ----
reset_home
repo="$TMP/repo-skip-claude"
make_agent_repo "$repo" "targets: [claude, opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -rf "$HOME/.claude/agents"
mutate_settings drop-managed
run_cmd "$LINK" --check --repo "$repo"
assert_rc 0
assert_contains "$OUT" "skipped claude (harness dir not found)"
assert_not_contains "$OUT" "claude-hook"

# ---- opencode harness 目录缺失：即使插件缺失也不报 drift ----
reset_home
repo="$TMP/repo-skip-opencode"
make_agent_repo "$repo" "targets: [claude, opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -rf "$HOME/.config/opencode/agent"
rm -f "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 0
assert_contains "$OUT" "skipped opencode (harness dir not found)"
assert_not_contains "$OUT" "opencode-plugin"

# ============================================================================
# AND: 仓库无某端目标但适配器产物仍存在 -> extra 语义报漂移
# ============================================================================
# ---- 无 claude 目标但 settings 有受管 hook 条目 ----
reset_home
repo="$TMP/repo-extra-claude"
make_agent_repo "$repo" "targets: [opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_no_file "$SETTINGS"
write_managed_settings
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "claude-hook"
assert_contains "$OUT" "extra"

# ---- 无 opencode 目标但插件文件存在 ----
reset_home
repo="$TMP/repo-extra-opencode"
make_agent_repo "$repo" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_no_file "$PLUGIN"
mkdir -p "$(dirname "$PLUGIN")"
printf '// stale plugin\n' > "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "opencode-plugin"
assert_contains "$OUT" "extra"

# ---- 无 claude/opencode 目标但解析器副本存在 ----
reset_home
repo="$TMP/repo-extra-resolver"
make_agent_repo "$repo" "targets: [pi]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_no_file "$RESOLVER"
mkdir -p "$(dirname "$RESOLVER")"
cp "$INJECT" "$RESOLVER"
run_cmd "$LINK" --check --repo "$repo"
assert_rc 1
assert_contains "$OUT" "resolver"
assert_contains "$OUT" "extra"

# ============================================================================
# AND: --agent 收窄时不误报仓库共享产物
# ============================================================================
reset_home
repo="$TMP/repo-agent-narrow"
make_agent_repo "$repo" "targets: [claude, opencode]"
cat > "$repo/agents/pi-only.md" <<'AGENT'
---
name: pi-only
description: 只给 pi
tools: read
memory: {scope: project, path: pi-only}
targets: [pi]
---

# pi-only
AGENT
git_commit "$repo" "add pi-only"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_file "$RESOLVER"
assert_file "$SETTINGS"
assert_file "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo" --agent pi-only
assert_rc 0
[ -z "$OUT" ] || fail "--agent pi-only must not false-positive on shared adapters, got: [$OUT]"

# ---- --agent 指向 claude-only agent（仓库另有 opencode 目标）：不查 opencode 侧 ----
reset_home
repo="$TMP/repo-agent-narrow-claude"
make_agent_repo "$repo" "targets: [claude]"
cat > "$repo/agents/oc-only.md" <<'AGENT'
---
name: oc-only
description: 只给 opencode
tools: read
memory: {scope: project, path: oc-only}
targets: [opencode]
---

# oc-only
AGENT
git_commit "$repo" "add oc-only"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
run_cmd "$LINK" --check --repo "$repo" --agent code-reviewer
assert_rc 0
[ -z "$OUT" ] || fail "--agent claude-only must not false-positive on shared opencode artifacts, got: [$OUT]"

# ============================================================================
# AND: --harness 收窄语义保持正确
# ============================================================================
# ---- --harness pi: 不检查任何适配器产物、不误报 ----
reset_home
repo="$TMP/repo-harness-pi"
make_agent_repo "$repo" "targets: [pi, claude, opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
rm -f "$PLUGIN" "$RESOLVER"
printf '{"hooks": {"SubagentStart": []}}\n' > "$SETTINGS"
run_cmd "$LINK" --check --repo "$repo" --harness pi
assert_rc 0
[ -z "$OUT" ] || fail "--harness pi must not check adapter artifacts, got: [$OUT]"

# ---- --harness claude: 只查 claude 侧相关（claude hook + 解析器）----
reset_home
repo="$TMP/repo-harness-claude"
make_agent_repo "$repo" "targets: [claude, opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
printf '// tampered\n' >> "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo" --harness claude
assert_rc 0
[ -z "$OUT" ] || fail "--harness claude must not check opencode plugin, got: [$OUT]"
mutate_settings drop-managed
run_cmd "$LINK" --check --repo "$repo" --harness claude
assert_rc 1
assert_contains "$OUT" "claude-hook"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
printf '# tampered\n' >> "$RESOLVER"
run_cmd "$LINK" --check --repo "$repo" --harness claude
assert_rc 1
assert_contains "$OUT" "resolver"
assert_contains "$OUT" "content differs"

# ---- --harness opencode: 只查 opencode 侧相关（opencode 插件 + 解析器）----
reset_home
repo="$TMP/repo-harness-opencode"
make_agent_repo "$repo" "targets: [claude, opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
mutate_settings drop-managed
run_cmd "$LINK" --check --repo "$repo" --harness opencode
assert_rc 0
[ -z "$OUT" ] || fail "--harness opencode must not check claude hook, got: [$OUT]"
printf '// tampered\n' >> "$PLUGIN"
run_cmd "$LINK" --check --repo "$repo" --harness opencode
assert_rc 1
assert_contains "$OUT" "opencode-plugin"
assert_contains "$OUT" "content differs"

# ============================================================================
# THEN: settings.json 非法 JSON（含 JSONC）/形状不符时 --check 退出 2
# ============================================================================
bad_settings_case() {
  local desc="$1" content="$2"
  reset_home
  local repo="$TMP/repo-bad-json"
  rm -rf "$repo"
  make_agent_repo "$repo" "targets: [claude]"
  run_cmd "$LINK" render --repo "$repo"
  assert_rc 0
  printf '%b' "$content" > "$SETTINGS"
  run_cmd "$LINK" --check --repo "$repo"
  assert_rc 2
  assert_contains "$ERR" "error: "
  assert_not_contains "$OUT" "content differs"
  : "$desc"
}

bad_settings_case "invalid JSON" '{not json'
bad_settings_case "JSONC line comment" '{\n  // comment\n  "hooks": {}\n}\n'
bad_settings_case "root not object" '[1, 2, 3]'
bad_settings_case "hooks not object" '{"hooks": []}'
bad_settings_case "hooks null" '{"hooks": null}'
bad_settings_case "SubagentStart not array" '{"hooks": {"SubagentStart": {}}}'
bad_settings_case "SubagentStart null" '{"hooks": {"SubagentStart": null}}'
bad_settings_case "SubagentStart element not object" '{"hooks": {"SubagentStart": ["oops"]}}'
