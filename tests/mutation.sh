#!/usr/bin/env bash
# Quality gate 2: mutation testing strength of link.sh (lint + adapter areas)
# and memory-inject.sh (resolver core). Mutants are restricted to those areas;
# strength = killed / total (only syntactically valid mutants counted), must be > 60%.
# Killer test set: tests/test_ac36.sh ... tests/test_ac48.sh (uniform for both scripts).
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
LINK="$ROOT/skills/open-agent-creator/scripts/link.sh"
INJECT="$ROOT/skills/open-agent-creator/scripts/memory-inject.sh"
REAL_PYTHON3=$(command -v python3) || { echo "mutation: python3 not found" >&2; exit 1; }

BACKUP_LINK=$(mktemp "${TMPDIR:-/tmp}/link.sh.backup.XXXXXX")
BACKUP_INJECT=$(mktemp "${TMPDIR:-/tmp}/memory-inject.sh.backup.XXXXXX")
cp "$LINK" "$BACKUP_LINK"
cp "$INJECT" "$BACKUP_INJECT"

restore() {
  if [ -f "$BACKUP_LINK" ]; then
    cp "$BACKUP_LINK" "$LINK"
    rm -f "$BACKUP_LINK"
  fi
  if [ -f "$BACKUP_INJECT" ]; then
    cp "$BACKUP_INJECT" "$INJECT"
    rm -f "$BACKUP_INJECT"
  fi
}
trap restore EXIT INT TERM

"$REAL_PYTHON3" - "$LINK" "$BACKUP_LINK" "$INJECT" "$BACKUP_INJECT" "$ROOT/tests" <<'PY'
import ast
import os
import re
import subprocess
import sys

link_path, link_backup, inject_path, inject_backup, tests_dir = sys.argv[1:6]
TEST_TIMEOUT = 15

# Killer tests: test_ac36.sh ... test_ac48.sh (ac36-ac41 lint, ac42-ac46 adapters,
# ac47 docs, ac48 static quality-gate checks; none of them recurse into quality.sh).
KILLER_TEST_NUMS = list(range(36, 49))

# Short-circuit order only (same killer set for every mutant in a region).
ORDER_BY_REGION = {
    "link-lint": [36, 37, 38, 39, 40, 41, 43, 45, 42, 44, 46, 47, 48],
    "link-adapter": [43, 45, 44, 42, 46, 36, 37, 38, 39, 40, 41, 47, 48],
    "inject": [42, 43, 44, 45, 46, 36, 37, 38, 39, 40, 41, 47, 48],
}
for _region, _nums in ORDER_BY_REGION.items():
    if sorted(_nums) != KILLER_TEST_NUMS:
        sys.stderr.write("mutation: killer test order must cover test_ac36..test_ac48\n")
        sys.exit(1)
tests = {}
for _num in KILLER_TEST_NUMS:
    _path = os.path.join(tests_dir, "test_ac%d.sh" % _num)
    if not os.path.isfile(_path):
        sys.stderr.write("mutation: missing test %s\n" % _path)
        sys.exit(1)
    tests[_num] = _path


def load_script(path, name):
    with open(path, "r", encoding="utf-8") as fh:
        original = fh.read()
    lines = original.splitlines(keepends=True)
    start = None
    for i, line in enumerate(lines):
        if line.rstrip("\n") == "exec python3 - \"$@\" <<'PY'":
            start = i + 1
            break
    end = None
    if start is not None:
        for i in range(start, len(lines)):
            if lines[i].rstrip("\n") == "PY":
                end = i
                break
    if start is None or end is None:
        sys.stderr.write("mutation: cannot locate embedded python heredoc in %s\n" % path)
        sys.exit(1)
    prefix = "".join(lines[:start])
    script = "".join(lines[start:end])
    suffix = "".join(lines[end:])
    return {
        "name": name,
        "path": path,
        "original": original,
        "prefix": prefix,
        "script": script,
        "suffix": suffix,
        "lines": script.splitlines(keepends=True),
        "tree": ast.parse(script),
    }


