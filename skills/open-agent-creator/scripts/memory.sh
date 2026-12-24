#!/usr/bin/env bash
# agent memory tooling: init / sync / lint
# Exit codes: 0 pass, 1 check failure (lint / drift), 2 usage or environment error.
set -uo pipefail

die() { printf 'error: %s\n' "$*" >&2; exit 2; }
say() { printf '%s\n' "$*"; }

usage() {
  cat >&2 <<'EOF'
usage:
  memory.sh init --scope user|project --agent <name> [--remote <url>] [--project-root <dir>] [--local]
  memory.sh sync --scope user --agent <name> [--message <一句话>]
  memory.sh lint --scope user|project|both --agent <name> [--project-root <dir>]
EOF
  exit 2
}

# --- path resolution --------------------------------------------------------

# Resolve pi's project root from cwd: nearest ancestor (up to but not including
# $HOME) containing .pi/ or .agents/ directory; else nearest git root.
pi_project_root_from_cwd() {
  local home_real cur found="" gcur parent
  home_real=$(realpath -m "${HOME:-}")
  cur=$(pwd)
  while true; do
    local cur_real
    cur_real=$(realpath -m "$cur")
    if [ "$cur_real" = "$home_real" ]; then break; fi
    if [ -d "$cur/.pi" ] || [ -d "$cur/.agents" ]; then found="$cur"; break; fi
    parent=$(dirname "$cur")
    if [ "$parent" = "$cur" ]; then break; fi
    cur="$parent"
  done
  if [ -n "$found" ]; then
    realpath -m "$found"
    return 0
  fi
  gcur=$(pwd)
  while true; do
    if [ -e "$gcur/.git" ]; then
      realpath -m "$gcur"
      return 0
    fi
    parent=$(dirname "$gcur")
    if [ "$parent" = "$gcur" ]; then return 1; fi
    gcur="$parent"
  done
}

