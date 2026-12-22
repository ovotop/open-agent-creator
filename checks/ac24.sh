#!/usr/bin/env bash
# ac24: 技能入口与规范不冲突 -- Scenario: 技能入口与规范不冲突
set -euo pipefail

FILE="skills/open-agent-creator/SKILL.md"

if [[ ! -f "$FILE" ]]; then
  echo "FAIL: 缺少技能入口文件 $FILE" >&2
  exit 1
fi

section="$(awk '
  index($0, "## 记忆与部署") == 1 { in_section = 1; next }
  in_section && /^## / { exit }
  in_section { print }
' "$FILE")"

if [[ -z "$section" ]]; then
  echo "FAIL: $FILE 缺少 H2 章节 '## 记忆与部署'" >&2
  exit 1
fi

fail=0

require() {
  local pattern="$1"
  local reason="$2"
  if ! grep -F -q -- "$pattern" <<<"$section"; then
    echo "FAIL: 记忆与部署 缺少${reason}（期望包含: $pattern）" >&2
    fail=1
  fi
}

require '结论以 `references/memory-spec.md`（记忆规范）与 `references/three-end-matrix.md`' '对规范文件与三端映射表的指向'
require '**项目级是唯一注入槽**：`memory: {scope: project, path: <agent>}`，路径 `<项目>/.pi/agent-memory/<agent>/`；注入槽只给项目级' '项目级是唯一注入槽（含路径）的结论'
require '**用户级是每 agent 一个独立 git 仓**：路径 `<用户目录>/.pi/agent/agent-memory/<agent>/`，远端只存在于该目录自己的 `.git/config`' '用户级每 agent 一个独立 git 仓的结论'
require '不被自动注入，靠 agent 正文指示读取' '用户级不被注入、靠正文指示读取的结论'
require '**写入两段**：先落草稿 `scratch.md`（不入库、不被注入），再归并进 `MEMORY.md`' '写入两段（scratch.md 先落、再归并）的结论'
require '正文含逐字覆盖句，禁止直接往 `MEMORY.md` 追加' '逐字覆盖句与禁止直接追加的结论'
require '会话内提交信息固定形如 `mem(<agent>): <一句话>`' '提交信息形如 mem(<agent>) 的结论'
require '`memory.sh sync` 的同步提交必须带 `--message`，缺 `--message` 非零退出；push 只打印命令，由人执行' 'sync 必须带 --message 且 push 只打印的结论'
require '软链默认禁用，只有同时具备源码级或本机实测证据、且 `link --check` 有断言能发现其未生效时才允许使用' '软链准入条件（证据 + link --check 断言）的结论'
require '不满足时改用拷贝并由 `link --check` 发现漂移' '不满足软链准入条件时改用拷贝的结论'

if ! grep -F -q -- '共享一份' "$FILE" && ! grep -F -q -- '共享文件' "$FILE"; then
  :
else
  echo "FAIL: $FILE 残留被推翻的旧说法「用户级走共享文件/共享一份」" >&2
  fail=1
fi

if grep -F -q -- 'init-contract.md' "$FILE"; then
  echo "FAIL: $FILE 残留未交付的 init-contract.md 引用" >&2
  fail=1
fi

if [[ "$fail" -ne 0 ]]; then
  exit 1
fi

echo "PASS: ac24 技能入口与规范不冲突 -> SKILL.md 的「记忆与部署」章节指向两个 references 并写明唯一注入槽、每 agent 一个独立 git 仓、scratch.md 两段写入、mem(<agent>) 提交、push 只打印与软链准入结论，旧说法与 init-contract.md 引用已清除"