def make_region(tree, target_funcs):
    func_ranges = [
        (node.lineno, node.end_lineno, node.name)
        for node in tree.body
        if isinstance(node, ast.FunctionDef) and node.name in target_funcs
    ]
    missing = target_funcs - {name for _, _, name in func_ranges}
    if missing:
        sys.stderr.write("mutation: target function(s) not found: %s\n" % ", ".join(sorted(missing)))
        sys.exit(1)

    def func_of(lineno):
        for lo, hi, name in func_ranges:
            if lo <= lineno <= hi:
                return name
        return None

    return func_of


def source_segment(script, node):
    return ast.get_source_segment(script, node)


def add_if_inversions(script, tree, func_of, selected, mutants, region):
    by_func = {}
    for node in sorted(
        [n for n in ast.walk(tree) if isinstance(n, ast.If) and func_of(n.lineno) is not None],
        key=lambda n: (n.lineno, n.col_offset),
    ):
        by_func.setdefault(func_of(node.lineno), []).append(node)
    for func, test_src, occurrence in selected:
        matches = [n for n in by_func.get(func, []) if source_segment(script, n.test) == test_src]
        if occurrence >= len(matches):
            sys.stderr.write("mutation: cannot find if-inversion target %s:%s\n" % (func, test_src))
            sys.exit(1)
        test = matches[occurrence].test
        if test.lineno != test.end_lineno:
            continue
        mutants.append((
            "invert condition: %s: %s" % (func, test_src),
            region,
            (test.lineno, test.col_offset, test.end_lineno, test.end_col_offset,
             "not (%s)" % test_src),
        ))


def add_branch_deletions(script, tree, func_of, selected, mutants, region):
    for func, test_src, occurrence in selected:
        matches = [
            n for n in sorted(
                [m for m in ast.walk(tree)
                 if isinstance(m, ast.If) and func_of(m.lineno) == func],
                key=lambda m: (m.lineno, m.col_offset),
            )
            if source_segment(script, n.test) == test_src
        ]
        if occurrence >= len(matches):
            sys.stderr.write("mutation: cannot find branch-deletion target %s:%s\n" % (func, test_src))
            sys.exit(1)
        node = matches[occurrence]
        mutants.append((
            "delete branch: %s: %s" % (func, test_src),
            region,
            (node.lineno, node.col_offset, node.end_lineno, node.end_col_offset, "pass"),
        ))


def add_eq_swaps(script, tree, func_of, mutants, region):
    lines = script.splitlines(keepends=True)
    for node in sorted(
        [n for n in ast.walk(tree)
         if isinstance(n, ast.Compare) and func_of(n.lineno) is not None
         and len(n.ops) == 1 and isinstance(n.ops[0], (ast.Eq, ast.NotEq))],
        key=lambda n: (n.lineno, n.col_offset),
    ):
        left = node.left
        comp = node.comparators[0]
        if left.end_lineno != comp.lineno:
            continue
        raw_line = lines[left.end_lineno - 1].encode("utf-8")
        between = raw_line[left.end_col_offset:comp.col_offset].decode("utf-8")
        if "==" in between:
            swapped = between.replace("==", "!=", 1)
        elif "!=" in between:
            swapped = between.replace("!=", "==", 1)
        else:
            continue
        seg = source_segment(script, node)
        mutants.append((
            "swap operator: %s: %s" % (func_of(node.lineno), seg),
            region,
            (left.end_lineno, left.end_col_offset, comp.lineno, comp.col_offset, swapped),
        ))