# Map a path inside a verified linked worktree back to the main checkout.
map_worktree() {
  local dir="$1" cur="$1" gitroot="" parent gitdir common rel main mapped
  while true; do
    if [ -e "$cur/.git" ]; then gitroot="$cur"; break; fi
    parent=$(dirname "$cur")
    if [ "$parent" = "$cur" ]; then break; fi
    cur="$parent"
  done
  if [ -z "$gitroot" ]; then
    printf '%s\n' "$dir"
    return 0
  fi
  gitdir=$(git -C "$gitroot" rev-parse --absolute-git-dir 2>/dev/null) || { printf '%s\n' "$dir"; return 0; }
  common=$(git -C "$gitroot" rev-parse --git-common-dir 2>/dev/null) || { printf '%s\n' "$dir"; return 0; }
  case "$common" in
    /*) ;;
    *) common="$gitroot/$common" ;;
  esac
  common=$(realpath -m "$common")
  gitdir=$(realpath -m "$gitdir")
  case "$gitdir" in
    */worktrees/*) ;;
    *) printf '%s\n' "$dir"; return 0 ;;
  esac
  if [ "$(basename "$(dirname "$gitdir")")" != "worktrees" ]; then printf '%s\n' "$dir"; return 0; fi
  if [ "$(basename "$common")" != ".git" ] || [ ! -d "$common" ] || [ -L "$common" ]; then
    printf '%s\n' "$dir"; return 0
  fi
  if ! git -C "$gitroot" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    printf '%s\n' "$dir"; return 0
  fi
  main=$(dirname "$common")
  rel=$(realpath --relative-to="$(realpath -m "$gitroot")" "$dir" 2>/dev/null) || { printf '%s\n' "$dir"; return 0; }
  mapped=$(realpath -m "$main/$rel")
  printf '%s\n' "$mapped"
}

# Resolve project root, honoring --project-root (still applying worktree mapping).
resolve_project_root() {
  local given="$1" root
  if [ -n "$given" ]; then
    [ -d "$given" ] || die "project root does not exist: $given"
    root=$(realpath -m "$given")
  else
    root=$(pi_project_root_from_cwd) || die "cannot resolve project root (no project config or git root found)"
  fi
  map_worktree "$root"
}

user_mem_dir() { printf '%s\n' "${HOME}/.pi/agent/agent-memory/$1"; }
project_mem_dir() { printf '%s\n' "$1/.pi/agent-memory/$2"; }

# --- git helpers ------------------------------------------------------------

git_commit_with_message() {
  local dir="$1" message="$2"
  local name email
  name=$(git -C "$dir" config user.name 2>/dev/null || true)
  email=$(git -C "$dir" config user.email 2>/dev/null || true)
  if [ -z "$name" ] || [ -z "$email" ]; then
    git -C "$dir" -c user.name="${name:-agent-memory}" -c user.email="${email:-agent-memory@localhost}" commit -q -m "$message"
  else
    git -C "$dir" commit -q -m "$message"
  fi
}

# --- lint -------------------------------------------------------------------

lint_dir() {
  local scope="$1" dir="$2" agent="$3"
  command -v python3 >/dev/null 2>&1 || die "python3 required for lint"
  local violations=0 memory notes gitignore line f link target file bytes lines
  memory="$dir/MEMORY.md"
  notes="$dir/notes"
  gitignore="$dir/.gitignore"

  v() { printf 'lint violation: %s\n' "$*"; violations=1; }
  violation() { v "$@"; }

  if [ ! -d "$dir" ]; then
    die "memory directory not found: $dir"
  fi

  # 8. symlinks on any path component and MEMORY.md; root resolution (project only)
  local symlink_hits="" cur="" part oldifs="$IFS"
  local -a parts
  IFS='/' read -ra parts <<< "${dir#/}"
  for part in "${parts[@]}"; do
    [ -n "$part" ] || continue
    cur="$cur/$part"
    if [ -L "$cur" ]; then
      symlink_hits="${symlink_hits}${cur}"$'\n'
    fi
  done
  IFS="$oldifs"
  if [ -n "$symlink_hits" ]; then
    while IFS= read -r line; do
      [ -n "$line" ] && v "8: symlink on memory path: $line"
    done <<< "$symlink_hits"
  fi
  if [ -L "$memory" ]; then
    v "8: MEMORY.md is a symlink: $memory"
  fi
  if [ "$scope" = "project" ]; then
    local pi_root expected_dir
    if pi_root=$(pi_project_root_from_cwd); then
      pi_root=$(map_worktree "$pi_root")
      expected_dir="$pi_root/.pi/agent-memory/$agent"
      if [ "$(realpath -m "$dir")" != "$(realpath -m "$expected_dir")" ]; then
        v "8: memory directory is not the root pi would select (expected $expected_dir)"
      fi
    fi
  fi

  # referenced notes (from markdown pointers in MEMORY.md)
  local refs=()
  if [ -f "$memory" ]; then
    while IFS= read -r link; do
      [ -n "$link" ] || continue
      target="${link#](}"
      target="${target%)}"
      refs+=("$target")
    done < <(grep -oE '\]\(notes/[^)]+\)' "$memory" 2>/dev/null || true)
  fi

  # 1. absolute path or ~ in MEMORY.md and referenced notes
  local path_files=()
  [ -f "$memory" ] && path_files+=("$memory")
  local r
  for r in "${refs[@]}"; do
    [ -f "$dir/$r" ] && path_files+=("$dir/$r")
  done
  for f in "${path_files[@]}"; do
    python3 - "$f" <<'PY'
import re, sys
try:
    text = open(sys.argv[1], encoding='utf-8').read()
except Exception:
    sys.exit(2)
text = re.sub(r'[A-Za-z][A-Za-z0-9+.-]*://[^\s)]+', '', text)
pat = re.compile(r'(?<![A-Za-z0-9_./-])(/[A-Za-z0-9._~-][^\s]*|~[A-Za-z0-9._~-]*/[^\s]*)')
sys.exit(0 if pat.search(text) else 1)
PY
    pyrc=$?
    case "$pyrc" in
      0) v "1: absolute path or ~ in $f" ;;
      1) ;;
      *) die "lint path scan failed on $f" ;;
    esac
  done

  if [ -f "$memory" ]; then
    # 2. MEMORY.md starting with ---
    line=$(awk 'NF { print; exit }' "$memory")
    if [ "$line" = "---" ]; then
      v "2: MEMORY.md starts with ---"
    fi
    # 3. over 200 lines or 16KB
    lines=$(awk 'END { print NR }' "$memory")
    bytes=$(wc -c < "$memory" | tr -d ' ')
    if [ "$lines" -gt 200 ] || [ "$bytes" -gt 16384 ]; then
      v "3: MEMORY.md exceeds 200 lines or 16KB (lines=$lines bytes=$bytes)"
    fi
    # 5. directive sentences
    if grep -nE '必须|禁止|你应该' "$memory" >/dev/null 2>&1; then
      v "5: directive sentence in MEMORY.md"
    fi
    # 7. broken pointers
    for r in "${refs[@]}"; do
      if [ ! -e "$dir/$r" ]; then
        v "7: broken pointer ($r) in MEMORY.md"
      fi
    done
  fi

  # 4. scratch.md / local/ must be ignored by memory repo .gitignore
  if [ ! -f "$gitignore" ]; then
    v "4: .gitignore missing (scratch.md / local/ not ignored)"
  else
    grep -Eq '^[[:space:]]*(/?\*\*/)?scratch\.md[[:space:]]*$' "$gitignore" || v "4: scratch.md not ignored by .gitignore"
    grep -Eq '^[[:space:]]*(/?\*\*/)?local/?[[:space:]]*$' "$gitignore" || v "4: local/ not ignored by .gitignore"
  fi

  # 6. suspected secrets in MEMORY.md and notes/*
  local secret_files=()
  [ -f "$memory" ] && secret_files+=("$memory")
  if [ -d "$notes" ]; then
    while IFS= read -r f; do
      [ -n "$f" ] && secret_files+=("$f")
    done < <(find "$notes" -type f -name '*.md' 2>/dev/null)
  fi
  for f in "${secret_files[@]}"; do
    if grep -nEi 'AKIA[0-9A-Z]{16}|-----BEGIN [A-Z ]*PRIVATE KEY-----|sk-[A-Za-z0-9]{16,}|(password|secret|token|api[_-]?key)[[:space:]]*[:=][[:space:]]*[^[:space:]]+' "$f" >/dev/null 2>&1; then
      v "6: suspected secret in $f"
    fi
  done

  [ "$violations" -eq 0 ]
}

