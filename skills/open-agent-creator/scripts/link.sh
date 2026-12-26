#!/usr/bin/env bash
# link.sh -- render / check canonical agent definitions across pi, Claude Code, OpenCode
# Exit codes: 0 pass, 1 drift/check failure, 2 usage or environment error.
set -uo pipefail
LINK_SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export LINK_SCRIPT_DIR
exec python3 - "$@" <<'PY'
import os
import re
import subprocess
import sys
import time

HOME = os.environ.get("HOME", "")
SCRIPT_DIR = os.environ.get("LINK_SCRIPT_DIR", "")
EXIT_USAGE = 2
RESOLVER_REL = ".config/open-agent-creator/memory-inject.sh"
OPENCODE_PLUGIN_REL = ".config/opencode/plugins/open-agent-memory.js"
EXPECTED_HOOK_COMMAND = 'bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook'

HARNESS_INFO = {
    "pi": (".pi/agent/agents", "md"),
    "claude": (".claude/agents", "md"),
    "opencode": (".config/opencode/agent", "md"),
}

CLAUDE_TOOLS = {
    "read": "Read", "grep": "Grep", "find": "Glob",
    "edit": "Edit", "write": "Write", "bash": "Bash",
}
OPENCODE_TOOLS = {
    "read": "read", "grep": "grep", "find": "glob", "ls": "list",
    "edit": "edit", "write": "write", "bash": "bash",
}
CLAUDE_MODELS = {
    "claude-sonnet-4-5": "sonnet",
    "claude-opus-4-1": "opus",
    "claude-haiku-4-5": "haiku",
}
OPENCODE_MODELS = {
    "claude-sonnet-4-5": "anthropic/claude-sonnet-4-5",
    "claude-opus-4-1": "anthropic/claude-opus-4-1",
    "claude-haiku-4-5": "anthropic/claude-haiku-4-5",
}
CLAUDE_TARGET_KEYS = {"name", "description", "tools", "model"}
OPENCODE_TARGET_KEYS = {"name", "description", "mode", "tools", "model"}


def die(msg):
    sys.stderr.write("error: %s\n" % msg)
    sys.exit(EXIT_USAGE)


def harness_dir(harness):
    return os.path.join(HOME, HARNESS_INFO[harness][0])


def parse_frontmatter(text):
    lines = text.splitlines(keepends=True)
    if not lines or lines[0].strip() != "---":
        return {}, text
    m = None
    for i in range(1, len(lines)):
        if lines[i].strip() == "---":
            m = i
            break
    if m is None:
        return {}, text
    fm_text = "".join(lines[1:m])
    body = "".join(lines[m + 1:])
    data = {}
    current_key = None
    for raw in fm_text.splitlines():
        if not raw.strip() or raw.strip().startswith("#"):
            continue
        if raw[0] in (" ", "\t") and current_key:
            stripped = raw.strip()
            if stripped.startswith("- "):
                val = stripped[2:].strip().strip('"').strip("'")
                data.setdefault(current_key, [])
                if isinstance(data[current_key], list):
                    data[current_key].append(val)
                continue
        m2 = re.match(r"^([A-Za-z0-9_-]+)\s*:\s*(.*)$", raw)
        if not m2:
            continue
        key = m2.group(1)
        val = m2.group(2).strip()
        current_key = key
        if val.startswith("[") and val.endswith("]"):
            inner = val[1:-1].strip()
            data[key] = [x.strip().strip('"').strip("'") for x in inner.split(",") if x.strip()] if inner else []
        else:
            data[key] = val
    return data, body


def parse_tools(val):
    if isinstance(val, list):
        parts = val
    else:
        parts = [x.strip() for x in str(val or "").replace(",", " ").split() if x.strip()]
    return [p for p in parts if p]


def parse_targets(fm, agent_path):
    if "targets" not in fm:
        return ["pi", "claude", "opencode"]
    val = fm["targets"]
    if isinstance(val, str):
        val = val.strip()
        if val.startswith("[") and val.endswith("]"):
            val = [x.strip() for x in val[1:-1].split(",") if x.strip()]
        elif val == "":
            val = []
        else:
            val = [x.strip() for x in val.split(",") if x.strip()]
    if not isinstance(val, list) or len(val) == 0:
        die("invalid targets in %s: empty or malformed" % agent_path)
    for t in val:
        if t not in ("pi", "claude", "opencode"):
            die("invalid targets value %r in %s" % (t, agent_path))
    return val


