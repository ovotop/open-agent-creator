#!/usr/bin/env bash
# Scenario ac1 (SC1): 统一解析器的读取与限幅
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

# ============================================================================
# WHEN: bash memory-inject.sh --agent <name> --cwd <dir>（--format text，默认）
# THEN: 按 memory-spec.md §4 解析项目根并读取
#       <root>/.pi/agent-memory/<agent>/MEMORY.md
# ============================================================================

# ---- THEN: 最近含 .pi 的祖先（不得用 git toplevel 代替），且与 memory.sh 同夹具一致 ----
proj="$TMP/proj"
mkdir -p "$proj/sub/deep"
git -C "$proj" init -q -b main 2>/dev/null || git -C "$proj" init -q
write_good_memory "$proj/sub/.pi/agent-memory/alpha"
mkdir -p "$proj/.pi/agent-memory/alpha"
printf 'decoy-at-git-toplevel\n' > "$proj/.pi/agent-memory/alpha/MEMORY.md"
expected=$(cat "$proj/sub/.pi/agent-memory/alpha/MEMORY.md")
(
  cd "$proj/sub/deep" || exit 1
  run_cmd "$MEM" lint --scope project --agent alpha
  assert_rc 0
) || fail "memory.sh lint --scope project should accept root resolved from .pi ancestor"
run_cmd bash "$INJECT" --agent alpha --cwd "$proj/sub/deep"
assert_rc 0
[ "$OUT" = "$expected" ] || fail "expected nearest .pi ancestor content, got: [$OUT]"
assert_not_contains "$OUT" "decoy-at-git-toplevel"

# ---- THEN: .agents 也是项目根标记 ----
ag="$TMP/ag"
mkdir -p "$ag/.pi/agent-memory/alpha" "$ag/repo/.agents" "$ag/repo/.pi/agent-memory/alpha"
git -C "$ag" init -q -b main 2>/dev/null || git -C "$ag" init -q
printf 'parent-pi-decoy\n' > "$ag/.pi/agent-memory/alpha/MEMORY.md"
printf 'agents-marker\n' > "$ag/repo/.pi/agent-memory/alpha/MEMORY.md"
run_cmd bash "$INJECT" --agent alpha --cwd "$ag/repo"
assert_rc 0
[ "$OUT" = "agents-marker" ] || fail "expected repo content via .agents marker, got: [$OUT]"

# ---- THEN: 只有 .agents 标记、没有项目配置目录时根仍可解析（无 MEMORY.md -> 空输出退 0）----
ag_only="$TMP/agonly/repo"
mkdir -p "$ag_only/.agents"
run_cmd bash "$INJECT" --agent alpha --cwd "$ag_only"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty output for .agents-only root without MEMORY.md, got: [$OUT]"

# ---- THEN: 无项目配置目录标记时退回最近 git 根，且与 memory.sh 同夹具一致 ----
g="$TMP/g"
mkdir -p "$g/x"
git -C "$g" init -q -b main 2>/dev/null || git -C "$g" init -q
write_good_memory "$g/.pi/agent-memory/alpha"
expected=$(cat "$g/.pi/agent-memory/alpha/MEMORY.md")
(
  cd "$g/x" || exit 1
  run_cmd "$MEM" lint --scope project --agent alpha
  assert_rc 0
) || fail "memory.sh lint --scope project should accept git-root fallback"
run_cmd bash "$INJECT" --agent alpha --cwd "$g/x"
assert_rc 0
[ "$OUT" = "$expected" ] || fail "expected git-root fallback content, got: [$OUT]"

# ---- THEN: 到 home 不越界（home 本身不是候选，也不越过 home 向上找）----
hb="$TMP/hb"
home2="$hb/home"
mkdir -p "$hb/.pi/agent-memory/alpha" "$home2/.pi/agent-memory/alpha" \
  "$home2/.agents" "$home2/workspace/nested"
printf 'crossed-home\n' > "$hb/.pi/agent-memory/alpha/MEMORY.md"
printf 'home-itself\n' > "$home2/.pi/agent-memory/alpha/MEMORY.md"
run_cmd env HOME="$home2" bash "$INJECT" --agent alpha --cwd "$home2/workspace/nested"
assert_rc 0
[ -z "$OUT" ] || fail "home must not be a candidate and search must not cross above home: [$OUT]"

# ---- THEN: linked worktree 映射回主 checkout 同名相对路径（根级）----
main="$TMP/main"
mkdir -p "$main"
git -C "$main" init -q -b main 2>/dev/null || git -C "$main" init -q
printf 'x\n' > "$main/file.txt"
git_commit "$main" "init"
git -C "$main" worktree add -q "$TMP/wt" -b wtbranch
mkdir -p "$TMP/wt/.pi"
write_good_memory "$main/.pi/agent-memory/alpha"
expected=$(cat "$main/.pi/agent-memory/alpha/MEMORY.md")
(
  cd "$TMP/wt" || exit 1
  run_cmd "$MEM" lint --scope project --agent alpha
  assert_rc 0
) || fail "memory.sh lint --scope project should accept mapped main checkout root from worktree"
run_cmd bash "$INJECT" --agent alpha --cwd "$TMP/wt"
assert_rc 0
[ "$OUT" = "$expected" ] || fail "expected main checkout memory mapped from worktree, got: [$OUT]"

