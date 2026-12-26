#!/usr/bin/env bash
# Quality gate 1: line coverage of the embedded Python in link.sh and
# memory-inject.sh (combined must be > 80%, and each script must be covered).
# Zero third-party deps: uses only the Python stdlib trace module.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
LINK="$ROOT/skills/open-agent-creator/scripts/link.sh"
INJECT="$ROOT/skills/open-agent-creator/scripts/memory-inject.sh"
REAL_PYTHON3=$(command -v python3) || { echo "coverage: python3 not found" >&2; exit 1; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/agent-coverage.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin" "$TMP/tools" "$TMP/link" "$TMP/inject" "$TMP/cover-link" "$TMP/cover-inject"

# Extract a script's embedded Python heredoc, its line offset and content hash.
extract_script() {
  python3 - "$1" "$2" <<'PY'
import hashlib
import os
import sys

script_file, outdir = sys.argv[1], sys.argv[2]
with open(script_file, "r", encoding="utf-8") as fh:
    lines = fh.read().splitlines(keepends=True)
start = None
for i, line in enumerate(lines):
    if line.rstrip("\n") == "exec python3 - \"$@\" <<'PY'":
        start = i + 1
        break
if start is None:
    sys.stderr.write("coverage: cannot find embedded python heredoc in %s\n" % script_file)
    sys.exit(1)
end = None
for i in range(start, len(lines)):
    if lines[i].rstrip("\n") == "PY":
        end = i
        break
if end is None:
    sys.stderr.write("coverage: unterminated python heredoc in %s\n" % script_file)
    sys.exit(1)
script = "".join(lines[start:end])
with open(os.path.join(outdir, "script.py"), "w", encoding="utf-8") as fh:
    fh.write(script)
with open(os.path.join(outdir, "offset"), "w", encoding="utf-8") as fh:
    fh.write(str(start))
with open(os.path.join(outdir, "hash"), "w", encoding="utf-8") as fh:
    fh.write(hashlib.sha256(script.encode("utf-8")).hexdigest())
PY
}

extract_script "$LINK" "$TMP/link" || exit 1
extract_script "$INJECT" "$TMP/inject" || exit 1

# python3 shim: only link.sh's and memory-inject.sh's embedded Python scripts
# are traced (matched by content hash, so rendered resolver copies are covered
# too); everything else is passed through to the real interpreter unchanged.
{
  printf '#!%s\n' "$REAL_PYTHON3"
  cat <<'PY'
import hashlib
import os
import subprocess
import sys

real = os.environ["COV_REAL_PYTHON3"]
argv = sys.argv[1:]

# Only `python3 - ...` (script on stdin) can be a heredoc invocation.
if not argv or argv[0] != "-":
    os.execv(real, [real] + argv)

data = sys.stdin.buffer.read()
digest = hashlib.sha256(data).hexdigest()
if digest == os.environ["COV_LINK_HASH"]:
    script = os.environ["COV_LINK_SCRIPT"]
    counts = os.environ["COV_LINK_COUNTS"]
    cover = os.environ["COV_LINK_COVER_DIR"]
elif digest == os.environ["COV_INJECT_HASH"]:
    script = os.environ["COV_INJECT_SCRIPT"]
    counts = os.environ["COV_INJECT_COUNTS"]
    cover = os.environ["COV_INJECT_COVER_DIR"]
else:
    sys.exit(subprocess.run([real] + argv, input=data).returncode)

with open(script, "wb") as fh:
    fh.write(data)
os.execv(real, [
    real,
    os.environ["COV_RUNNER"],
    script,
    counts,
    cover,
] + argv[1:])
PY
} > "$TMP/bin/python3"
chmod +x "$TMP/bin/python3"

# Trace runner: runs the script under trace.Trace (count=1, trace=0), merges
# counts through infile/outfile and preserves the script's exit code.
cat > "$TMP/tools/runner.py" <<'PY'
import os
import sys
import trace

script_path = sys.argv[1]
counts_file = sys.argv[2]
cover_dir = sys.argv[3]
sys.argv = [script_path] + sys.argv[4:]

tracer = trace.Trace(
    count=1,
    trace=0,
    ignoredirs=[sys.prefix, sys.exec_prefix, sys.base_prefix, sys.base_exec_prefix],
    infile=counts_file if os.path.exists(counts_file) else None,
    outfile=counts_file,
)


def run():
    with open(script_path, "r", encoding="utf-8") as fh:
        source = fh.read()
    code = compile(source, script_path, "exec")
    globs = {"__name__": "__main__", "__file__": script_path}
    exec(code, globs, globs)


exit_code = 0
try:
    tracer.runfunc(run)
except SystemExit as exc:
    if exc.code is None:
        exit_code = 0
    elif isinstance(exc.code, int):
        exit_code = exc.code
    else:
        sys.stderr.write("%s\n" % (exc.code,))
        exit_code = 1
finally:
    tracer.results().write_results(show_missing=False, coverdir=cover_dir)

sys.exit(exit_code)
PY

export COV_REAL_PYTHON3="$REAL_PYTHON3"
export COV_LINK_SCRIPT="$TMP/link/script.py"
export COV_LINK_HASH="$(cat "$TMP/link/hash")"
export COV_LINK_COUNTS="$TMP/link/counts.pkl"
export COV_LINK_COVER_DIR="$TMP/cover-link"
export COV_INJECT_SCRIPT="$TMP/inject/script.py"
export COV_INJECT_HASH="$(cat "$TMP/inject/hash")"
export COV_INJECT_COUNTS="$TMP/inject/counts.pkl"
export COV_INJECT_COVER_DIR="$TMP/cover-inject"
export COV_RUNNER="$TMP/tools/runner.py"
export PATH="$TMP/bin:$PATH"

# Run every test that exercises link.sh or memory-inject.sh (auto-discovered by
# LINK/INJECT reference). test_ac48.sh is static and skipped.
failed=0
for t in "$ROOT"/tests/test_ac*.sh; do
  case "$t" in
    *test_ac48.sh) continue ;;
  esac
  grep -qE 'LINK|INJECT' "$t" || continue
  if ! bash "$t" >/dev/null 2>&1; then
    printf 'coverage: test failed under tracing: %s\n' "$t" >&2
    failed=1
  fi
