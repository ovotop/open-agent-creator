#!/usr/bin/env bash
# Scenario ac7 (SC7): 双脚本覆盖率与测试强度达标（质量门结构与入口静态断言）
# 注意：本测试只做静态检查与 bash -n，不调用 run.sh / quality.sh /
# coverage.sh / mutation.sh，避免被 mutation.sh 当作杀手重复执行时递归。
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

QUALITY="$ROOT/tests/quality.sh"
COVERAGE="$ROOT/tests/coverage.sh"
MUTATION="$ROOT/tests/mutation.sh"

# ============================================================================
# WHEN: 执行 bash tests/run.sh && bash tests/quality.sh
# THEN: tests/run.sh 全绿（既有 41 个 + 新增 ac42–ac48，不改既有断言）
# ============================================================================
# tests/ 下存在 test_ac1.sh … test_ac48.sh 连续 48 个测试文件
for n in $(seq 1 48); do
  assert_file "$ROOT/tests/test_ac$n.sh"
done
test_count=$(ls "$ROOT"/tests/test_ac*.sh | wc -l | tr -d ' ')
[ "$test_count" = "48" ] || fail "expected exactly 48 test_ac*.sh files, found $test_count"
# run.sh 仍聚合 tests/test_ac*.sh 且失败时非零退出
run_src=$(cat "$ROOT/tests/run.sh")
assert_contains "$run_src" 'tests/test_ac*.sh'
assert_contains "$run_src" 'tests: %d total'
[ -z "$(command -v bash)" ] && fail "bash not found"

# ============================================================================
# AND: tests/quality.sh 依次调用 coverage.sh 与 mutation.sh
# ============================================================================
assert_file "$QUALITY"
bash -n "$QUALITY" || fail "tests/quality.sh must pass bash -n"
quality_src=$(cat "$QUALITY")
assert_contains "$quality_src" 'tests/coverage.sh'
assert_contains "$quality_src" 'tests/mutation.sh'
cov_line=$(grep -nF 'tests/coverage.sh' "$QUALITY" | head -1 | cut -d: -f1)
mut_line=$(grep -nF 'tests/mutation.sh' "$QUALITY" | head -1 | cut -d: -f1)
[ -n "$cov_line" ] || fail "quality.sh must invoke tests/coverage.sh"
[ -n "$mut_line" ] || fail "quality.sh must invoke tests/mutation.sh"
[ "$cov_line" -lt "$mut_line" ] || fail "quality.sh must invoke coverage.sh before mutation.sh (cov line=$cov_line, mut line=$mut_line)"

# ============================================================================
# AND: tests/coverage.sh 按脚本各自 hash/offset 跟踪 link.sh 与 memory-inject.sh，
#      断言合计行覆盖率 > 80%，输出实测数值
# ============================================================================
assert_file "$COVERAGE"
bash -n "$COVERAGE" || fail "tests/coverage.sh must pass bash -n"
cov_src=$(cat "$COVERAGE")
assert_contains "$cov_src" "link.sh"
assert_contains "$cov_src" "memory-inject.sh"
assert_contains "$cov_src" "LINK="
assert_contains "$cov_src" "INJECT="
assert_contains "$cov_src" "hash"
assert_contains "$cov_src" "offset"
assert_contains "$cov_src" "80"
assert_contains "$cov_src" 'print("coverage:'
assert_contains "$cov_src" "%.1f%%"
assert_contains "$cov_src" "total"
# 两脚本各有计数文件（按脚本区分而非共享单一 hash）
assert_contains "$cov_src" 'COV_LINK_HASH'
assert_contains "$cov_src" 'COV_INJECT_HASH'
assert_contains "$cov_src" 'COV_LINK_COUNTS'
assert_contains "$cov_src" 'COV_INJECT_COUNTS'

# ============================================================================
# AND: tests/mutation.sh 变异覆盖 link.sh 新增适配器区域与 memory-inject.sh
#      核心函数（杀手集 ac36–ac48、双脚本备份与 trap 恢复），输出实测数值，
#      不达标退出 1
# ============================================================================
assert_file "$MUTATION"
bash -n "$MUTATION" || fail "tests/mutation.sh must pass bash -n"
mut_src=$(cat "$MUTATION")
assert_contains "$mut_src" "memory-inject.sh"
assert_contains "$mut_src" 'BACKUP_LINK'
assert_contains "$mut_src" 'BACKUP_INJECT'
assert_contains "$mut_src" 'trap restore EXIT INT TERM'
assert_contains "$mut_src" 'range(36, 49)'
assert_contains "$mut_src" 'test_ac%d.sh'
assert_contains "$mut_src" "test_ac36.sh"
assert_contains "$mut_src" "test_ac48.sh"
# link.sh 新增适配器区域函数集（渲染/合并/检查/插件）
assert_contains "$mut_src" 'LINK_ADAPTER_FUNCS'
assert_contains "$mut_src" 'build_claude_settings'
assert_contains "$mut_src" 'check_claude_hook'
assert_contains "$mut_src" 'check_opencode_plugin'
assert_contains "$mut_src" 'render_resolver'
# memory-inject.sh 核心函数集
assert_contains "$mut_src" 'INJECT_FUNCS'
assert_contains "$mut_src" 'pi_project_root_from_cwd'
assert_contains "$mut_src" 'read_limited'
assert_contains "$mut_src" 'run_claude_hook'
# 阈值 > 60% 与实测数值输出
assert_contains "$mut_src" "60"
assert_contains "$mut_src" 'print("mutation:'
assert_contains "$mut_src" "strength="
assert_contains "$mut_src" "total="

# ============================================================================
# AND: skills 脚本与 memory-inject.sh 语法有效；任一不达标退出 1（结构检查）
# ============================================================================
bash -n "$LINK" || fail "link.sh must pass bash -n"
bash -n "$INJECT" || fail "memory-inject.sh must pass bash -n"
for s in "$ROOT"/skills/open-agent-creator/scripts/*.sh; do
  [ -f "$s" ] || continue
  bash -n "$s" || fail "skills script must pass bash -n: $s"
done
