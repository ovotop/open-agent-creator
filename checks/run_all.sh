#!/usr/bin/env bash
# 聚合运行 checks/ac*.sh（字典序，fail-fast）。在仓库根以 `bash checks/run_all.sh` 调用。
set -uo pipefail
cd "$(dirname "$0")/.."

fail=0
for f in checks/ac*.sh; do
  if ! bash "$f"; then
    echo "FAIL: $f" >&2
    fail=1
    break
  fi
done
exit "$fail"