# --- commands ---------------------------------------------------------------

cmd_init() {
  local scope="" agent="" remote="" project_root="" local_flag=0
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --scope) [ "$#" -ge 2 ] || usage; scope="$2"; shift 2 ;;
      --agent) [ "$#" -ge 2 ] || usage; agent="$2"; shift 2 ;;
      --remote) [ "$#" -ge 2 ] || usage; remote="$2"; shift 2 ;;
      --project-root) [ "$#" -ge 2 ] || usage; project_root="$2"; shift 2 ;;
      --local) local_flag=1; shift ;;
      *) usage ;;
    esac
  done
  [ -n "$scope" ] && [ -n "$agent" ] || usage
  case "$scope" in user|project) ;; *) usage ;; esac
  if [ -n "$remote" ] && [ "$scope" != "user" ]; then die "--remote is only valid with --scope user"; fi
  if [ "$local_flag" -eq 1 ] && [ "$scope" != "project" ]; then die "--local is only valid with --scope project"; fi
  if [ -n "$project_root" ] && [ "$scope" != "project" ]; then die "--project-root is only valid with --scope project"; fi

  if [ "$scope" = "user" ]; then
    local dir
    dir=$(user_mem_dir "$agent")
    say "memory.sh: init --scope user --agent $agent -> $dir"
    if [ ! -e "$dir" ]; then
      if [ -n "$remote" ]; then
        mkdir -p "$(dirname "$dir")" || die "cannot create parent directory"
        if ! git clone -q "$remote" "$dir" >/dev/null 2>&1; then
          die "git clone failed: $remote"
        fi
        say "initialized sync mode (cloned $remote)"
      else
        mkdir -p "$dir" || die "cannot create memory directory"
        git -C "$dir" init -q || die "git init failed"
        say "initialized local-only mode (no remote configured)"
      fi
      return 0
    fi
    # existing directory
    if [ ! -d "$dir/.git" ] && [ ! -f "$dir/.git" ]; then
      git -C "$dir" init -q || die "git init failed on existing directory"
    fi
    local current_origin=""
    if git -C "$dir" remote get-url origin >/dev/null 2>&1; then
      current_origin=$(git -C "$dir" remote get-url origin)
    fi
    if [ -n "$remote" ]; then
      if [ "$current_origin" != "$remote" ]; then
        if [ -n "$current_origin" ]; then
          git -C "$dir" remote set-url origin "$remote" || die "cannot update origin"
        else
          git -C "$dir" remote add origin "$remote" || die "cannot add origin"
        fi
      fi
      if ! git -C "$dir" fetch -q origin >/dev/null 2>&1; then
        die "fetch failed from $remote (local content preserved)"
      fi
      if [ "$current_origin" = "$remote" ]; then
        say "already in sync mode with origin $remote"
      else
        say "converted to sync mode with origin $remote (existing files preserved)"
      fi
    else
      if [ -n "$current_origin" ]; then
        say "already initialized (sync mode, origin $current_origin)"
      else
        say "already initialized (local-only mode, no remote configured)"
      fi
    fi
    return 0
  fi

  # project scope
  local root dir
  root=$(resolve_project_root "$project_root") || exit 2
  dir=$(project_mem_dir "$root" "$agent")
  say "memory.sh: init --scope project --agent $agent -> $dir"
  if [ -e "$dir" ]; then
    say "already initialized (project scope at $dir)"
  else
    mkdir -p "$dir" || die "cannot create project memory directory"
    say "initialized project memory directory (no Claude paths created)"
  fi
  if [ "$local_flag" -eq 1 ]; then
    local entry=".pi/agent-memory/$agent/"
    if [ ! -f "$root/.gitignore" ]; then
      printf '%s\n' "$entry" > "$root/.gitignore" || die "cannot write project .gitignore"
    elif ! grep -Fqx "$entry" "$root/.gitignore"; then
      if [ -s "$root/.gitignore" ] && [ -n "$(tail -c 1 "$root/.gitignore")" ]; then
        printf '\n' >> "$root/.gitignore" || die "cannot append project .gitignore"
      fi
      printf '%s\n' "$entry" >> "$root/.gitignore" || die "cannot append project .gitignore"
    fi
    say "appended $entry to project .gitignore (--local)"
  else
    say "project .gitignore left untouched"
  fi
  return 0
}