def discover_agents(repo, agent):
    agents_dir = os.path.join(repo, "agents")
    if agent is not None:
        path = os.path.join(agents_dir, agent + ".md")
        if not os.path.isfile(path):
            die("agent file not found: %s" % path)
        return [path]
    if not os.path.isdir(agents_dir):
        return []
    return sorted(
        os.path.join(agents_dir, n)
        for n in os.listdir(agents_dir)
        if n.endswith(".md") and os.path.isfile(os.path.join(agents_dir, n))
    )


def render_claude(fm, body):
    lines = ["---"]
    if fm.get("name"):
        lines.append("name: %s" % fm["name"])
    if fm.get("description"):
        lines.append("description: %s" % fm["description"])
    tools = parse_tools(fm.get("tools", ""))
    mapped = []
    for t in tools:
        if t == "ls":
            continue
        mapped.append(CLAUDE_TOOLS.get(t, t))
    if mapped:
        lines.append("tools: %s" % ", ".join(mapped))
    if fm.get("model"):
        model = fm["model"]
        lines.append("model: %s" % CLAUDE_MODELS.get(model, model))
    lines.append("---")
    return "\n".join(lines) + "\n" + body


def render_opencode(fm, body, filename_stem):
    lines = ["---"]
    lines.append("name: %s" % filename_stem)
    if fm.get("description"):
        lines.append("description: %s" % fm["description"])
    lines.append("mode: subagent")
    tools = parse_tools(fm.get("tools", ""))
    pairs = []
    for t in tools:
        pairs.append("%s: true" % OPENCODE_TOOLS.get(t, t))
    if pairs:
        lines.append("tools: {%s}" % ", ".join(pairs))
    if fm.get("model"):
        model = fm["model"]
        lines.append("model: %s" % OPENCODE_MODELS.get(model, model))
    lines.append("---")
    return "\n".join(lines) + "\n" + body


def compute_expected(agent_path):
    with open(agent_path, "r", encoding="utf-8") as fh:
        text = fh.read()
    fm, body = parse_frontmatter(text)
    targets = parse_targets(fm, agent_path)
    stem = os.path.splitext(os.path.basename(agent_path))[0]
    expected = {}
    if "pi" in targets:
        expected["pi"] = ("symlink", os.path.abspath(agent_path))
    if "claude" in targets:
        expected["claude"] = ("file", render_claude(fm, body))
    if "opencode" in targets:
        expected["opencode"] = ("file", render_opencode(fm, body, stem))
    return targets, expected


def resolver_path():
    return os.path.join(HOME, RESOLVER_REL)


def claude_settings_path():
    return os.path.join(HOME, ".claude", "settings.json")


def opencode_plugin_path():
    return os.path.join(HOME, OPENCODE_PLUGIN_REL)


