#!/usr/bin/env bash
# Quality gate 1: line coverage of the embedded Python in link.sh (must be > 80%).
# Zero third-party deps: uses only the Python stdlib trace module.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
LINK="$ROOT/skills/open-agent-creator/scripts/link.sh"
REAL_PYTHON3=$(command -v python3) || { echo "coverage: python3 not found" >&2; exit 1; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/agent-coverage.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin" "$TMP/tools" "$TMP/cover"

# Extract link.sh's embedded Python script, its line offset and content hash.
python3 - "$LINK" "$TMP" <<'PY' || exit 1
import hashlib
import os
import sys

link_path, tmp = sys.argv[1], sys.argv[2]
with open(link_path, "r", encoding="utf-8") as fh:
    lines = fh.read().splitlines(keepends=True)
start = None
for i, line in enumerate(lines):
    if line.rstrip("\n") == "exec python3 - \"$@\" <<'PY'":
        start = i + 1
        break
if start is None:
    sys.stderr.write("coverage: cannot find embedded python heredoc in %s\n" % link_path)
    sys.exit(1)
end = None
for i in range(start, len(lines)):
    if lines[i].rstrip("\n") == "PY":
        end = i
        break
if end is None:
    sys.stderr.write("coverage: unterminated python heredoc in %s\n" % link_path)
    sys.exit(1)
script = "".join(lines[start:end])
with open(os.path.join(tmp, "script.py"), "w", encoding="utf-8") as fh:
    fh.write(script)
with open(os.path.join(tmp, "offset"), "w", encoding="utf-8") as fh:
    fh.write(str(start))
with open(os.path.join(tmp, "hash"), "w", encoding="utf-8") as fh:
    fh.write(hashlib.sha256(script.encode("utf-8")).hexdigest())
PY

# python3 shim: only link.sh's embedded script is traced, everything else is
# passed through to the real interpreter unchanged.
{
  printf '#!%s\n' "$REAL_PYTHON3"
  cat <<'PY'
import hashlib
import os
import subprocess
import sys

real = os.environ["COV_REAL_PYTHON3"]
argv = sys.argv[1:]

# Only `python3 - ...` (script on stdin) can be link.sh's heredoc invocation.
if not argv or argv[0] != "-":
    os.execv(real, [real] + argv)

data = sys.stdin.buffer.read()
if hashlib.sha256(data).hexdigest() != os.environ["COV_TARGET_HASH"]:
    sys.exit(subprocess.run([real] + argv, input=data).returncode)

with open(os.environ["COV_TARGET_SCRIPT"], "wb") as fh:
    fh.write(data)
os.execv(real, [
    real,
    os.environ["COV_RUNNER"],
    os.environ["COV_TARGET_SCRIPT"],
    os.environ["COV_COUNTS_FILE"],
    os.environ["COV_COVER_DIR"],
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
export COV_TARGET_SCRIPT="$TMP/script.py"
export COV_TARGET_HASH="$(cat "$TMP/hash")"
export COV_COUNTS_FILE="$TMP/counts.pkl"
export COV_COVER_DIR="$TMP/cover"
export COV_RUNNER="$TMP/tools/runner.py"
export PATH="$TMP/bin:$PATH"

# Run every test that exercises link.sh (auto-discovered by LINK reference).
failed=0
for t in "$ROOT"/tests/test_ac*.sh; do
  grep -q 'LINK' "$t" || continue
  if ! bash "$t" >/dev/null 2>&1; then
    printf 'coverage: test failed under tracing: %s\n' "$t" >&2
    failed=1
  fi
done
[ "$failed" -eq 0 ] || exit 1

python3 - "$TMP/counts.pkl" "$TMP/script.py" "$TMP/offset" "$LINK" <<'PY'
import pickle
import sys
import trace

counts_file, script_path, offset_file, link_path = (
    sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4])
with open(offset_file, "r", encoding="utf-8") as fh:
    offset = int(fh.read().strip())
try:
    with open(counts_file, "rb") as fh:
        counts, _, _ = pickle.load(fh)
except (OSError, EOFError, ValueError) as exc:
    sys.stderr.write("coverage: no trace data (%s)\n" % exc)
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

total = len(executable)
hit_n = len(hit)
pct = (100.0 * hit_n / total) if total else 0.0
print("coverage: %.1f%% (%d/%d)" % (pct, hit_n, total))
if total == 0 or hit_n * 100 <= 80 * total:
    with open(link_path, "r", encoding="utf-8") as fh:
        link_lines = fh.read().splitlines()
    print("coverage: below threshold (> 80% required); uncovered lines in link.sh:")
    for lineno in sorted(set(executable) - hit):
        link_lineno = lineno + offset
        text = link_lines[link_lineno - 1].rstrip() if 0 < link_lineno <= len(link_lines) else ""
        print("  %d: %s" % (link_lineno, text))
    sys.exit(1)
PY
