#!/usr/bin/env bash
# Aggregate structural checks for agent-self-evolution.
set -uo pipefail
ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT"
status=0
for f in openspec/changes/agent-self-evolution/checks/ac*.sh; do
  [ -f "$f" ] || continue
  echo "=== $(basename "$f") ==="
  if ! bash "$f"; then
    status=1
  fi
done
exit "$status"
