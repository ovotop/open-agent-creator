#!/usr/bin/env bash
# Quality gate 2: mutation testing strength of the lint implementation in link.sh.
# Mutants are restricted to the lint-area functions added by the lint change;
# strength = killed / total (only syntactically valid mutants counted), must be > 60%.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
LINK="$ROOT/skills/open-agent-creator/scripts/link.sh"
REAL_PYTHON3=$(command -v python3) || { echo "mutation: python3 not found" >&2; exit 1; }

BACKUP=$(mktemp "${TMPDIR:-/tmp}/link.sh.backup.XXXXXX")
cp "$LINK" "$BACKUP"

restore() {
  if [ -f "$BACKUP" ]; then
    cp "$BACKUP" "$LINK"
    rm -f "$BACKUP"
  fi
}
trap restore EXIT INT TERM

"$REAL_PYTHON3" - "$LINK" "$BACKUP" "$ROOT/tests" <<'PY'
import ast
import os
import re
import subprocess
import sys

link_path, backup_path, tests_dir = sys.argv[1], sys.argv[2], sys.argv[3]
TEST_TIMEOUT = 15

with open(link_path, "r", encoding="utf-8") as fh:
    original_link = fh.read()
link_lines = original_link.splitlines(keepends=True)

# Locate link.sh's embedded Python heredoc.
start = None
for i, line in enumerate(link_lines):
    if line.rstrip("\n") == "exec python3 - \"$@\" <<'PY'":
        start = i + 1
        break
end = None
if start is not None:
    for i in range(start, len(link_lines)):
        if link_lines[i].rstrip("\n") == "PY":
            end = i
            break
if start is None or end is None:
    sys.stderr.write("mutation: cannot locate embedded python heredoc in %s\n" % link_path)
    sys.exit(1)

prefix = "".join(link_lines[:start])
script = "".join(link_lines[start:end])
suffix = "".join(link_lines[end:])
script_lines = script.splitlines(keepends=True)
tree = ast.parse(script)

TARGET_FUNCS = {
    "fm_value_text",
    "parse_memory_map",
    "strict_frontmatter_violation",
    "lint_canonical",
    "lint_claude_target",
    "parse_opencode_tools_reason",
    "lint_opencode_target",
    "do_lint",
}
TARGET_CONSTS = {"CLAUDE_TARGET_KEYS", "OPENCODE_TARGET_KEYS"}

func_ranges = [
    (node.lineno, node.end_lineno, node.name)
    for node in tree.body
    if isinstance(node, ast.FunctionDef) and node.name in TARGET_FUNCS
]
const_assigns = {}
for node in tree.body:
    if isinstance(node, ast.Assign) and len(node.targets) == 1:
        target = node.targets[0]
        if isinstance(target, ast.Name) and target.id in TARGET_CONSTS:
            const_assigns[target.id] = node


def func_of(lineno):
    for lo, hi, name in func_ranges:
        if lo <= lineno <= hi:
            return name
    return None


def in_lint_region(node):
    return func_of(getattr(node, "lineno", 0)) is not None


def source_segment(node):
    return ast.get_source_segment(script, node)