cmd_sync() {
  local scope="" agent="" message="" has_message=0
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --scope) [ "$#" -ge 2 ] || usage; scope="$2"; shift 2 ;;
      --agent) [ "$#" -ge 2 ] || usage; agent="$2"; shift 2 ;;
      --message) [ "$#" -ge 2 ] || usage; message="$2"; has_message=1; shift 2 ;;
      *) usage ;;
    esac
  done
  [ -n "$scope" ] && [ -n "$agent" ] || usage
  if [ "$scope" != "user" ]; then die "sync only supports --scope user"; fi

  local dir
  dir=$(user_mem_dir "$agent")
  [ -d "$dir" ] || die "memory directory not found: $dir"
  git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "memory directory is not a git work tree: $dir"
  say "memory.sh: sync --scope user --agent $agent -> $dir"

  local dirty=""
  dirty=$(git -C "$dir" status --porcelain -- MEMORY.md notes 2>/dev/null || true)
  if [ -n "$dirty" ] && [ "$has_message" -eq 0 ]; then
    die "uncommitted memory changes and no --message given (exit 2)"
  fi

  local branch origin=""
  branch=$(git -C "$dir" symbolic-ref --short HEAD 2>/dev/null || echo "")
  if git -C "$dir" remote get-url origin >/dev/null 2>&1; then
    origin=$(git -C "$dir" remote get-url origin)
  fi

  if [ -n "$origin" ]; then
    local pull_ok=1
    if git -C "$dir" rev-parse --abbrev-ref '@{upstream}' >/dev/null 2>&1; then
      if ! git -C "$dir" pull --rebase --autostash -q >/dev/null 2>&1; then
        pull_ok=0
      fi
    else
      if ! git -C "$dir" pull --rebase --autostash -q origin "$branch" >/dev/null 2>&1; then
        pull_ok=0
      fi
    fi
    if [ "$pull_ok" -eq 1 ]; then
      if [ -n "$(git -C "$dir" diff --name-only --diff-filter=U 2>/dev/null)" ] \
        || git -C "$dir" status --porcelain 2>/dev/null | grep -Eq '^(UU|AA|DD|AU|UA|DU|UD)'; then
        pull_ok=0
      fi
    fi
    if [ "$pull_ok" -eq 0 ]; then
      local stash_list conflict=0
      stash_list=$(git -C "$dir" stash list 2>/dev/null || true)
      if [ -n "$(git -C "$dir" diff --name-only --diff-filter=U 2>/dev/null)" ] \
        || git -C "$dir" status --porcelain 2>/dev/null | grep -Eq '^(UU|AA|DD|AU|UA|DU|UD)' \
        || [ -e "$dir/.git/rebase-merge" ] || [ -e "$dir/.git/rebase-apply" ] \
        || git -C "$dir" rev-parse -q --verify REBASE_HEAD >/dev/null 2>&1; then
        conflict=1
      fi
      if [ "$conflict" -eq 1 ]; then
        local autostash_sha="" autostash_file="" af
        for af in "$dir/.git/rebase-merge/autostash" "$dir/.git/rebase-apply/autostash"; do
          if [ -f "$af" ] && [ -s "$af" ]; then
            autostash_file="$af"
            autostash_sha=$(head -n 1 "$af" | tr -d ' ')
            break
          fi
        done
        printf 'error: sync aborted due to rebase/autostash conflict; not committing\n' >&2
        if [ -n "$autostash_sha" ]; then
          printf 'conflict preserved in worktree; uncommitted changes kept in autostash %s (%s)\n' "$autostash_sha" "$autostash_file" >&2
        elif [ -n "$stash_list" ]; then
          printf 'conflict preserved in worktree; uncommitted changes kept in git stash:\n%s\n' "$stash_list" >&2
        else
          printf 'conflict preserved in worktree\n' >&2
        fi
      else
        printf 'error: git pull --rebase failed (not a conflict); not committing; local changes remain in worktree\n' >&2
      fi
      exit 2
    fi
  fi

  if ! lint_dir user "$dir" "$agent" >/dev/null 2>&1; then
    lint_dir user "$dir" "$agent" >&2 || true
    exit 1
  fi

  dirty=$(git -C "$dir" status --porcelain -- MEMORY.md notes 2>/dev/null || true)
  if [ -n "$dirty" ] && [ "$has_message" -eq 1 ]; then
    git -C "$dir" add -A -- MEMORY.md >/dev/null 2>&1 || die "git add failed"
    if [ -e "$dir/notes" ]; then
      git -C "$dir" add -A -- notes >/dev/null 2>&1 || die "git add failed"
    fi
    git_commit_with_message "$dir" "mem($agent): $message" >/dev/null 2>&1 || die "git commit failed"
    say "committed: mem($agent): $message"
  fi

  if [ -n "$origin" ]; then
    say "push command (not executed): git -C \"$dir\" push origin $branch"
  else
    say "local-only mode (no remote configured): pull and push skipped"
  fi
  return 0
}