# ---- THEN: linked worktree 映射回主 checkout 同名相对路径（严格子目录）----
main2="$TMP/main2"
mkdir -p "$main2"
git -C "$main2" init -q -b main 2>/dev/null || git -C "$main2" init -q
printf 'y\n' > "$main2/file.txt"
git_commit "$main2" "init"
git -C "$main2" worktree add -q "$TMP/wt2" -b wt2branch
mkdir -p "$TMP/wt2/sub/.pi" "$main2/sub/.pi/agent-memory/alpha"
printf 'worktree-sub\n' > "$main2/sub/.pi/agent-memory/alpha/MEMORY.md"
run_cmd bash "$INJECT" --agent alpha --cwd "$TMP/wt2/sub"
assert_rc 0
[ "$OUT" = "worktree-sub" ] || fail "expected main2/sub memory mapped from worktree subdir, got: [$OUT]"

# ---- THEN: 输出记忆正文原文（不加 header / 说明），--format text 显式传入等价 ----
body="$TMP/body"
mkdir -p "$body/.pi/agent-memory/alpha"
printf 'line one\nline two\n' > "$body/.pi/agent-memory/alpha/MEMORY.md"
run_cmd bash "$INJECT" --agent alpha --cwd "$body"
assert_rc 0
[ "$OUT" = "$(printf 'line one\nline two')" ] || fail "expected raw MEMORY.md body, got: [$OUT]"
run_cmd bash "$INJECT" --agent alpha --cwd "$body" --format text
assert_rc 0
[ "$OUT" = "$(printf 'line one\nline two')" ] || fail "expected raw body with explicit --format text, got: [$OUT]"

# ---- THEN: 限幅 200 行（行数先到）----
lim="$TMP/lim"
mkdir -p "$lim/.pi/agent-memory/alpha"
{
  for i in $(seq 1 250); do printf 'L%03d\n' "$i"; done
} > "$lim/.pi/agent-memory/alpha/MEMORY.md"
run_cmd bash "$INJECT" --agent alpha --cwd "$lim"
assert_rc 0
[ "$(printf '%s\n' "$OUT" | wc -l | tr -d ' ')" = "200" ] || fail "expected 200 lines limit, got $(printf '%s\n' "$OUT" | wc -l) lines"
assert_contains "$OUT" "L200"
assert_not_contains "$OUT" "L201"

# ---- THEN: 限幅 16384 字节（字节先到，按行截断优先，不切半行）----
blim="$TMP/blim"
mkdir -p "$blim/.pi/agent-memory/alpha"
for i in $(seq 1 100); do printf '%0199d\n' "$i"; done > "$blim/.pi/agent-memory/alpha/MEMORY.md"
[ "$(wc -c < "$blim/.pi/agent-memory/alpha/MEMORY.md" | tr -d ' ')" -gt 16384 ] || fail "fixture should exceed 16KB"
set +e
bash "$INJECT" --agent alpha --cwd "$blim" > "$TMP/blim.out" 2> "$TMP/blim.err"
RC=$?
set -e
[ "$RC" = "0" ] || fail "expected rc 0 for byte-limited memory, got $RC; err=[$(cat "$TMP/blim.err")]"
[ "$(wc -c < "$TMP/blim.out" | tr -d ' ')" = "16200" ] || fail "expected byte limit to stop at whole line boundary (81*200=16200), got $(wc -c < "$TMP/blim.out" | tr -d ' ')"
[ "$(wc -l < "$TMP/blim.out" | tr -d ' ')" = "81" ] || fail "expected 81 whole lines under 16384 bytes, got $(wc -l < "$TMP/blim.out" | tr -d ' ')"
[ "$(tail -n 1 "$TMP/blim.out")" = "$(printf '%0199d' 81)" ] || fail "expected last emitted line to be line 81"

# ============================================================================
# AND: 文件缺失或为空时输出为空且退出 0
# ============================================================================
miss="$TMP/miss"
mkdir -p "$miss/.pi/agent-memory/alpha"
run_cmd bash "$INJECT" --agent alpha --cwd "$miss"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty output for missing MEMORY.md, got: [$OUT]"
: > "$miss/.pi/agent-memory/alpha/MEMORY.md"
run_cmd bash "$INJECT" --agent alpha --cwd "$miss"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty output for empty MEMORY.md, got: [$OUT]"
run_cmd bash "$INJECT" --agent beta --cwd "$miss"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty output for missing agent memory dir, got: [$OUT]"

