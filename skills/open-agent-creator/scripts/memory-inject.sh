#!/usr/bin/env bash
# memory-inject.sh -- unified project-level MEMORY.md resolver for injection adapters
# Exit codes: 0 ok / no memory, 2 usage or invalid arguments (text mode)
set -uo pipefail

# The python heredoc consumes stdin, so capture hook stdin in bash first.
hook_mode=0
prev=""
for arg in "$@"; do
  if [ "$prev" = "--format" ] && [ "$arg" = "claude-hook" ]; then
    hook_mode=1
  fi
  prev="$arg"
done
# python3 is required to parse arguments and resolve memory paths.
# claude-hook mode is fail-open: never block the spawn, never exit non-zero.
if ! command -v python3 >/dev/null 2>&1; then
  if [ "$hook_mode" = "1" ]; then
    exit 0
  fi
  printf 'error: python3 required\n' >&2
  exit 2
fi

if [ "$hook_mode" = "1" ] && [ ! -t 0 ]; then
  MEMORY_INJECT_STDIN=$(cat 2>/dev/null)
  export MEMORY_INJECT_STDIN
fi

exec python3 - "$@" <<'PY'
import json
import os
import subprocess
import sys

EXIT_USAGE = 2
MAX_LINES = 200
MAX_BYTES = 16384

USAGE = (
    "usage: memory-inject.sh --agent <name> --cwd <dir> [--format text]\n"
    "       memory-inject.sh --format claude-hook\n"
)


def die(msg):
    sys.stderr.write("error: %s\n" % msg)
    sys.exit(EXIT_USAGE)


def parse_args(argv):
    agent = None
    cwd = None
    fmt = "text"
    i = 0
    while i < len(argv):
        arg = argv[i]
        if arg == "--agent":
            if i + 1 >= len(argv):
                die("--agent requires a value")
            agent = argv[i + 1]
            i += 2
        elif arg == "--cwd":
            if i + 1 >= len(argv):
                die("--cwd requires a value")
            cwd = argv[i + 1]
            i += 2
        elif arg == "--format":
            if i + 1 >= len(argv):
                die("--format requires a value")
            fmt = argv[i + 1]
            i += 2
        else:
            die("unknown argument: %s\n%s" % (arg, USAGE.rstrip("\n")))
    return agent, cwd, fmt


def agent_name_invalid(agent):
    if not agent:
        return "empty"
    if "/" in agent or "\\" in agent:
        return agent
    if agent in (".", ".."):
        return agent
    if agent.startswith("~"):
        return agent
    return None


def validate_agent(agent):
    bad = agent_name_invalid(agent)
    if bad is not None:
        if bad == "empty":
            die("invalid agent name: empty")
        die("invalid agent name: %s" % bad)


# --- path resolution (mirrors memory.sh: pi_project_root_from_cwd/map_worktree) ---

def pi_project_root_from_cwd(start):
    home_env = os.environ.get("HOME", "")
    home_real = os.path.realpath(home_env) if home_env else ""
    cur = start
    while True:
        if os.path.realpath(cur) == home_real:
            break
        if os.path.isdir(os.path.join(cur, ".pi")) or os.path.isdir(os.path.join(cur, ".agents")):
            return os.path.realpath(cur)
        parent = os.path.dirname(cur)
        if parent == cur:
            break
        cur = parent
    gcur = start
    while True:
        if os.path.exists(os.path.join(gcur, ".git")):
            return os.path.realpath(gcur)
        parent = os.path.dirname(gcur)
        if parent == gcur:
            return None
        gcur = parent


def map_worktree(path):
    cur = path
    gitroot = None
    while True:
        if os.path.exists(os.path.join(cur, ".git")):
            gitroot = cur
            break
        parent = os.path.dirname(cur)
        if parent == cur:
            break
        cur = parent
    if gitroot is None:
        return path

    def git_out(args):
        try:
            res = subprocess.run(
                ["git", "-C", gitroot] + args,
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
            )
        except OSError:
            return None
        if res.returncode != 0:
            return None
        return res.stdout.decode("utf-8", "replace").strip()

    gitdir = git_out(["rev-parse", "--absolute-git-dir"])
    if gitdir is None:
        return path
    common = git_out(["rev-parse", "--git-common-dir"])
    if common is None:
        return path
    if not os.path.isabs(common):
        common = os.path.join(gitroot, common)
    common = os.path.realpath(common)
    gitdir = os.path.realpath(gitdir)
    if "/worktrees/" not in gitdir:
        return path
    if os.path.basename(os.path.dirname(gitdir)) != "worktrees":
        return path
    if os.path.basename(common) != ".git" or not os.path.isdir(common) or os.path.islink(common):
        return path
    if git_out(["rev-parse", "--is-inside-work-tree"]) is None:
        return path
    main = os.path.dirname(common)
    rel = os.path.relpath(os.path.realpath(path), os.path.realpath(gitroot))
    return os.path.realpath(os.path.join(main, rel))


