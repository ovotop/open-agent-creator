#!/usr/bin/env bash
# ac29: 正文指示覆盖三个问题 -- Scenario: 正文指示覆盖三个问题
set -euo pipefail

FILE="skills/open-agent-creator/templates/agent/memory-body.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少正文模板 $FILE" >&2
  exit 1
fi

fail=0

section_of() {
  awk -v heading="$1" '
    index($0, heading) == 1 { in_section = 1; next }
    in_section && /^## / { exit }
    in_section { print }
  ' "$FILE"
}

require_in() {
  local name="$1"
  local section="$2"
  local pattern="$3"
  local reason="$4"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: ${name} 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

# 第一问：开工先读什么
read_section="$(section_of '## 开工先读什么')"
if [[ -z "$read_section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 开工先读什么'" >&2
  exit 1
fi
require_in '## 开工先读什么' "$read_section" '开工先读项目级记忆 `<项目>/.pi/agent-memory/<agent>/MEMORY.md`，再读用户级记忆 `<用户目录>/.pi/agent/agent-memory/<agent>/MEMORY.md`' '项目级在前、用户级在后的两条读取路径'
require_in '## 开工先读什么' "$read_section" '`MEMORY.md` 是指针，按其中指针读 `notes/*` 展开文件' '按指针读 notes/* 展开文件的说明'
require_in '## 开工先读什么' "$read_section" '跨端差异：pi 自动注入项目级 `MEMORY.md`' '跨端差异说明（pi 自动注入项目级）'
require_in '## 开工先读什么' "$read_section" 'Claude Code 与 OpenCode 不注入任何记忆' 'Claude Code / OpenCode 不注入任何记忆的跨端差异'

first_project="$(grep -b -o -F -- '项目级' <<<"$read_section" | head -1 | cut -d: -f1 || true)"
first_user="$(grep -b -o -F -- '用户级' <<<"$read_section" | head -1 | cut -d: -f1 || true)"
if [[ -z "$first_project" || -z "$first_user" ]]; then
  echo "FAIL: $FILE 的「开工先读什么」章节无法比较项目级与用户级的出现顺序" >&2
  fail=1
elif [[ "$first_project" -ge "$first_user" ]]; then
  echo "FAIL: $FILE 的「开工先读什么」章节中项目级路径必须排在用户级路径之前（项目级偏移 $first_project，用户级偏移 $first_user）" >&2
  fail=1
fi

# 第二问：什么算持久经验
persist_section="$(section_of '## 什么算持久经验')"
if [[ -z "$persist_section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 什么算持久经验'" >&2
  exit 1
fi
require_in '## 什么算持久经验' "$persist_section" '先做三问判定，一条经验只归属一层' '三问判定'
require_in '## 什么算持久经验' "$persist_section" '换一台机器还成立吗？否 → 设备级（走本体配置，不写入任何 `MEMORY.md`）' '三问的第一问与设备级的去向'
require_in '## 什么算持久经验' "$persist_section" '；是 → 换一个仓库还成立吗？否 → 项目级；是 → 用户级' '三问的第二问与项目级/用户级的去向'
require_in '## 什么算持久经验' "$persist_section" '落层后再做四行校验：内容、受众、共享方式、生命周期四行都要与该层一致才允许落层' '四行校验'
require_in '## 什么算持久经验' "$persist_section" '任一行不自洽时拆成两条分别归属，不改判到另一层，也不加权评分' '四行不自洽时拆成两条的处置'

# 第三问：何时归并
merge_section="$(section_of '## 何时归并')"
if [[ -z "$merge_section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 何时归并'" >&2
  exit 1
fi
require_in '## 何时归并' "$merge_section" '会话中的观察先写进 `<项目>/.pi/agent-memory/<agent>/scratch.md`' '草稿先落 scratch.md 的写入位置'
require_in '## 何时归并' "$merge_section" '`scratch.md` 不入库、不被注入、不产生提交' 'scratch.md 不入库、不被注入、不产生提交'
require_in '## 何时归并' "$merge_section" '在会话结束前或 `scratch.md` 需要清空时，把它归并进 `MEMORY.md` 或由 `MEMORY.md` 指针引用的 `notes/*` 展开文件' '归并时机（会话结束前 / scratch.md 需要清空时）与归并去向'
require_in '## 何时归并' "$merge_section" '归并时 `MEMORY.md` 保持薄索引（指针 + 一句话摘要，≤200 行 / ≤16KB）' '归并时 MEMORY.md 保持薄索引与限额'

# 禁令与逐字覆盖句
write_section="$(section_of '## 记忆写入')"
if [[ -z "$write_section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 记忆写入'" >&2
  exit 1
fi
require_in '## 记忆写入' "$write_section" '禁止直接往 `MEMORY.md` 追加' '禁止直接往 MEMORY.md 追加的禁令'
require_in '## 记忆写入' "$write_section" '忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`' '逐字覆盖句'

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac29 正文指示覆盖三个问题 -> memory-body.md 的「开工先读什么」「什么算持久经验」「何时归并」三节各自回答先读什么/什么算持久经验/何时归并，禁令与逐字覆盖句位于「记忆写入」"