def opencode_plugin_content():
    """Deterministic OpenCode plugin that injects project MEMORY.md via the resolver."""
    return r'''// Managed by open-agent-creator (link.sh render). Do not edit by hand.
// Injects the current agent's project-level MEMORY.md into experimental.chat.system.transform.
import { spawnSync } from "node:child_process"
import os from "node:os"
import path from "node:path"

const RESOLVER_REL = ".config/open-agent-creator/memory-inject.sh"
const MEMORY_HEADER = "## MEMORY.md (project memory)"

function asObject(value) {
  return value && typeof value === "object" ? value : {}
}

function firstString(...values) {
  for (const value of values) {
    if (typeof value === "string" && value.length > 0) return value
  }
  return undefined
}

export default async function openAgentMemoryPlugin(input) {
  const pluginInput = asObject(input)
  const directory =
    typeof pluginInput.directory === "string" && pluginInput.directory.length > 0
      ? pluginInput.directory
      : process.cwd()
  // sessionID -> agent name, scoped to this plugin instance
  const sessionAgents = new Map()

  function learn(sessionID, agent) {
    if (typeof sessionID === "string" && sessionID.length > 0 &&
        typeof agent === "string" && agent.length > 0) {
      sessionAgents.set(sessionID, agent)
    }
  }

  function learnFromEvent(event) {
    const ev = asObject(event)
    const props = asObject(ev.properties)
    const info = asObject(props.info)
    const agent = firstString(info.agent, props.agent, ev.agent)
    const sessionID = firstString(
      info.sessionID, info.sessionId, info.session_id,
      props.sessionID, props.sessionId, props.session_id,
      info.id, props.id, ev.sessionID,
    )
    learn(sessionID, agent)
  }

  function learnFromChatInput(value) {
    const obj = asObject(value)
    learn(firstString(obj.sessionID, obj.sessionId, obj.session_id), firstString(obj.agent))
  }

  function resolveMemoryBlock(agent) {
    try {
      const home = process.env.HOME || os.homedir()
      const resolver = path.join(home, RESOLVER_REL)
      const res = spawnSync(
        "bash",
        [resolver, "--agent", agent, "--cwd", directory, "--format", "text"],
        { encoding: "utf8", timeout: 10000 },
      )
      if (!res || res.status !== 0) return ""
      const body = String(res.stdout || "").replace(/\s+$/, "")
      if (!body) return ""
      return MEMORY_HEADER + "\n\n" + body
    } catch {
      // fail-open: resolver failures must never break the host request
      return ""
    }
  }

  return {
    event: async (event) => {
      try {
        learnFromEvent(event)
      } catch {
        // ignore unknown event shapes
      }
    },
    "chat.message": async (chatInput) => {
      try {
        learnFromChatInput(chatInput)
      } catch {
        // ignore unknown input shapes
      }
    },
    "chat.params": async (chatInput) => {
      try {
        learnFromChatInput(chatInput)
      } catch {
        // ignore unknown input shapes
      }
    },
    "experimental.chat.system.transform": async (transformInput, output) => {
      try {
        const inputObj = asObject(transformInput)
        const sessionID = firstString(inputObj.sessionID, inputObj.sessionId, inputObj.session_id)
        if (!sessionID) return
        const agent = sessionAgents.get(sessionID)
        if (!agent) return
        const out = asObject(output)
        if (!Array.isArray(out.system)) return
        const block = resolveMemoryBlock(agent)
        if (!block) return
        if (out.system.includes(block)) return
        out.system.push(block)
      } catch {
        // fail-open: never modify or throw on unexpected transform input
      }
    },
  }
}
'''


def canonical_claude_entry():
    return {
        "matcher": ".*",
        "hooks": [{"type": "command", "command": EXPECTED_HOOK_COMMAND}],
    }


def build_claude_settings():
    """Validate and merge managed hook into settings.json; returns (path, text)."""
    import json
    path = claude_settings_path()
    if os.path.isfile(path):
        try:
            with open(path, "r", encoding="utf-8") as fh:
                data = json.loads(fh.read())
        except (OSError, ValueError) as exc:
            die("cannot parse %s: %s" % (path, exc))
    else:
        data = {}
    if not isinstance(data, dict):
        die("%s: root must be a JSON object" % path)
    if "hooks" not in data:
        data["hooks"] = {}
    hooks = data["hooks"]
    if not isinstance(hooks, dict):
        die("%s: hooks must be a JSON object" % path)
    if "SubagentStart" not in hooks:
        hooks["SubagentStart"] = []
    entries = hooks["SubagentStart"]
    if not isinstance(entries, list):
        die("%s: hooks.SubagentStart must be a JSON array" % path)
    for idx, entry in enumerate(entries):
        if not isinstance(entry, dict):
            die("%s: hooks.SubagentStart[%d] must be a JSON object" % (path, idx))
    merged = []
    for entry in entries:
        nested = entry.get("hooks")
        if isinstance(nested, list):
            kept = [
                item for item in nested
                if not (isinstance(item, dict) and item.get("command") == EXPECTED_HOOK_COMMAND)
            ]
            if len(kept) != len(nested):
                if not kept:
                    continue
                entry = dict(entry)
                entry["hooks"] = kept
        merged.append(entry)
    merged.append(canonical_claude_entry())
    hooks["SubagentStart"] = merged
    return path, json.dumps(data, ensure_ascii=False, indent=2) + "\n"


