#!/usr/bin/env bash
# ac6: SC6 流程门边界与基线回归 -- Scenario: 流程门边界与基线回归
# 断言：gate 为流程决策点（升级前证据门槛 + 生效后观察回滚），不新增运行时校验脚本——
# skills/open-agent-creator/scripts/ 下文件集合恰为 memory.sh、link.sh、memory-inject.sh；
# evolution.md 写明 gate 是流程决策点、不新增运行时校验脚本、既有 memory.sh lint 与
# link.sh 规则与行为不变；bash tests/run.sh 退出 0 且输出包含 48 total, 48 passed。
set -euo pipefail

SCRIPTS_DIR="skills/open-agent-creator/scripts"
EVOLUTION_MD="skills/open-agent-creator/references/evolution.md"
EXPECTED_SCRIPTS="link.sh memory-inject.sh memory.sh"

fail=0

if [[ ! -d "$SCRIPTS_DIR" ]]; then
  echo "FAIL: 缺少目录 $SCRIPTS_DIR" >&2
  fail=1
fi
if [[ ! -f "$EVOLUTION_MD" ]]; then
  echo "FAIL: 缺少文件 $EVOLUTION_MD" >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

require_text() {
  local file="$1" pattern="$2" reason="$3"
  if ! grep -F -q -- "$pattern" "$file"; then
    echo "FAIL: $file 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

# ============================================================================
# 不新增运行时校验脚本：scripts/ 下文件集合恰为 memory.sh、link.sh、memory-inject.sh
# ============================================================================
actual_scripts=$(find "$SCRIPTS_DIR" -mindepth 1 -maxdepth 1 -type f -printf '%f\n' | LC_ALL=C sort)
actual_scripts_flat=$(printf '%s' "$actual_scripts" | tr '\n' ' ' | sed 's/ $//')
if [[ "$actual_scripts_flat" != "$EXPECTED_SCRIPTS" ]]; then
  echo "FAIL: $SCRIPTS_DIR 下文件集合应恰为 '$EXPECTED_SCRIPTS'，实际为 '$actual_scripts_flat'" >&2
  fail=1
fi

# scripts/ 下不得新增子目录（避免绕过文件集合检查的运行时工具）
extra_dirs=$(find "$SCRIPTS_DIR" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' || true)
if [[ -n "$extra_dirs" ]]; then
  echo "FAIL: $SCRIPTS_DIR 下不得新增子目录（发现: $extra_dirs）" >&2
  fail=1
fi

# ============================================================================
# evolution.md：写明该边界
# ============================================================================
# gate 是流程决策点（升级前证据门槛 + 生效后观察回滚）
require_text "$EVOLUTION_MD" 'gate 是流程决策点' 'gate 是流程决策点条款'
require_text "$EVOLUTION_MD" '不是新工具' 'gate 不是新工具条款'
require_text "$EVOLUTION_MD" '升级阈值 + 复现证据' '升级前证据门槛'
require_text "$EVOLUTION_MD" '观察期回归则降级 / 回滚' '生效后观察回滚'

# 不新增运行时校验脚本
require_text "$EVOLUTION_MD" '不新增运行时校验脚本' '不新增运行时校验脚本条款'
require_text "$EVOLUTION_MD" '`scripts/` 下不增文件' 'scripts/ 下不增文件条款'

# 既有 memory.sh lint 与 link.sh 规则与行为不变
require_text "$EVOLUTION_MD" '`memory.sh lint` 既有规则与 `link.sh` 行为不变' 'memory.sh lint 与 link.sh 行为不变条款'

# ============================================================================
# 基线回归：bash tests/run.sh 全绿（48/48）
# ============================================================================
run_output=$(bash tests/run.sh 2>&1) || run_status=$?
run_status=${run_status:-0}
if [[ "$run_status" -ne 0 ]]; then
  echo "FAIL: bash tests/run.sh 非零退出（状态 ${run_status}）" >&2
  printf '%s\n' "$run_output" | tail -20 >&2
  fail=1
fi
if ! printf '%s\n' "$run_output" | grep -F -q '48 total, 48 passed'; then
  echo "FAIL: bash tests/run.sh 输出缺少 '48 total, 48 passed'" >&2
  printf '%s\n' "$run_output" | tail -5 >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac6 流程门边界与基线回归 -> scripts/ 无新增运行时脚本、evolution.md 写明 gate 边界、tests/run.sh 48/48 全绿"