cmd_lint() {
  local scope="" agent="" project_root=""
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --scope) [ "$#" -ge 2 ] || usage; scope="$2"; shift 2 ;;
      --agent) [ "$#" -ge 2 ] || usage; agent="$2"; shift 2 ;;
      --project-root) [ "$#" -ge 2 ] || usage; project_root="$2"; shift 2 ;;
      *) usage ;;
    esac
  done
  [ -n "$scope" ] && [ -n "$agent" ] || usage
  case "$scope" in user|project|both) ;; *) usage ;; esac
  if [ -n "$project_root" ] && [ "$scope" = "user" ]; then die "--project-root is not valid with --scope user"; fi

  local rc=0
  if [ "$scope" = "user" ] || [ "$scope" = "both" ]; then
    local udir
    udir=$(user_mem_dir "$agent")
    [ -d "$udir" ] || die "user memory directory missing: $udir"
    lint_dir user "$udir" "$agent" || rc=1
  fi
  if [ "$scope" = "project" ] || [ "$scope" = "both" ]; then
    local root pdir
    root=$(resolve_project_root "$project_root") || exit 2
    pdir=$(project_mem_dir "$root" "$agent")
    [ -d "$pdir" ] || die "project memory directory missing: $pdir"
    lint_dir project "$pdir" "$agent" || rc=1
  fi
  return "$rc"
}

main() {
  [ "$#" -ge 1 ] || usage
  local sub="$1"; shift
  case "$sub" in
    init) cmd_init "$@" ;;
    sync) cmd_sync "$@" ;;
    lint) cmd_lint "$@" ;;
    *) usage ;;
  esac
}

main "$@"