def add_literal_mutations(script, tree, func_of, mutants, region,
                          exact_rules, sub_rules):
    # exact_rules: (func_or_None, old_value, new_value)
    # sub_rules:   (func_or_None, old_substr, new_substr)
    # Each rule contributes at most one mutant (first matching occurrence) to
    # keep the mutant count bounded; use the returned count for reporting.
    used_exact = set()
    used_sub = set()
    for node in sorted(
        [n for n in ast.walk(tree)
         if isinstance(n, ast.Constant) and isinstance(n.value, str)
         and func_of(n.lineno) is not None],
        key=lambda n: (n.lineno, n.col_offset),
    ):
        func = func_of(node.lineno)
        value = node.value
        for idx, (scope, old, new) in enumerate(exact_rules):
            if idx in used_exact:
                continue
            if scope is not None and scope != func:
                continue
            if value != old:
                continue
            used_exact.add(idx)
            mutants.append((
                'string literal "%s" -> "%s": %s' % (old, new, func),
                region,
                (node.lineno, node.col_offset, node.end_lineno, node.end_col_offset, repr(new)),
            ))
        for idx, (scope, old_sub, new_sub) in enumerate(sub_rules):
            if idx in used_sub:
                continue
            if scope is not None and scope != func:
                continue
            if old_sub not in value:
                continue
            used_sub.add(idx)
            new_value = value.replace(old_sub, new_sub)
            mutants.append((
                'string replace "%s" -> "%s": %s' % (old_sub, new_sub, func),
                region,
                (node.lineno, node.col_offset, node.end_lineno, node.end_col_offset,
                 repr(new_value)),
            ))


def add_const_assign_mutations(script, tree, mutants, region, replacements):
    # replacements: {const_name: new_literal_source}
    for node in tree.body:
        if not (isinstance(node, ast.Assign) and len(node.targets) == 1):
            continue
        target = node.targets[0]
        if not isinstance(target, ast.Name) or target.id not in replacements:
            continue
        mutants.append((
            "constant %s -> %s" % (target.id, replacements[target.id]),
            region,
            (node.lineno, node.col_offset, node.end_lineno, node.end_col_offset,
             "%s = %s" % (target.id, replacements[target.id])),
        ))


# ---------------------------------------------------------------------------
# link.sh mutants
# ---------------------------------------------------------------------------
link = load_script(link_path, "link.sh")
LINK_LINT_FUNCS = {
    "fm_value_text",
    "parse_memory_map",
    "strict_frontmatter_violation",
    "lint_canonical",
    "lint_claude_target",
    "parse_opencode_tools_reason",
    "lint_opencode_target",
    "do_lint",
}
LINK_ADAPTER_FUNCS = {
    "resolver_path",
    "claude_settings_path",
    "opencode_plugin_path",
    "opencode_plugin_content",
    "canonical_claude_entry",
    "build_claude_settings",
    "render_resolver",
    "render_opencode_plugin",
    "write_claude_settings",
    "managed_claude_items",
    "load_claude_settings",
    "json_text",
    "check_resolver",
    "check_claude_hook",
    "check_opencode_plugin",
}

link_mutants = []

# --- lint area: conditions ---
lint_func_of = make_region(link["tree"], LINK_LINT_FUNCS)
SELECTED_LINT_IF_INVERSIONS = [
    ("parse_memory_map", 'not (s.startswith("{") and s.endswith("}"))', 0),
    ("strict_frontmatter_violation", 'not lines or lines[0].strip() != "---"', 0),
    ("strict_frontmatter_violation", 'lines[i].strip() == "---"', 0),
    ("strict_frontmatter_violation", 'not raw.strip() or raw.strip().startswith("#")', 0),
    ("strict_frontmatter_violation", "not m", 0),
    ("lint_canonical", '"tools" in fm', 0),
    ("lint_canonical", 're.search(r"[A-Z]", raw)', 0),
    ("lint_canonical", r're.search(r"\binherit\b", raw)', 0),
    ("lint_canonical", "reasons", 0),
    ("lint_canonical", '"permission" in fm', 0),
    ("lint_canonical", '"memory" in fm', 0),
    ("lint_canonical", "mem is None", 0),
    ("lint_claude_target", "reason", 0),
    ("lint_claude_target", "unknown", 0),
    ("lint_claude_target", "reasons", 0),
    ("parse_opencode_tools_reason", 'not (raw.startswith("{") and raw.endswith("}"))', 0),
    ("parse_opencode_tools_reason", "not k.strip()", 0),
    ("lint_opencode_target", "strict_reason", 0),
    ("lint_opencode_target", "key not in OPENCODE_TARGET_KEYS", 0),
    ("do_lint", "os.path.isfile(claude_path)", 0),
    ("do_lint", "os.path.isfile(opencode_path)", 0),
]
add_if_inversions(link["script"], link["tree"], lint_func_of,
                  SELECTED_LINT_IF_INVERSIONS, link_mutants, "link-lint")