# Condition inversions: a curated, deterministic subset covering each lint function.
SELECTED_IF_INVERSIONS = [
    ("parse_memory_map", 'not (s.startswith("{") and s.endswith("}"))', 0),
    ("strict_frontmatter_violation", 'not lines or lines[0].strip() != "---"', 0),
    ("strict_frontmatter_violation", 'lines[i].strip() == "---"', 0),
    ("strict_frontmatter_violation", 'not raw.strip() or raw.strip().startswith("#")', 0),
    ("strict_frontmatter_violation", "not m", 0),
    ("lint_canonical", '"tools" in fm', 0),
    ("lint_canonical", 're.search(r"[A-Z]", raw)', 0),
    ("lint_canonical", 're.search(r"\\binherit\\b", raw)', 0),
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

KEYWORD_REPLACEMENTS = {"project": "user", "subagent": "primary"}
SET_ADDITIONS = {
    "CLAUDE_TARGET_KEYS": ["hooks", "memory"],
    "OPENCODE_TARGET_KEYS": ["targets", "permission"],
}
SET_REMOVALS = {
    "CLAUDE_TARGET_KEYS": ["name", "model"],
    "OPENCODE_TARGET_KEYS": ["name", "model"],
}

# Each mutant: (description, lineno, col_start, col_end, replacement).
# Positions are UTF-8 byte offsets within the script line (ast convention).
mutants = []

# --- 1. Condition inversion (selected `if` tests) ---
if_nodes = [
    node for node in ast.walk(tree)
    if isinstance(node, ast.If) and in_lint_region(node)
]
by_func = {}
for node in sorted(if_nodes, key=lambda n: (n.lineno, n.col_offset)):
    func = func_of(node.lineno)
    by_func.setdefault(func, []).append(node)

for func, test_src, occurrence in SELECTED_IF_INVERSIONS:
    matches = [n for n in by_func.get(func, []) if source_segment(n.test) == test_src]
    if occurrence >= len(matches):
        sys.stderr.write("mutation: cannot find if-inversion target %s:%s\n" % (func, test_src))
        sys.exit(1)
    node = matches[occurrence]
    test = node.test
    if test.lineno != test.end_lineno:
        continue
    mutants.append((
        "invert condition: %s: %s" % (func, test_src),
        test.lineno,
        test.col_offset,
        test.end_col_offset,
        "not (%s)" % test_src,
    ))

# --- 2. `==` / `!=` swap (all single-operator equality comparisons in lint area) ---
for node in sorted(
    [n for n in ast.walk(tree)
     if isinstance(n, ast.Compare) and in_lint_region(n)
     and len(n.ops) == 1 and isinstance(n.ops[0], (ast.Eq, ast.NotEq))],
    key=lambda n: (n.lineno, n.col_offset),
):
    left = node.left
    comp = node.comparators[0]
    if left.end_lineno != comp.lineno:
        continue
    raw_line = script_lines[left.end_lineno - 1].encode("utf-8")
    between = raw_line[left.end_col_offset:comp.col_offset].decode("utf-8")
    if "==" in between:
        swapped = between.replace("==", "!=", 1)
    elif "!=" in between:
        swapped = between.replace("!=", "==", 1)
    else:
        continue
    seg = source_segment(node)
    mutants.append((
        "swap operator: %s: %s" % (func_of(node.lineno), seg),
        left.end_lineno,
        left.end_col_offset,
        comp.col_offset,
        swapped,
    ))

# --- 3. Rule number and keyword constant replacement (lint area only) ---
RULE_RE = re.compile(r"(lint violation: %s: )(\d+)(:)")
for node in sorted(
    [n for n in ast.walk(tree)
     if isinstance(n, ast.Constant) and isinstance(n.value, str) and in_lint_region(n)],
    key=lambda n: (n.lineno, n.col_offset),
):
    if node.lineno != node.end_lineno:
        continue
    seg = source_segment(node)
    m = RULE_RE.search(seg)
    if m:
        new_seg = RULE_RE.sub(
            lambda mm: mm.group(1) + str(int(mm.group(2)) + 1) + mm.group(3),
            seg, count=1)
        mutants.append((
            "rule number %s -> %s: %s" % (m.group(2), int(m.group(2)) + 1, func_of(node.lineno)),
            node.lineno,
            node.col_offset,
            node.end_col_offset,
            new_seg,
        ))
        continue
    if node.value in KEYWORD_REPLACEMENTS:
        replacement = KEYWORD_REPLACEMENTS[node.value]
        new_seg = seg.replace(node.value, replacement)
        mutants.append((
            'keyword "%s" -> "%s": %s' % (node.value, replacement, func_of(node.lineno)),
            node.lineno,
            node.col_offset,
            node.end_col_offset,
            new_seg,
        ))

# --- 4. Boundary set add/remove one key ---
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
        replacement = "%s = {%s}" % (
            const_name, ", ".join('"%s"' % k for k in new_keys))
        mutants.append((
            "remove %s key: %s" % (const_name, removed),
            assign.lineno,
            assign.col_offset,
            assign.end_col_offset,
            replacement,
        ))
    for added in SET_ADDITIONS[const_name]:
        new_keys = keys + [added]
        replacement = "%s = {%s}" % (
            const_name, ", ".join('"%s"' % k for k in new_keys))
        mutants.append((
            "add %s key: %s" % (const_name, added),
            assign.lineno,
            assign.col_offset,
            assign.end_col_offset,
            replacement,
        ))

# Boundary set in parse_opencode_tools_reason: drop "false" from the allowed bool values.
for node in ast.walk(tree):
    if isinstance(node, ast.Tuple) and func_of(node.lineno) == "parse_opencode_tools_reason":
        try:
            values = ast.literal_eval(node)
        except (ValueError, SyntaxError):
            continue
        if values == ("true", "false"):
            mutants.append((
                'remove "false" from allowed bool values: parse_opencode_tools_reason',
                node.lineno,
                node.col_offset,
                node.end_col_offset,
                '("true",)',
            ))

# Deduplicate and apply edits, validating syntax with ast.parse.
seen = set()
valid_mutants = []
for desc, lineno, col_start, col_end, replacement in mutants:
    key = (lineno, col_start, col_end, replacement)
    if key in seen:
        continue
    seen.add(key)
    line_bytes = script_lines[lineno - 1].encode("utf-8")
    new_line_bytes = line_bytes[:col_start] + replacement.encode("utf-8") + line_bytes[col_end:]
    new_script = "".join(
        (new_line_bytes.decode("utf-8") if i == lineno - 1 else script_lines[i])
        for i in range(len(script_lines))
    )
    if new_script == script:
        continue
    try:
        ast.parse(new_script)
    except SyntaxError:
        continue
    valid_mutants.append((desc, new_script))

tests = [os.path.join(tests_dir, "test_ac%d.sh" % n) for n in range(36, 42)]
for test in tests:
    if not os.path.isfile(test):
        sys.stderr.write("mutation: missing test %s\n" % test)
        sys.exit(1)

total = len(valid_mutants)
killed = 0
survivors = []


def restore_link():
    with open(link_path, "w", encoding="utf-8") as fh:
        fh.write(original_link)


for desc, mutated_script in valid_mutants:
    mutated_link = prefix + mutated_script + suffix
    is_killed = False
    try:
        with open(link_path, "w", encoding="utf-8") as fh:
            fh.write(mutated_link)
        for test in tests:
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
        restore_link()
    if is_killed:
        killed += 1
    else:
        survivors.append(desc)

# Final integrity check: link.sh must match the backup exactly.
with open(backup_path, "r", encoding="utf-8") as fh:
    if fh.read() != original_link:
        sys.stderr.write("mutation: backup mismatch\n")
        sys.exit(1)
with open(link_path, "r", encoding="utf-8") as fh:
    if fh.read() != original_link:
        restore_link()
        sys.stderr.write("mutation: link.sh was not restored; restored from memory\n")
        sys.exit(1)

strength = (100.0 * killed / total) if total else 0.0
print("mutation: total=%d killed=%d strength=%.1f%%" % (total, killed, strength))
if total == 0 or killed * 100 <= 60 * total:
    print("mutation: below threshold (> 60% required); surviving mutants:")
    for desc in survivors:
        print("  - %s" % desc)
    sys.exit(1)
PY
rc=$?
restore
trap - EXIT INT TERM
exit "$rc"