def render_resolver():
    src = os.path.join(SCRIPT_DIR, "memory-inject.sh")
    if not os.path.isfile(src):
        die("memory-inject.sh not found: %s" % src)
    with open(src, "rb") as fh:
        data = fh.read()
    dest = resolver_path()
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with open(dest, "wb") as fh:
        fh.write(data)
    os.chmod(dest, 0o755)
    print("rendered resolver -> %s" % dest)


def render_opencode_plugin():
    dest = opencode_plugin_path()
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with open(dest, "w", encoding="utf-8") as fh:
        fh.write(opencode_plugin_content())
    print("rendered opencode-plugin -> %s" % dest)


def write_claude_settings(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        fh.write(text)
    os.replace(tmp, path)
    print("rendered claude-hook -> %s" % path)


def do_render(args):
    repo = os.getcwd()
    agent = None
    harness = "all"
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--repo":
            i += 1
            if i >= len(args):
                die("--repo requires a value")
            repo = args[i]
        elif a == "--agent":
            i += 1
            if i >= len(args):
                die("--agent requires a value")
            agent = args[i]
        elif a == "--harness":
            i += 1
            if i >= len(args):
                die("--harness requires a value")
            harness = args[i]
        else:
            die("unknown argument: %s" % a)
        i += 1
    if harness not in ("pi", "claude", "opencode", "all"):
        die("invalid --harness value: %s" % harness)
    repo = os.path.abspath(repo)
    if not os.path.isdir(repo):
        die("repo not found: %s" % repo)
    paths = discover_agents(repo, agent)
    plan = [(p, compute_expected(p)) for p in paths]
    need = {"claude": False, "opencode": False}
    for _, (targets, _expected) in plan:
        for h in ("claude", "opencode"):
            if harness != "all" and harness != h:
                continue
            if h in targets and os.path.isdir(harness_dir(h)):
                need[h] = True
    claude_settings = build_claude_settings() if need["claude"] else None
    for p, (targets, expected) in plan:
        for h in ("pi", "claude", "opencode"):
            if harness != "all" and harness != h:
                continue
            if h not in targets:
                continue
            d = harness_dir(h)
            if not os.path.isdir(d):
                print("skipped %s (harness dir not found): %s" % (h, d))
                continue
            stem = os.path.splitext(os.path.basename(p))[0]
            dest = os.path.join(d, stem + ".md")
            kind, val = expected[h]
            if os.path.lexists(dest):
                os.remove(dest)
            if kind == "symlink":
                os.symlink(val, dest)
            else:
                with open(dest, "w", encoding="utf-8") as fh:
                    fh.write(val)
            print("rendered %s -> %s" % (h, dest))
    if need["claude"] or need["opencode"]:
        render_resolver()
    if need["opencode"]:
        render_opencode_plugin()
    if claude_settings is not None:
        write_claude_settings(*claude_settings)
    return 0


def unified_diff(old, new, old_name, new_name):
    import difflib
    diff = difflib.unified_diff(
        old.splitlines(keepends=True), new.splitlines(keepends=True),
        fromfile=old_name, tofile=new_name,
    )
    return "".join(diff)


def managed_claude_items(entries):
    """Return nested SubagentStart hook items whose command equals the managed command."""
    found = []
    for entry in entries:
        nested = entry.get("hooks")
        if not isinstance(nested, list):
            continue
        for item in nested:
            if isinstance(item, dict) and item.get("command") == EXPECTED_HOOK_COMMAND:
                found.append((entry, item))
    return found


def load_claude_settings():
    """Read-only validation of settings.json (same failure rules as build_claude_settings)."""
    import json
    path = claude_settings_path()
    if not os.path.isfile(path):
        return None
    try:
        with open(path, "r", encoding="utf-8") as fh:
            data = json.loads(fh.read())
    except (OSError, ValueError) as exc:
        die("cannot parse %s: %s" % (path, exc))
    if not isinstance(data, dict):
        die("%s: root must be a JSON object" % path)
    hooks = data.get("hooks", {})
    if not isinstance(hooks, dict):
        die("%s: hooks must be a JSON object" % path)
    entries = hooks.get("SubagentStart", [])
    if not isinstance(entries, list):
        die("%s: hooks.SubagentStart must be a JSON array" % path)
    for idx, entry in enumerate(entries):
        if not isinstance(entry, dict):
            die("%s: hooks.SubagentStart[%d] must be a JSON object" % (path, idx))
    return path, entries


def json_text(value):
    import json
    return json.dumps(value, ensure_ascii=False, indent=2) + "\n"


def check_resolver(adapter_sides, selected_targets, repo_targets, drift):
    if not adapter_sides:
        return
    if not any(os.path.isdir(harness_dir(h)) for h in adapter_sides):
        return
    path = resolver_path()
    needed = any(
        h in selected_targets and os.path.isdir(harness_dir(h))
        for h in adapter_sides
    )
    if needed:
        src = os.path.join(SCRIPT_DIR, "memory-inject.sh")
        if not os.path.isfile(src):
            die("memory-inject.sh not found: %s" % src)
        with open(src, "rb") as fh:
            expected = fh.read()
        if not os.path.lexists(path):
            drift.append("resolver (memory-inject.sh): missing file (缺文件): %s" % path)
            return
        try:
            with open(path, "rb") as fh:
                actual = fh.read()
        except OSError:
            drift.append("resolver (memory-inject.sh): unreadable (无法读取): %s" % path)
            return
        if actual != expected:
            drift.append("resolver (memory-inject.sh): content differs (内容不同)\n%s" % unified_diff(
                expected.decode("utf-8", "replace"), actual.decode("utf-8", "replace"),
                "%s (expected)" % path, "%s (actual)" % path))
        return
    if "claude" in repo_targets or "opencode" in repo_targets:
        return
    if os.path.lexists(path):
        drift.append("resolver (memory-inject.sh): extra file (多文件): %s" % path)


def check_claude_hook(selected_targets, repo_targets, drift):
    path = claude_settings_path()
    if "claude" not in selected_targets and "claude" in repo_targets:
        # --agent narrowing must not false-positive on shared artifacts
        return
    loaded = load_claude_settings()
    if "claude" not in selected_targets:
        if loaded is not None and managed_claude_items(loaded[1]):
            drift.append(
                "claude-hook (settings.json): extra managed SubagentStart entry (多文件): %s" % path)
        return
    if loaded is None:
        drift.append("claude-hook (settings.json): missing file (缺文件): %s" % path)
        return
    _, entries = loaded
    managed = managed_claude_items(entries)
    canon = canonical_claude_entry()
    if not managed:
        drift.append(
            "claude-hook (settings.json): missing managed SubagentStart entry (缺文件): %s" % path)
        return
    if len(managed) > 1:
        actual_entries = [entry for entry, _ in managed]
        drift.append(
            "claude-hook (settings.json): content differs (内容不同): duplicate managed entries (%d)\n%s" % (
                len(managed),
                unified_diff(
                    json_text([canon]), json_text(actual_entries),
                    "%s SubagentStart managed entries (expected)" % path,
                    "%s SubagentStart managed entries (actual)" % path)))
        return
    entry = managed[0][0]
    if entry != canon:
        drift.append("claude-hook (settings.json): content differs (内容不同)\n%s" % unified_diff(
            json_text(canon), json_text(entry),
            "%s SubagentStart entry (expected)" % path,
            "%s SubagentStart entry (actual)" % path))


def check_opencode_plugin(selected_targets, repo_targets, drift):
    path = opencode_plugin_path()
    if "opencode" in selected_targets:
        if not os.path.lexists(path):
            drift.append(
                "opencode-plugin (open-agent-memory.js): missing file (缺文件): %s" % path)
            return
        try:
            with open(path, "r", encoding="utf-8", errors="replace") as fh:
                actual = fh.read()
        except OSError:
            drift.append(
                "opencode-plugin (open-agent-memory.js): unreadable (无法读取): %s" % path)
            return
        expected = opencode_plugin_content()
        if actual != expected:
            drift.append("opencode-plugin (open-agent-memory.js): content differs (内容不同)\n%s" % (
                unified_diff(expected, actual, "%s (expected)" % path, "%s (actual)" % path)))
        return
    if "opencode" in repo_targets:
        return
    if os.path.lexists(path):
        drift.append("opencode-plugin (open-agent-memory.js): extra file (多文件): %s" % path)


def do_check(args):
    repo = os.getcwd()
    agent = None
    report = False
    harness = "all"
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--repo":
            i += 1
            if i >= len(args):
                die("--repo requires a value")
            repo = args[i]
        elif a == "--agent":
            i += 1
            if i >= len(args):
                die("--agent requires a value")
            agent = args[i]
        elif a == "--harness":
            i += 1
            if i >= len(args):
                die("--harness requires a value")
            harness = args[i]
        elif a == "--report":
            report = True
        else:
            die("unknown argument: %s" % a)
        i += 1
    if harness not in ("pi", "claude", "opencode", "all"):
        die("invalid --harness value: %s" % harness)
    repo = os.path.abspath(repo)
    if not os.path.isdir(repo):
        die("repo not found: %s" % repo)
    paths = discover_agents(repo, agent)
    repo_targets = set()
    for rp in discover_agents(repo, None):
        rtargets, _rexp = compute_expected(rp)
        repo_targets.update(rtargets)
    selected_targets = set()
    drift = []
    for p in paths:
        t0 = time.perf_counter()
        targets, expected = compute_expected(p)
        selected_targets.update(targets)
        stem = os.path.splitext(os.path.basename(p))[0]
        # rendered byte size for report: claude if targeted, else opencode, else canonical
        if "claude" in expected:
            rendered_bytes = len(expected["claude"][1].encode("utf-8"))
        elif "opencode" in expected:
            rendered_bytes = len(expected["opencode"][1].encode("utf-8"))
        else:
            with open(p, "rb") as fh:
                rendered_bytes = len(fh.read())
        elapsed_ms = int((time.perf_counter() - t0) * 1000)
        for h in ("pi", "claude", "opencode"):
            if harness != "all" and harness != h:
                continue
            d = harness_dir(h)
            if not os.path.isdir(d):
                print("skipped %s (harness dir not found): %s" % (h, d))
                continue
            dest = os.path.join(d, stem + ".md")
            if h not in targets:
                if os.path.lexists(dest):
                    drift.append("%s/%s.md: extra file (多文件)" % (h, stem))
                continue
            kind, val = expected[h]
            if not os.path.lexists(dest):
                drift.append("%s/%s.md: missing file (缺文件)" % (h, stem))
                continue
            if kind == "symlink":
                if not os.path.islink(dest):
                    drift.append("%s/%s.md: content differs (expected symlink to %s)\n%s" % (
                        h, stem, val,
                        unified_diff("", "...\n", "%s (expected)" % dest, "%s (actual)" % dest)))
                    continue
                try:
                    resolved = os.path.realpath(dest)
                    target_real = os.path.realpath(val)
                    exists = os.path.exists(dest)
                except OSError:
                    exists = False
                    resolved = ""
                    target_real = ""
                if not exists or resolved != target_real:
                    drift.append("%s/%s.md: content differs (dangling or wrong symlink target: %s)" % (h, stem, dest))
                continue
            try:
                with open(dest, "r", encoding="utf-8", errors="replace") as fh:
                    actual = fh.read()
            except OSError:
                drift.append("%s/%s.md: unreadable (无法读取): %s" % (h, stem, dest))
                continue
            if actual != val:
                drift.append("%s/%s.md: content differs (内容不同)\n%s" % (
                    h, stem, unified_diff(val, actual, "%s (expected)" % dest, "%s (actual)" % dest)))
        if report:
            tokens = rendered_bytes // 4
            print("agent=%s time_ms=%d bytes=%d token_estimate=%d (估算值/estimate)" % (
                stem, elapsed_ms, rendered_bytes, tokens))
            if elapsed_ms >= 30000 or tokens >= 500:
                print("警告：考虑改为提交生成物（agent=%s）" % stem)
    adapter_sides = [h for h in ("claude", "opencode") if harness in ("all", h)]
    check_resolver(adapter_sides, selected_targets, repo_targets, drift)
    if "claude" in adapter_sides and os.path.isdir(harness_dir("claude")):
        check_claude_hook(selected_targets, repo_targets, drift)
    if "opencode" in adapter_sides and os.path.isdir(harness_dir("opencode")):
        check_opencode_plugin(selected_targets, repo_targets, drift)
    if drift:
        for item in drift:
            print(item)
        return 1
    return 0


def fm_value_text(val):
    if isinstance(val, list):
        return " ".join(str(x) for x in val)
    return str(val)


def parse_memory_map(raw):
    s = raw.strip()
    if not (s.startswith("{") and s.endswith("}")):
        return None
    inner = s[1:-1].strip()
    if inner == "":
        return {}
    data = {}
    for part in inner.split(","):
        if ":" not in part:
            continue
        k, v = part.split(":", 1)
        data[k.strip().strip('"').strip("'")] = v.strip().strip('"').strip("'")
    return data


def strict_frontmatter_violation(text):
    """Return a reason string when frontmatter is structurally broken (rule 12), else None.

    Strict line-level check, independent of parse_frontmatter's silent tolerance:
    first line must be '---', a closing '---' must exist, and every fenced line must
    be blank, a '#' comment, start with an allowed key followed by ':', or be an
    indented continuation after a key.
    """
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return "frontmatter must start with ---"
    close = None
    for i in range(1, len(lines)):
        if lines[i].strip() == "---":
            close = i
            break
    if close is None:
        return "frontmatter missing closing ---"
    current_key = None
    for raw in lines[1:close]:
        if not raw.strip() or raw.strip().startswith("#"):
            continue
        if raw[0] in (" ", "\t"):
            if current_key is not None:
                continue
            return "indented line without preceding key: %s" % raw.strip()
        m = re.match(r"^([A-Za-z0-9_-]+)\s*:", raw)
        if not m:
            return "invalid frontmatter line: %s" % raw.strip()
        current_key = m.group(1)
    return None


def lint_canonical(agent, fm):
    out = []
    desc = fm.get("description")
    if desc is None or fm_value_text(desc).strip().strip('"').strip("'").strip() == "":
        out.append("lint violation: %s: 1: description missing or empty" % agent)
    if "tools" in fm:
        val = fm["tools"]
        if isinstance(val, list):
            if val:
                out.append("lint violation: %s: 2: tools must be lowercase CSV, got list" % agent)
        else:
            raw = str(val).strip()
            if raw != "":
                reasons = []
                if "{" in raw or "}" in raw:
                    reasons.append("map")
                if "[" in raw or "]" in raw:
                    reasons.append("list")
                if re.search(r"[A-Z]", raw):
                    reasons.append("uppercase")
                if re.search(r"\binherit\b", raw):
                    reasons.append("inherit")
                if reasons:
                    out.append("lint violation: %s: 2: tools must be lowercase CSV (%s)" % (
                        agent, ", ".join(reasons)))
    if "permission" in fm:
        if re.search(r"\bbash\b", fm_value_text(fm["permission"]), re.IGNORECASE):
            out.append("lint violation: %s: 3: permission must not contain bash" % agent)
    if "memory" in fm:
        reasons = []
        mem = parse_memory_map(fm_value_text(fm["memory"]))
        if mem is None:
            reasons.append("must be {scope: project, path: %s}" % agent)
        else:
            scope = mem.get("scope", "")
            path = mem.get("path", "")
            if scope == "":
                reasons.append("scope missing")
            elif scope != "project":
                reasons.append("scope must be project")
            if path == "":
                reasons.append("path missing")
            else:
                if "/" in path or "\\" in path:
                    reasons.append("path must be a single segment")
                elif path.startswith("~"):
                    reasons.append("path must not start with ~")
                elif path in (".", ".."):
                    reasons.append("path must not be . or ..")
                elif path != agent:
                    reasons.append("path must equal agent stem")
        if reasons:
            out.append("lint violation: %s: 4: memory invalid (%s)" % (
                agent, ", ".join(reasons)))
    return out


def lint_claude_target(agent, target_path):
    out = []
    with open(target_path, "r", encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    fm, _ = parse_frontmatter(text)
    reason = strict_frontmatter_violation(text)
    if reason:
        out.append("lint violation: %s: 12: %s" % (agent, reason))
    unknown = [k for k in fm if k not in CLAUDE_TARGET_KEYS]
    if unknown:
        out.append("lint violation: %s: 10: unknown frontmatter key(s) in Claude target: %s" % (
            agent, ", ".join(unknown)))
    if "tools" in fm:
        val = fm["tools"]
        reasons = []
        if isinstance(val, list):
            reasons.append("list")
        else:
            raw = str(val)
            if "{" in raw or "}" in raw:
                reasons.append("map")
            if "[" in raw or "]" in raw:
                reasons.append("list")
        if reasons:
            out.append("lint violation: %s: 11: tools must be comma-separated CSV (%s)" % (
                agent, ", ".join(reasons)))
    return out


def parse_opencode_tools_reason(val):
    if isinstance(val, list):
        return "list"
    raw = str(val).strip()
    if not (raw.startswith("{") and raw.endswith("}")):
        return "CSV or non-map"
    inner = raw[1:-1].strip()
    if inner == "":
        return None
    for part in inner.split(","):
        if ":" not in part:
            return "entry missing ':'"
        k, v = part.split(":", 1)
        if not k.strip():
            return "empty tool name"
        if v.strip().strip('"').strip("'") not in ("true", "false"):
            return "value must be true or false"
    return None


def lint_opencode_target(agent, target_path):
    out = []
    with open(target_path, "r", encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    fm, _ = parse_frontmatter(text)
    strict_reason = strict_frontmatter_violation(text)
    if strict_reason:
        out.append("lint violation: %s: 12: %s" % (agent, strict_reason))
    if "tools" in fm:
        reason = parse_opencode_tools_reason(fm["tools"])
        if reason:
            out.append("lint violation: %s: 6: tools must be {name: bool} map (%s)" % (
                agent, reason))
    for key in fm:
        if key not in OPENCODE_TARGET_KEYS:
            out.append("lint violation: %s: 7: unknown frontmatter key in OpenCode target: %s" % (
                agent, key))
    mode = fm.get("mode")
    mode_text = "" if mode is None else fm_value_text(mode).strip().strip('"').strip("'").strip()
    if mode_text != "subagent":
        out.append("lint violation: %s: 8: mode must be subagent (got %s)" % (
            agent, mode_text or "missing"))
    name = fm.get("name")
    name_text = "" if name is None else fm_value_text(name).strip().strip('"').strip("'").strip()
    if name_text != agent:
        out.append("lint violation: %s: 9: name must equal file stem %s (got %s)" % (
            agent, agent, name_text or "missing"))
    return out


def do_lint(args):
    repo = os.getcwd()
    agent = None
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--repo":
            i += 1
            if i >= len(args):
                die("--repo requires a value")
            repo = args[i]
        elif a == "--agent":
            i += 1
            if i >= len(args):
                die("--agent requires a value")
            agent = args[i]
        else:
            die("unknown argument: %s" % a)
        i += 1
    repo = os.path.abspath(repo)
    if not os.path.isdir(repo):
        die("repo not found: %s" % repo)
    paths = discover_agents(repo, agent)
    targets_by_path = {}
    for p in paths:
        targets, _ = compute_expected(p)
        targets_by_path[p] = targets
    violations = []
    for p in paths:
        with open(p, "r", encoding="utf-8") as fh:
            text = fh.read()
        fm, _ = parse_frontmatter(text)
        stem = os.path.splitext(os.path.basename(p))[0]
        strict_reason = strict_frontmatter_violation(text)
        if strict_reason:
            violations.append("lint violation: %s: 12: %s" % (stem, strict_reason))
        violations.extend(lint_canonical(stem, fm))
        if "claude" in targets_by_path[p]:
            claude_path = os.path.join(harness_dir("claude"), stem + ".md")
            if os.path.isfile(claude_path):
                violations.extend(lint_claude_target(stem, claude_path))
        if "opencode" in targets_by_path[p]:
            opencode_path = os.path.join(harness_dir("opencode"), stem + ".md")
            if os.path.isfile(opencode_path):
                violations.extend(lint_opencode_target(stem, opencode_path))
    for line in violations:
        print(line)
    return 1 if violations else 0


def main():
    if len(sys.argv) < 2:
        die("usage: link.sh render [...] | link.sh --check [...] | link.sh lint [...]")
    cmd = sys.argv[1]
    if cmd == "render":
        sys.exit(do_render(sys.argv[2:]))
    if cmd == "--check":
        sys.exit(do_check(sys.argv[2:]))
    if cmd == "lint":
        sys.exit(do_lint(sys.argv[2:]))
    die("unknown command: %s" % cmd)


main()
PY