add_eq_swaps(link["script"], link["tree"], lint_func_of, link_mutants, "link-lint")

# --- lint area: rule numbers, keyword constants, boundary sets (unchanged) ---
RULE_RE = re.compile(r"(lint violation: %s: )(\d+)(:)")
KEYWORD_REPLACEMENTS = {"project": "user", "subagent": "primary"}
for node in sorted(
    [n for n in ast.walk(link["tree"])
     if isinstance(n, ast.Constant) and isinstance(n.value, str)
     and lint_func_of(n.lineno) is not None],
    key=lambda n: (n.lineno, n.col_offset),
):
    if node.lineno != node.end_lineno:
        continue
    seg = source_segment(link["script"], node)
    m = RULE_RE.search(seg)
    if m:
        new_seg = RULE_RE.sub(
            lambda mm: mm.group(1) + str(int(mm.group(2)) + 1) + mm.group(3),
            seg, count=1)
        link_mutants.append((
            "rule number %s -> %s: %s" % (m.group(2), int(m.group(2)) + 1, lint_func_of(node.lineno)),
            "link-lint",
            (node.lineno, node.col_offset, node.end_lineno, node.end_col_offset, new_seg),
        ))
        continue
    if node.value in KEYWORD_REPLACEMENTS:
        replacement = KEYWORD_REPLACEMENTS[node.value]
        new_seg = seg.replace(node.value, replacement)
        link_mutants.append((
            'keyword "%s" -> "%s": %s' % (node.value, replacement, lint_func_of(node.lineno)),
            "link-lint",
            (node.lineno, node.col_offset, node.end_lineno, node.end_col_offset, new_seg),
        ))

const_assigns = {}
for node in link["tree"].body:
    if isinstance(node, ast.Assign) and len(node.targets) == 1:
        target = node.targets[0]
        if isinstance(target, ast.Name) and target.id in ("CLAUDE_TARGET_KEYS", "OPENCODE_TARGET_KEYS"):
            const_assigns[target.id] = node
SET_ADDITIONS = {
    "CLAUDE_TARGET_KEYS": ["hooks", "memory"],
    "OPENCODE_TARGET_KEYS": ["targets", "permission"],
}
SET_REMOVALS = {
    "CLAUDE_TARGET_KEYS": ["name", "model"],
    "OPENCODE_TARGET_KEYS": ["name", "model"],
}
for const_name in ("CLAUDE_TARGET_KEYS", "OPENCODE_TARGET_KEYS"):
    assign = const_assigns.get(const_name)
    if assign is None:
        sys.stderr.write("mutation: missing constant %s\n" % const_name)
        sys.exit(1)
    keys = [elt.value for elt in assign.value.elts]
    for removed in SET_REMOVALS[const_name]:
        new_keys = [k for k in keys if k != removed]
        if len(new_keys) == len(keys):
            continue
        replacement = "%s = {%s}" % (const_name, ", ".join('"%s"' % k for k in new_keys))
        link_mutants.append((
            "remove %s key: %s" % (const_name, removed),
            "link-lint",
            (assign.lineno, assign.col_offset, assign.end_lineno, assign.end_col_offset, replacement),
        ))
    for added in SET_ADDITIONS[const_name]:
        new_keys = keys + [added]
        replacement = "%s = {%s}" % (const_name, ", ".join('"%s"' % k for k in new_keys))
        link_mutants.append((
            "add %s key: %s" % (const_name, added),
            "link-lint",
            (assign.lineno, assign.col_offset, assign.end_lineno, assign.end_col_offset, replacement),
        ))

for node in ast.walk(link["tree"]):
    if isinstance(node, ast.Tuple) and lint_func_of(node.lineno) == "parse_opencode_tools_reason":
        try:
            values = ast.literal_eval(node)
        except (ValueError, SyntaxError):
            continue
        if values == ("true", "false") and node.lineno == node.end_lineno:
            link_mutants.append((
                'remove "false" from allowed bool values: parse_opencode_tools_reason',
                "link-lint",
                (node.lineno, node.col_offset, node.end_lineno, node.end_col_offset, '("true",)'),
            ))

