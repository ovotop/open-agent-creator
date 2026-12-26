#!/usr/bin/env bash
# Shared helpers for tests/test_ac*.sh
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
MEM="$ROOT/skills/open-agent-creator/scripts/memory.sh"
LINK="$ROOT/skills/open-agent-creator/scripts/link.sh"
INJECT="$ROOT/skills/open-agent-creator/scripts/memory-inject.sh"

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }

setup_env() {
  TMP=$(mktemp -d "${TMPDIR:-/tmp}/agent-memory-test.XXXXXX")
  export HOME="$TMP/home"
  mkdir -p "$HOME"
  cd "$TMP" || exit 1
  trap 'rm -rf "$TMP"' EXIT
}

run_cmd() {
  set +e
  OUT=$("$@" 2>"$TMP/err")
  RC=$?
  set -e
  ERR=$(cat "$TMP/err" 2>/dev/null || true)
}

assert_rc() {
  [ "$RC" = "$1" ] || fail "expected rc $1, got $RC; out=[$OUT] err=[$ERR]"
}

assert_contains() {
  case "$1" in
    *"$2"*) ;;
    *) fail "expected '$2' in: [$1]" ;;
  esac
}

assert_not_contains() {
  case "$1" in
    *"$2"*) fail "unexpected '$2' in: [$1]" ;;
    *) ;;
  esac
}

assert_file() { [ -e "$1" ] || fail "expected file to exist: $1"; }
assert_no_file() { [ ! -e "$1" ] && [ ! -L "$1" ] || fail "expected file NOT to exist: $1"; }
assert_symlink() { [ -L "$1" ] || fail "expected symlink: $1"; }

write_good_memory() {
  local dir="$1"
  mkdir -p "$dir/notes"
  printf 'scratch.md\nlocal/\n' > "$dir/.gitignore"
  cat > "$dir/MEMORY.md" <<'EOF'
# 记忆索引

- [示例条目](notes/example.md) — 一句话摘要
EOF
  cat > "$dir/notes/example.md" <<'EOF'
# 示例条目

相对路径 notes/example.md，内容为可读笔记。
EOF
}

make_agent_repo() {
  local repo="$1" targets_line="${2:-targets: [pi, claude, opencode]}" body="${3:-# code-reviewer\n\n你是代码评审 agent。}"
  mkdir -p "$repo/agents"
  {
    printf '%s\n' '---'
    printf '%s\n' 'name: code-reviewer'
    printf '%s\n' 'description: 评审改动的 agent'
    printf '%s\n' 'tools: read, grep, find, ls, edit, write, bash'
    printf '%s\n' 'model: claude-sonnet-4-5'
    printf '%s\n' 'memory: {scope: project, path: code-reviewer}'
    if [ -n "$targets_line" ]; then printf '%s\n' "$targets_line"; fi
    printf '%s\n' '---'
    printf '%s\n' ''
    printf '%b\n' "$body"
  } > "$repo/agents/code-reviewer.md"
  git -C "$repo" init -q -b main 2>/dev/null || git -C "$repo" init -q
  git -C "$repo" add -A
  git -C "$repo" -c user.name=test -c user.email=test@example.com commit -q -m init
}

make_harnesses() {
  mkdir -p "$HOME/.pi/agent/agents" "$HOME/.claude/agents" "$HOME/.config/opencode/agent"
}

make_remote_repo() {
  local remote="$1"
  mkdir -p "$remote"
  git -C "$remote" init -q -b main 2>/dev/null || git -C "$remote" init -q
  git -C "$remote" -c user.name=test -c user.email=test@example.com commit -q --allow-empty -m init
}

git_commit() {
  local dir="$1" msg="$2"
  git -C "$dir" add -A
  git -C "$dir" -c user.name=test -c user.email=test@example.com commit -q -m "$msg"
}

head_count() { git -C "$1" rev-list --count HEAD; }
