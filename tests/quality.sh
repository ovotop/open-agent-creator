#!/usr/bin/env bash
# Quality gate entry: line coverage (> 80%) and mutation strength (> 60%) for link.sh.
# Exits 0 only when both gates pass.
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

rc=0
bash "$ROOT/tests/coverage.sh" || rc=1
bash "$ROOT/tests/mutation.sh" || rc=1

if [ "$rc" -eq 0 ]; then
  printf 'quality: pass (coverage > 80%%, mutation strength > 60%%)\n'
else
  printf 'quality: fail\n' >&2
fi
exit "$rc"