# --- adapter area: conditions ---
adapter_func_of = make_region(link["tree"], LINK_ADAPTER_FUNCS)
SELECTED_ADAPTER_IF_INVERSIONS = [
    ("build_claude_settings", "os.path.isfile(path)", 0),
    ("build_claude_settings", "not isinstance(data, dict)", 0),
    ("build_claude_settings", '"hooks" not in data', 0),
    ("build_claude_settings", '"SubagentStart" not in hooks', 0),
    ("build_claude_settings", "not isinstance(entry, dict)", 0),
    ("build_claude_settings", "len(kept) != len(nested)", 0),
    ("build_claude_settings", "not kept", 0),
    ("render_resolver", "not os.path.isfile(src)", 0),
    ("load_claude_settings", "not os.path.isfile(path)", 0),
    ("check_resolver", "needed", 0),
    ("check_resolver", "not os.path.lexists(path)", 0),
    ("check_resolver", '"claude" in repo_targets or "opencode" in repo_targets', 0),
    ("check_claude_hook", '"claude" not in selected_targets and "claude" in repo_targets', 0),
    ("check_claude_hook", "loaded is None", 0),
    ("check_claude_hook", "len(managed) > 1", 0),
    ("check_claude_hook", "entry != canon", 0),
    ("check_opencode_plugin", '"opencode" in selected_targets', 0),
    ("check_opencode_plugin", '"opencode" in repo_targets', 0),
]
add_if_inversions(link["script"], link["tree"], adapter_func_of,
                  SELECTED_ADAPTER_IF_INVERSIONS, link_mutants, "link-adapter")
add_eq_swaps(link["script"], link["tree"], adapter_func_of, link_mutants, "link-adapter")

SELECTED_ADAPTER_BRANCH_DELETIONS = [
    ("build_claude_settings", "not isinstance(entry, dict)", 0),
    ("check_claude_hook", "len(managed) > 1", 0),
    ("check_opencode_plugin", "actual != expected", 0),
]
add_branch_deletions(link["script"], link["tree"], adapter_func_of,
                     SELECTED_ADAPTER_BRANCH_DELETIONS, link_mutants, "link-adapter")

LINK_ADAPTER_EXACT_RULES = [
    (None, "hooks", "hooksX"),
    (None, "SubagentStart", "SubagentStartX"),
    (None, "matcher", "matcherX"),
    (None, ".*", ".+"),
    (None, "type", "typeX"),
    (None, "command", "commandX"),
    (None, ".config/open-agent-creator/memory-inject.sh",
     ".config/open-agent-creator/memory-inject-x.sh"),
    (None, ".config/opencode/plugins/open-agent-memory.js",
     ".config/opencode/plugins/open-agent-memory-x.js"),
    (None, 'bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook',
     'bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format text'),
    (None, ".claude", ".claudeX"),
    (None, "settings.json", "settingsX.json"),
]
LINK_ADAPTER_SUB_RULES = [
    (None, "missing", "gone"),
    (None, "content differs", "different content"),
    (None, "extra", "unexpected"),
    ("opencode_plugin_content", '"bash"', '"sh"'),
]
add_literal_mutations(link["script"], link["tree"], adapter_func_of, link_mutants,
                      "link-adapter", LINK_ADAPTER_EXACT_RULES, LINK_ADAPTER_SUB_RULES)

# Permission bits for the rendered resolver copy (0o755 -> 0o644).
for node in ast.walk(link["tree"]):
    if (isinstance(node, ast.Constant) and isinstance(node.value, int)
            and not isinstance(node.value, bool) and node.value == 0o755
            and adapter_func_of(node.lineno) is not None):
        seg = source_segment(link["script"], node)
        link_mutants.append((
            "resolver copy mode 0o755 -> 0o644: %s" % adapter_func_of(node.lineno),
            "link-adapter",
            (node.lineno, node.col_offset, node.end_lineno, node.end_col_offset, "0o644"),
        ))

