#!/usr/bin/env bash
# Scenario ac3 (SC3): Claude 子 agent 启动注入与 fail-open
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

# 调用 --format claude-hook，把 $1 的内容喂到 stdin（$1 为 "" 时用 /dev/null）
hook_call() {
  local payload="${1-}"
  set +e
  if [ -n "$payload" ]; then
    OUT=$(printf '%s' "$payload" | bash "$INJECT" --format claude-hook 2>"$TMP/err")
  else
    OUT=$(bash "$INJECT" --format claude-hook </dev/null 2>"$TMP/err")
  fi
  RC=$?
  set -e
  ERR=$(cat "$TMP/err" 2>/dev/null || true)
}

# 断言 stdout 整体是一个合法 JSON，且 hookSpecificOutput 形态正确、context 含期望正文
assert_hook_json() {
  printf '%s' "$OUT" > "$TMP/out.json"
  python3 - "$TMP/out.json" "$1" <<'PY'
import json
import sys

raw = open(sys.argv[1], encoding="utf-8").read()
assert raw.strip(), "expected JSON on stdout, got empty"
data = json.loads(raw)
assert isinstance(data, dict), data
assert list(data.keys()) == ["hookSpecificOutput"], data
out = data["hookSpecificOutput"]
assert isinstance(out, dict), out
assert set(out.keys()) == {"hookEventName", "additionalContext"}, out
assert out["hookEventName"] == "SubagentStart", out
assert isinstance(out["additionalContext"], str), out
assert sys.argv[2] in out["additionalContext"], out["additionalContext"]
PY
}

# 断言 fail-open：stdout 空、退出 0（且不打印任何 stderr 噪音）
assert_fail_open() {
  local desc="$1"
  assert_rc 0
  [ -z "$OUT" ] || fail "expected empty stdout for $desc, got: [$OUT]"
  [ -z "$ERR" ] || fail "expected silent stderr for $desc, got: [$ERR]"
}

# ============================================================================
# WHEN: bash memory-inject.sh --format claude-hook 并从 stdin 收到含 agent_type
#       与 cwd 的 hook JSON
# THEN: 对应项目级 MEMORY.md 非空时输出
#       {"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"..."}}
#       并退出 0
# ============================================================================
proj="$TMP/proj"
mkdir -p "$proj/.pi/agent-memory/alpha"
cat > "$proj/.pi/agent-memory/alpha/MEMORY.md" <<'EOF'
# 记忆索引

- [示例条目](notes/example.md) — 一句话摘要
  "quotes" 与 反斜杠 \ 需要正确转义
EOF
body=$(cat "$proj/.pi/agent-memory/alpha/MEMORY.md")

payload=$(printf '{"session_id":"s1","transcript_path":"/tmp/t","cwd":"%s","agent_id":"a1","agent_type":"alpha"}' "$proj")
hook_call "$payload"
assert_rc 0
assert_hook_json "# 记忆索引"
assert_hook_json "一句话摘要"
# stdout 不夹带其它非 JSON 内容（整体可解析已在 assert_hook_json 中断言）
case "$OUT" in
  \{*\}) ;;
  *) fail "stdout must be a single JSON object without extra text: [$OUT]" ;;
esac

# ---- THEN: 额外字段/字段顺序不影响解析，cwd 可指向项目子目录（复用 ac1 根解析）----
mkdir -p "$proj/sub/deep"
payload=$(printf '{"cwd":"%s","agent_type":"alpha","hook_event_name":"SubagentStart","extra":{"k":1}}' "$proj/sub/deep")
hook_call "$payload"
assert_rc 0
assert_hook_json "$body"

# ---- THEN: additionalContext 含受限正文（复用 200 行 / 16384 字节限幅）----
lim="$TMP/lim"
mkdir -p "$lim/.pi/agent-memory/alpha"
for i in $(seq 1 250); do printf 'L%03d\n' "$i"; done > "$lim/.pi/agent-memory/alpha/MEMORY.md"
payload=$(printf '{"agent_type":"alpha","cwd":"%s"}' "$lim")
hook_call "$payload"
assert_rc 0
printf '%s' "$OUT" > "$TMP/lim.json"
python3 - "$TMP/lim.json" <<'PY'
import json
import sys

data = json.load(open(sys.argv[1], encoding="utf-8"))
ctx = data["hookSpecificOutput"]["additionalContext"]
lines = ctx.splitlines()
assert len(lines) == 200, len(lines)
assert lines[0] == "L001" and lines[-1] == "L200", (lines[0], lines[-1])
PY

