#!/usr/bin/env bash
# link.sh -- render / check canonical agent definitions across pi, Claude Code, OpenCode
# Exit codes: 0 pass, 1 drift/check failure, 2 usage or environment error.
set -uo pipefail
exec python3 - "$@" <<'PY'
import os
import re
import subprocess
import sys
import time

HOME = os.environ.get("HOME", "")
EXIT_USAGE = 2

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
    for p in paths:
        targets, expected = compute_expected(p)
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
    return 0


def unified_diff(old, new, old_name, new_name):
    import difflib
    diff = difflib.unified_diff(
        old.splitlines(keepends=True), new.splitlines(keepends=True),
        fromfile=old_name, tofile=new_name,
    )
    return "".join(diff)


def do_check(args):
    repo = os.getcwd()
    agent = None
    report = False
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
        elif a == "--report":
            report = True
        else:
            die("unknown argument: %s" % a)
        i += 1
    repo = os.path.abspath(repo)
    if not os.path.isdir(repo):
        die("repo not found: %s" % repo)
    paths = discover_agents(repo, agent)
    drift = []
    for p in paths:
        t0 = time.perf_counter()
        targets, expected = compute_expected(p)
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
            with open(dest, "r", encoding="utf-8", errors="replace") as fh:
                actual = fh.read()
            if actual != val:
                drift.append("%s/%s.md: content differs (内容不同)\n%s" % (
                    h, stem, unified_diff(val, actual, "%s (expected)" % dest, "%s (actual)" % dest)))
        if report:
            tokens = rendered_bytes // 4
            print("agent=%s time_ms=%d bytes=%d token_estimate=%d (估算值/estimate)" % (
                stem, elapsed_ms, rendered_bytes, tokens))
            if elapsed_ms >= 30000 or tokens >= 500:
                print("警告：考虑改为提交生成物（agent=%s）" % stem)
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