# ---------------------------------------------------------------------------
# memory-inject.sh mutants
# ---------------------------------------------------------------------------
inject = load_script(inject_path, "memory-inject.sh")
INJECT_FUNCS = {
    "die",
    "parse_args",
    "agent_name_invalid",
    "validate_agent",
    "pi_project_root_from_cwd",
    "map_worktree",
    "resolve_root",
    "memory_path",
    "read_limited",
    "run_text",
    "read_hook_stdin",
    "hook_mode_requested",
    "run_claude_hook",
    "main",
}
inject_func_of = make_region(inject["tree"], INJECT_FUNCS)
inject_mutants = []

SELECTED_INJECT_IF_INVERSIONS = [
    ("parse_args", "i + 1 >= len(argv)", 0),
    ("agent_name_invalid", "not agent", 0),
    ("agent_name_invalid", r'"/" in agent or "\\" in agent', 0),
    ("agent_name_invalid", 'agent in (".", "..")', 0),
    ("agent_name_invalid", 'agent.startswith("~")', 0),
    ("validate_agent", "bad is not None", 0),
    ("pi_project_root_from_cwd", "os.path.realpath(cur) == home_real", 0),
    ("pi_project_root_from_cwd",
     'os.path.isdir(os.path.join(cur, ".pi")) or os.path.isdir(os.path.join(cur, ".agents"))', 0),
    ("pi_project_root_from_cwd", 'os.path.exists(os.path.join(gcur, ".git"))', 0),
    ("map_worktree", '"/worktrees/" not in gitdir', 0),
    ("map_worktree", 'os.path.basename(os.path.dirname(gitdir)) != "worktrees"', 0),
    ("map_worktree",
     'os.path.basename(common) != ".git" or not os.path.isdir(common) or os.path.islink(common)', 0),
    ("resolve_root", "root is None", 0),
    ("memory_path", "os.path.islink(path)", 0),
    ("read_limited", "len(out) >= MAX_LINES", 0),
    ("read_limited", "total + len(line) > MAX_BYTES", 0),
    ("run_text", "agent is None", 0),
    ("run_text", "not os.path.isdir(cwd)", 0),
    ("run_text", "body", 0),
    ("read_hook_stdin", "not val", 0),
    ("run_claude_hook", "not raw", 0),
    ("run_claude_hook", "not isinstance(payload, dict)", 0),
    ("run_claude_hook", "agent_name_invalid(agent) is not None", 0),
    ("run_claude_hook", "not body", 0),
    ("hook_mode_requested",
     'arg == "--format" and i + 1 < len(argv) and argv[i + 1] == "claude-hook"', 0),
    ("main", "hook_mode_requested(argv)", 0),
    ("main", 'fmt == "text"', 0),
]
add_if_inversions(inject["script"], inject["tree"], inject_func_of,
                  SELECTED_INJECT_IF_INVERSIONS, inject_mutants, "inject")

SELECTED_INJECT_BRANCH_DELETIONS = [
    ("agent_name_invalid", r'"/" in agent or "\\" in agent', 0),
    ("read_limited", "len(out) >= MAX_LINES", 0),
    ("run_claude_hook", "agent_name_invalid(agent) is not None", 0),
]
add_branch_deletions(inject["script"], inject["tree"], inject_func_of,
                     SELECTED_INJECT_BRANCH_DELETIONS, inject_mutants, "inject")

INJECT_EXACT_RULES = [
    (None, "--agent", "--agentx"),
    (None, "--cwd", "--cwdx"),
    ("parse_args", "--format", "--formatx"),
    (None, "text", "textx"),
    (None, "MEMORY.md", "MEMORY.txt"),
    (None, ".pi", ".pix"),
    (None, ".git", ".gitx"),
    (None, "/worktrees/", "/worktreesx/"),
    (None, "agent_type", "agentType"),
    (None, "cwd", "cwdx"),
    (None, "hookSpecificOutput", "hookSpecificOutputX"),
    (None, "additionalContext", "additionalContextX"),
    (None, "SubagentStart", "SubagentStartX"),
    (None, "error: %s\n", "err: %s\n"),
]
add_literal_mutations(inject["script"], inject["tree"], inject_func_of, inject_mutants,
                      "inject", INJECT_EXACT_RULES, [])