# ---- THEN: 软链（MEMORY.md 为软链）在 hook 模式下同样静默空输出 ----
sym="$TMP/sym"
mkdir -p "$sym/.pi/agent-memory/alpha"
printf 'hidden\n' > "$sym/.pi/agent-memory/alpha/real.md"
ln -s real.md "$sym/.pi/agent-memory/alpha/MEMORY.md"
payload=$(printf '{"agent_type":"alpha","cwd":"%s"}' "$sym")
hook_call "$payload"
assert_fail_open "symlinked MEMORY.md in claude-hook mode"

# ============================================================================
# AND: 无记忆、输入缺失或任何异常时无输出且退出 0（该模式永不非零退出）
# ============================================================================
miss="$TMP/miss"
mkdir -p "$miss/.pi/agent-memory/alpha"
hook_call "$(printf '{"agent_type":"alpha","cwd":"%s"}' "$miss")"
assert_fail_open "missing MEMORY.md"

: > "$miss/.pi/agent-memory/alpha/MEMORY.md"
hook_call "$(printf '{"agent_type":"alpha","cwd":"%s"}' "$miss")"
assert_fail_open "empty MEMORY.md"

# 无任何项目根可解析（无 .pi / .agents / .git）
noroot="$TMP/noroot/deep"
mkdir -p "$noroot"
hook_call "$(printf '{"agent_type":"alpha","cwd":"%s"}' "$noroot")"
assert_fail_open "no project root"

# 未知 agent（无对应记忆目录）
hook_call "$(printf '{"agent_type":"beta","cwd":"%s"}' "$proj")"
assert_fail_open "unknown agent_type"

# 缺失 stdin（/dev/null）
hook_call ""
assert_fail_open "missing stdin (/dev/null)"

# 空 stdin 内容
hook_call "
 "
assert_fail_open "blank stdin"

# 非法 JSON
hook_call "not json at all"
assert_fail_open "invalid JSON"

# JSON 根不是对象
hook_call '[1, 2]'
assert_fail_open "JSON array root"
hook_call '"alpha"'
assert_fail_open "JSON string root"
hook_call 'null'
assert_fail_open "JSON null root"

# 缺少 agent_type
hook_call "$(printf '{"cwd":"%s"}' "$proj")"
assert_fail_open "missing agent_type"

# 缺少 cwd
hook_call '{"agent_type":"alpha"}'
assert_fail_open "missing cwd"

# 字段类型错误
hook_call "$(printf '{"agent_type":42,"cwd":"%s"}' "$proj")"
assert_fail_open "non-string agent_type"
hook_call '{"agent_type":"alpha","cwd":["x"]}'
assert_fail_open "non-array cwd"

# agent_type 非法（含 / 或 .. 或 ~ 或空串）
hook_call "$(printf '{"agent_type":"a/b","cwd":"%s"}' "$proj")"
assert_fail_open "agent_type with slash"
hook_call "$(printf '{"agent_type":"..","cwd":"%s"}' "$proj")"
assert_fail_open "agent_type dotdot"
hook_call "$(printf '{"agent_type":"a\\\\b","cwd":"%s"}' "$proj")"
assert_fail_open "agent_type with backslash"
hook_call "$(printf '{"agent_type":"~alpha","cwd":"%s"}' "$proj")"
assert_fail_open "agent_type tilde"
hook_call "$(printf '{"agent_type":"","cwd":"%s"}' "$proj")"
assert_fail_open "agent_type empty"

# cwd 不存在 / cwd 指向文件
hook_call "$(printf '{"agent_type":"alpha","cwd":"%s"}' "$TMP/does-not-exist")"
assert_fail_open "nonexistent cwd"
printf 'x\n' > "$TMP/afile"
hook_call "$(printf '{"agent_type":"alpha","cwd":"%s"}' "$TMP/afile")"
assert_fail_open "cwd is a regular file"

# 已有记忆的项目 + 非法 agent_type：仍然 fail-open 无输出（不读越界路径）
hook_call "$(printf '{"agent_type":"../agent-memory/alpha","cwd":"%s"}' "$proj")"
assert_fail_open "path traversal agent_type in claude-hook mode"

# ============================================================================
# AND: 缺 python3 时 claude-hook 模式仍 fail-open（退出 0，stdout/stderr 均空）
# ============================================================================
nopy="$TMP/nopy"
mkdir -p "$nopy"
payload=$(printf '{"agent_type":"alpha","cwd":"%s"}' "$proj")
set +e
OUT=$(printf '%s' "$payload" | env PATH="$nopy" /bin/bash "$INJECT" --format claude-hook 2>"$TMP/err")
RC=$?
set -e
ERR=$(cat "$TMP/err" 2>/dev/null || true)
assert_fail_open "python3 missing in claude-hook mode"