done
[ "$failed" -eq 0 ] || exit 1

python3 - \
  "$TMP/link/counts.pkl" "$TMP/link/script.py" "$TMP/link/offset" "$LINK" \
  "$TMP/inject/counts.pkl" "$TMP/inject/script.py" "$TMP/inject/offset" "$INJECT" <<'PY'
import os
import pickle
import sys
import trace

args = sys.argv[1:]
targets = [
    ("link.sh", args[0], args[1], args[2], args[3]),
    ("memory-inject.sh", args[4], args[5], args[6], args[7]),
]


def analyze(name, counts_file, script_path, offset_file, orig_path):
    with open(offset_file, "r", encoding="utf-8") as fh:
        offset = int(fh.read().strip())
    try:
        with open(counts_file, "rb") as fh:
            counts, _, _ = pickle.load(fh)
    except (OSError, EOFError, ValueError) as exc:
        sys.stderr.write("coverage: no trace data for %s (%s)\n" % (name, exc))
        sys.exit(1)
    executable = {
        lineno: 1
        for lineno in trace._find_executable_linenos(script_path)
        if lineno > 0
    }
    hit = set()
    for (filename, lineno), count in counts.items():
        if filename == script_path and count > 0 and lineno in executable:
            hit.add(lineno)
    return {
        "name": name,
        "offset": offset,
        "orig_path": orig_path,
        "executable": executable,
        "hit": hit,
    }


stats = [analyze(*t) for t in targets]
total_exec = 0
total_hit = 0
for st in stats:
    exec_n = len(st["executable"])
    hit_n = len(st["hit"])
    total_exec += exec_n
    total_hit += hit_n
    pct = (100.0 * hit_n / exec_n) if exec_n else 0.0
    st["pct"] = pct
    print("coverage: %s %.1f%% (%d/%d)" % (st["name"], pct, hit_n, exec_n))

combined_pct = (100.0 * total_hit / total_exec) if total_exec else 0.0
print("coverage: total %.1f%% (%d/%d)" % (combined_pct, total_hit, total_exec))

below = (
    total_exec == 0
    or total_hit * 100 <= 80 * total_exec
    or any(len(st["hit"]) == 0 for st in stats)
)
if below:
    print("coverage: below threshold (combined > 80%% and every script covered required); uncovered lines:")
    for st in stats:
        with open(st["orig_path"], "r", encoding="utf-8") as fh:
            orig_lines = fh.read().splitlines()
        for lineno in sorted(set(st["executable"]) - st["hit"]):
            orig_lineno = lineno + st["offset"]
            text = orig_lines[orig_lineno - 1].rstrip() if 0 < orig_lineno <= len(orig_lines) else ""
            print("  %s:%d: %s" % (st["name"], orig_lineno, text))
    sys.exit(1)
PY
