#!/usr/bin/env bash
# Aggregate test runner: runs every tests/test_ac*.sh in lexicographic order.
set -uo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$ROOT" || exit 1
failed=0
total=0
for t in tests/test_ac*.sh; do
  [ -f "$t" ] || continue
  total=$((total + 1))
  if bash "$t"; then
    printf 'PASS %s\n' "$t"
  else
    printf 'FAIL %s\n' "$t"
    failed=$((failed + 1))
  fi
done
printf 'tests: %d total, %d passed, %d failed\n' "$total" "$((total - failed))" "$failed"
[ "$failed" -eq 0 ]