add_const_assign_mutations(inject["script"], inject["tree"], inject_mutants, "inject", {
    "EXIT_USAGE": "3",
    "MAX_LINES": "201",
    "MAX_BYTES": "8192",
})

# ---------------------------------------------------------------------------
# Apply, validate, run
# ---------------------------------------------------------------------------
SCRIPT_DATA = {
    "link.sh": link,
    "memory-inject.sh": inject,
}


def apply_edit(lines, edit):
    start_line, start_col, end_line, end_col, replacement = edit
    rep_bytes = replacement.encode("utf-8")
    if start_line == end_line:
        raw = lines[start_line - 1].encode("utf-8")
        new_line = raw[:start_col] + rep_bytes + raw[end_col:]
        return "".join(lines[:start_line - 1] + [new_line.decode("utf-8")] + lines[start_line:])
    first = lines[start_line - 1].encode("utf-8")[:start_col]
    last = lines[end_line - 1].encode("utf-8")[end_col:]
    new_block = (first + rep_bytes + last).decode("utf-8")
    return "".join(lines[:start_line - 1] + [new_block] + lines[end_line:])


all_mutants = [("link.sh",) + m for m in link_mutants] + [("memory-inject.sh",) + m for m in inject_mutants]
seen = set()
valid_mutants = []
for script_name, desc, region, edit in all_mutants:
    key = (script_name, edit)
    if key in seen:
        continue
    seen.add(key)
    data = SCRIPT_DATA[script_name]
    try:
        new_script = apply_edit(data["lines"], edit)
    except (IndexError, UnicodeDecodeError):
        continue
    if new_script == data["script"]:
        continue
    try:
        ast.parse(new_script)
    except SyntaxError:
        continue
    valid_mutants.append((script_name, desc, region, new_script))

total = len(valid_mutants)
killed = 0
per_script = {name: [0, 0] for name in SCRIPT_DATA}
survivors = []

for script_name, desc, region, mutated_script in valid_mutants:
    data = SCRIPT_DATA[script_name]
    mutated_full = data["prefix"] + mutated_script + data["suffix"]
    per_script[script_name][1] += 1
    is_killed = False
    try:
        with open(data["path"], "w", encoding="utf-8") as fh:
            fh.write(mutated_full)
        for num in ORDER_BY_REGION[region]:
            test = tests[num]
            try:
                proc = subprocess.run(
                    ["bash", test],
                    cwd=os.path.dirname(tests_dir),
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    timeout=TEST_TIMEOUT,
                )
            except subprocess.TimeoutExpired:
                is_killed = True
                break
            if proc.returncode != 0:
                is_killed = True
                break
    finally:
        with open(data["path"], "w", encoding="utf-8") as fh:
            fh.write(data["original"])
    if is_killed:
        killed += 1
        per_script[script_name][0] += 1
    else:
        survivors.append("%s: %s" % (script_name, desc))

# Final integrity check: both scripts must match their backups exactly.
for data, backup_path in ((link, link_backup), (inject, inject_backup)):
    with open(backup_path, "r", encoding="utf-8") as fh:
        backup_text = fh.read()
    if backup_text != data["original"]:
        sys.stderr.write("mutation: %s backup mismatch\n" % data["name"])
        sys.exit(1)
    with open(data["path"], "r", encoding="utf-8") as fh:
        current = fh.read()
    if current != data["original"]:
        with open(data["path"], "w", encoding="utf-8") as fh:
            fh.write(data["original"])
        sys.stderr.write("mutation: %s was not restored; restored from memory\n" % data["name"])
        sys.exit(1)

for name in ("link.sh", "memory-inject.sh"):
    k, t = per_script[name]
    print("mutation: %s killed=%d/%d" % (name, k, t))

strength = (100.0 * killed / total) if total else 0.0
print("mutation: total=%d killed=%d strength=%.1f%%" % (total, killed, strength))
if survivors:
    print("mutation: surviving mutants:")
    for desc in survivors:
        print("  - %s" % desc)
if total == 0 or killed * 100 <= 60 * total:
    print("mutation: below threshold (> 60%% required)")
    sys.exit(1)
PY
rc=$?
restore
trap - EXIT INT TERM
exit "$rc"