def resolve_root(cwd):
    root = pi_project_root_from_cwd(os.path.abspath(cwd))
    if root is None:
        return None
    return map_worktree(root)


def memory_path(root, agent):
    path = root
    for part in (".pi", "agent-memory", agent, "MEMORY.md"):
        path = os.path.join(path, part)
        if os.path.islink(path):
            return None
    return path


def read_limited(path):
    if not os.path.isfile(path):
        return b""
    try:
        with open(path, "rb") as fh:
            data = fh.read()
    except OSError:
        return b""
    if not data:
        return b""
    lines = []
    pos = 0
    while True:
        nl = data.find(b"\n", pos)
        if nl == -1:
            if pos < len(data):
                lines.append(data[pos:])
            break
        lines.append(data[pos:nl + 1])
        pos = nl + 1
    out = []
    total = 0
    for line in lines:
        if len(out) >= MAX_LINES:
            break
        if total + len(line) > MAX_BYTES:
            break
        out.append(line)
        total += len(line)
    return b"".join(out)


def run_text(args):
    agent, cwd, _fmt = args
    if agent is None:
        die("--agent is required")
    validate_agent(agent)
    if cwd is None:
        die("--cwd is required")
    if not os.path.isdir(cwd):
        die("--cwd does not exist: %s" % cwd)
    root = resolve_root(cwd)
    if root is None:
        return
    path = memory_path(root, agent)
    if path is None:
        return
    body = read_limited(path)
    if body:
        sys.stdout.buffer.write(body)
        sys.stdout.buffer.flush()


def read_hook_stdin():
    val = os.environ.get("MEMORY_INJECT_STDIN")
    if not val:
        return b""
    return val.encode("utf-8", "surrogateescape")


def hook_mode_requested(argv):
    for i, arg in enumerate(argv):
        if arg == "--format" and i + 1 < len(argv) and argv[i + 1] == "claude-hook":
            return True
    return False


def run_claude_hook():
    """Read Claude SubagentStart hook JSON from stdin, emit the injected context.

    Fail-open: never writes to stdout/stderr and never exits non-zero on any
    missing input, invalid payload or internal error.
    """
    raw = read_hook_stdin()
    if not raw:
        return
    try:
        payload = json.loads(raw.decode("utf-8", "replace"))
    except Exception:
        return
    if not isinstance(payload, dict):
        return
    agent = payload.get("agent_type")
    cwd = payload.get("cwd")
    if not isinstance(agent, str) or not isinstance(cwd, str):
        return
    if agent_name_invalid(agent) is not None:
        return
    if not os.path.isdir(cwd):
        return
    root = resolve_root(cwd)
    if root is None:
        return
    path = memory_path(root, agent)
    if path is None:
        return
    body = read_limited(path)
    if not body:
        return
    out = {
        "hookSpecificOutput": {
            "hookEventName": "SubagentStart",
            "additionalContext": body.decode("utf-8", "replace"),
        }
    }
    sys.stdout.buffer.write(
        json.dumps(out, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    )
    sys.stdout.buffer.write(b"\n")
    sys.stdout.buffer.flush()


def main(argv):
    # claude-hook mode must never exit non-zero (fail-open, never block Claude spawn)
    if hook_mode_requested(argv):
        try:
            run_claude_hook()
        except Exception:
            pass
        return
    agent, cwd, fmt = parse_args(argv)
    if fmt == "text":
        run_text((agent, cwd, fmt))
    elif fmt == "claude-hook":
        try:
            run_claude_hook()
        except Exception:
            pass
    else:
        die("unknown --format value: %s" % fmt)


main(sys.argv[1:])
PY