# ---- AND: 找不到任何项目根时也空输出退 0 ----
mkdir -p "$TMP/noroot/deep"
run_cmd bash "$INJECT" --agent alpha --cwd "$TMP/noroot/deep"
assert_rc 0
[ -z "$OUT" ] || fail "expected empty output when no project root resolves, got: [$OUT]"

# ============================================================================
# AND: 非法 agent 名、--cwd 不存在或未知参数退出 2（stderr 含 error: ）
# ============================================================================
bad() {
  local desc="$1"; shift
  run_cmd bash "$INJECT" "$@"
  assert_rc 2
  assert_contains "$ERR" "error: "
  [ -z "$OUT" ] || fail "expected empty stdout for $desc, got: [$OUT]"
}
bad "empty agent name" --agent "" --cwd "$lim"
bad "agent with slash" --agent "a/b" --cwd "$lim"
bad "agent with backslash" --agent 'a\b' --cwd "$lim"
bad "agent dot" --agent "." --cwd "$lim"
bad "agent dotdot" --agent ".." --cwd "$lim"
bad "agent tilde" --agent "~" --cwd "$lim"
bad "agent tilde prefix" --agent "~alpha" --cwd "$lim"
bad "missing --agent" --cwd "$lim"
bad "missing --cwd" --agent alpha
bad "missing --agent value" --cwd "$lim" --agent
bad "missing --cwd value" --agent alpha --cwd
bad "nonexistent --cwd" --agent alpha --cwd "$TMP/does-not-exist"
bad "unknown argument" --agent alpha --cwd "$lim" --bogus
bad "unknown --format value" --agent alpha --cwd "$lim" --format xml

# ============================================================================
# AND: 项目根到 MEMORY.md 的路径上任一组件为软链时静默空输出退出 0
# ============================================================================
symlink_should_be_empty() {
  local desc="$1" cwd="$2"
  run_cmd bash "$INJECT" --agent alpha --cwd "$cwd"
  assert_rc 0
  [ -z "$OUT" ] || fail "expected silent empty output for $desc, got: [$OUT]"
  [ -z "$ERR" ] || fail "expected silent stderr for $desc, got: [$ERR]"
}

# .pi 为软链
s1="$TMP/s1"
mkdir -p "$s1/real/agent-memory/alpha"
printf 'hidden-pi\n' > "$s1/real/agent-memory/alpha/MEMORY.md"
ln -s real "$s1/.pi"
symlink_should_be_empty "symlink .pi" "$s1"

# agent-memory 为软链
s2="$TMP/s2"
mkdir -p "$s2/.pi" "$s2/memstore/alpha"
printf 'hidden-agent-memory\n' > "$s2/memstore/alpha/MEMORY.md"
ln -s ../memstore "$s2/.pi/agent-memory"
symlink_should_be_empty "symlink agent-memory" "$s2"

# <agent> 目录为软链
s3="$TMP/s3"
mkdir -p "$s3/.pi/agent-memory" "$s3/store/alpha"
printf 'hidden-agent-dir\n' > "$s3/store/alpha/MEMORY.md"
ln -s ../../store/alpha "$s3/.pi/agent-memory/alpha"
symlink_should_be_empty "symlink agent dir" "$s3"

# MEMORY.md 为软链（即使指向同目录内文件也拒绝）
s4="$TMP/s4"
mkdir -p "$s4/.pi/agent-memory/alpha"
printf 'hidden-file\n' > "$s4/.pi/agent-memory/alpha/real.md"
ln -s real.md "$s4/.pi/agent-memory/alpha/MEMORY.md"
symlink_should_be_empty "symlink MEMORY.md" "$s4"

# 项目根以上的祖先软链不拒
s5="$TMP/s5"
mkdir -p "$s5/real/.pi/agent-memory/alpha"
printf 'ancestor-ok\n' > "$s5/real/.pi/agent-memory/alpha/MEMORY.md"
ln -s real "$s5/alias"
run_cmd bash "$INJECT" --agent alpha --cwd "$s5/alias"
assert_rc 0
[ "$OUT" = "ancestor-ok" ] || fail "ancestor symlink above project root must not be rejected, got: [$OUT]"

# ============================================================================
# AND: 缺 python3 时 text 模式输出 error: 并退出 2（不退 127 越界）
# ============================================================================
nopy="$TMP/nopy"
mkdir -p "$nopy"
run_cmd env PATH="$nopy" /bin/bash "$INJECT" --agent alpha --cwd "$lim"
assert_rc 2
assert_contains "$ERR" "error: "
assert_contains "$ERR" "python3 required"
[ -z "$OUT" ] || fail "expected empty stdout when python3 missing, got: [$OUT]"
