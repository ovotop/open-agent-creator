#!/usr/bin/env bash
# Scenario ac4 (SC4): OpenCode 插件注入与映射时序
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
setup_env

PLUGIN="$HOME/.config/opencode/plugins/open-agent-memory.js"
RESOLVER="$HOME/.config/open-agent-creator/memory-inject.sh"
SETTINGS="$HOME/.claude/settings.json"

reset_home() {
  rm -rf "$HOME"
  mkdir -p "$HOME"
  make_harnesses
}

# ============================================================================
# WHEN: 存在 opencode 目标 agent 且 harness 目录存在时执行 link.sh render
# THEN: 生成 <用户目录>/.config/opencode/plugins/open-agent-memory.js
#       （opencode-only 仓库同样部署解析器副本）
# ============================================================================
reset_home
repo="$TMP/repo-oc"
make_agent_repo "$repo" "targets: [opencode]"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_file "$PLUGIN"
assert_file "$RESOLVER"
assert_no_file "$SETTINGS"
assert_file "$HOME/.config/opencode/agent/code-reviewer.md"
# 插件必须可被 node 以 ESM 加载并默认导出函数
assert_contains "$(cat "$PLUGIN")" "export default"
# 插件显式引用受管解析器路径
assert_contains "$(cat "$PLUGIN")" "open-agent-creator/memory-inject.sh"

# ---- THEN: 多个 opencode 目标 agent 时插件只写一次（去重）----
reset_home
repo_multi="$TMP/repo-multi"
make_agent_repo "$repo_multi" "targets: [opencode]"
cat > "$repo_multi/agents/other.md" <<'AGENT'
---
name: other
description: 另一个 opencode agent
tools: read, bash
memory: {scope: project, path: other}
targets: [opencode]
---

# other
AGENT
git_commit "$repo_multi" "add other"
run_cmd "$LINK" render --repo "$repo_multi"
assert_rc 0
assert_file "$PLUGIN"
plugin_lines=$(printf '%s\n' "$OUT" | grep -cF "$PLUGIN" || true)
[ "$plugin_lines" = "1" ] || fail "opencode plugin must be written once (dedup), saw $plugin_lines output line(s): [$OUT]"
cp "$PLUGIN" "$TMP/plugin.first"
run_cmd "$LINK" render --repo "$repo_multi"
assert_rc 0
cmp -s "$TMP/plugin.first" "$PLUGIN" || fail "opencode plugin content must be deterministic across renders"

# ---- AND: 无 opencode 目标时既不生成插件也不生成解析器副本 ----
reset_home
repo_claude="$TMP/repo-claude"
make_agent_repo "$repo_claude" "targets: [claude]"
run_cmd "$LINK" render --repo "$repo_claude"
assert_rc 0
assert_no_file "$PLUGIN"
assert_file "$RESOLVER"

# ---- AND: harness 目录不存在时沿用 skipped 且不生成插件 ----
reset_home
rm -rf "$HOME/.config/opencode"
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_contains "$OUT" "skipped opencode (harness dir not found)"
assert_no_file "$PLUGIN"
assert_no_file "$RESOLVER"

# ---- AND: --harness / --agent 收窄时只在被渲染 agent 需要 opencode 时写插件 ----
repo_both="$TMP/repo-both"
make_agent_repo "$repo_both" "targets: [claude, opencode]"

reset_home
run_cmd "$LINK" render --repo "$repo_both" --harness pi
assert_rc 0
assert_no_file "$PLUGIN"
assert_no_file "$RESOLVER"

reset_home
run_cmd "$LINK" render --repo "$repo_both" --harness claude
assert_rc 0
assert_no_file "$PLUGIN"
assert_file "$RESOLVER"
assert_file "$SETTINGS"

reset_home
run_cmd "$LINK" render --repo "$repo_both" --harness opencode
assert_rc 0
assert_file "$PLUGIN"
assert_file "$RESOLVER"
assert_no_file "$SETTINGS"

reset_home
repo_narrow="$TMP/repo-narrow"
make_agent_repo "$repo_narrow" "targets: [claude]"
cat > "$repo_narrow/agents/oc-only.md" <<'AGENT'
---
name: oc-only
description: 只给 opencode
tools: read
memory: {scope: project, path: oc-only}
targets: [opencode]
---

# oc-only
AGENT
cat > "$repo_narrow/agents/pi-only.md" <<'AGENT'
---
name: pi-only
description: 只给 pi
tools: read
memory: {scope: project, path: pi-only}
targets: [pi]
---

# pi-only
AGENT
git_commit "$repo_narrow" "add oc-only and pi-only"

reset_home
run_cmd "$LINK" render --repo "$repo_narrow" --agent pi-only
assert_rc 0
assert_no_file "$PLUGIN"
assert_no_file "$RESOLVER"

reset_home
run_cmd "$LINK" render --repo "$repo_narrow" --agent code-reviewer
assert_rc 0
assert_no_file "$PLUGIN"

reset_home
run_cmd "$LINK" render --repo "$repo_narrow" --agent oc-only
assert_rc 0
assert_file "$PLUGIN"
assert_file "$RESOLVER"
assert_no_file "$SETTINGS"

# ============================================================================
# AND: 用 node 加载插件并 mock PluginInput / 钩子参数验证注入与映射时序
# ============================================================================
# 项目夹具：两个 agent 各自的项目级 MEMORY.md
proj="$TMP/proj"
mkdir -p "$proj/.pi/agent-memory/code-reviewer" "$proj/.pi/agent-memory/other"
cat > "$proj/.pi/agent-memory/code-reviewer/MEMORY.md" <<'EOF'
# code-reviewer 记忆索引

- OC-CODE-MEMORY-BODY 唯一正文标记
EOF
cat > "$proj/.pi/agent-memory/other/MEMORY.md" <<'EOF'
# other 记忆索引

- OC-OTHER-MEMORY-BODY 唯一正文标记
EOF
# 无记忆项目（有 .pi 标记但无 agent-memory 目录）
nomem="$TMP/nomem"
mkdir -p "$nomem/.pi"
# 空 HOME：没有受管解析器副本，用于验证解析器失败 fail-open
emptyhome="$TMP/emptyhome"
mkdir -p "$emptyhome"

# 真实 bash 路径 + PATH 前置的 shim，用于断言插件显式 bash 调用解析器及参数
REAL_BASH=$(command -v bash)
mkdir -p "$TMP/fakebin"
cat > "$TMP/fakebin/bash" <<EOF
#!/bin/sh
printf '%s\n' "\$@" >> "\$BASH_LOG"
exec "$REAL_BASH" "\$@"
EOF
chmod +x "$TMP/fakebin/bash"

cat > "$TMP/driver.mjs" <<'JS'
import assert from "node:assert/strict"
import fs from "node:fs"
import { pathToFileURL } from "node:url"

const [pluginPath, mode, projDir, codeBodyPath, otherBodyPath] = process.argv.slice(2)
const codeBody = fs.readFileSync(codeBodyPath, "utf8").replace(/\s+$/, "")
const otherBody = fs.readFileSync(otherBodyPath, "utf8").replace(/\s+$/, "")

const mod = await import(pathToFileURL(pluginPath).href)
assert.equal(typeof mod.default, "function", "plugin must default-export a function")
// mock PluginInput：{ client, project, directory, $ }
const hooks = await mod.default({ client: {}, project: {}, directory: projDir, $: undefined })
assert.equal(typeof hooks, "object", "plugin must resolve to a hooks object")
for (const key of ["event", "chat.message", "chat.params", "experimental.chat.system.transform"]) {
  assert.equal(typeof hooks[key], "function", `plugin must expose hook: ${key}`)
}

async function request(sessionID) {
  const out = { system: [] }
  await hooks["experimental.chat.system.transform"]({ sessionID, model: {} }, out)
  assert.ok(Array.isArray(out.system), "transform must leave output.system as an array")
  return out.system
}

function countOccurrences(haystack, needle) {
  return haystack.split(needle).length - 1
}

function assertInjects(system, body, label) {
  assert.equal(system.length, 1, `${label}: expected exactly one injected block, got ${JSON.stringify(system)}`)
  assert.equal(typeof system[0], "string", `${label}: injected entry must be a string`)
  assert.ok(system[0].includes(body), `${label}: injected block must contain the agent memory body: ${JSON.stringify(system[0])}`)
  assert.equal(countOccurrences(system[0], body), 1, `${label}: memory body must appear exactly once`)
}

if (mode === "happy") {
  // 未知 session（含首个竞态请求尚未建立映射）：不修改、不抛错
  assert.deepEqual(await request("s-race"), [], "unmapped session must not modify system")

  // event(session.created) 学到 sessionID -> agent 后，同一 session 的下一次请求注入
  await hooks.event({ type: "session.created", properties: { info: { id: "s-race", agent: "code-reviewer" } } })
  const first = await request("s-race")
  assertInjects(first, codeBody, "post-mapping request")

  // 每次请求独立注入一次：两个 fresh system 数组各自只出现一次，不跨请求累积
  const second = await request("s-race")
  assertInjects(second, codeBody, "second request")
  assert.ok(first !== second, "each request uses its own system array")
  assert.equal(first.length, 1, "earlier request array must not be mutated by later requests")
  assert.deepEqual(await request("unknown-session"), [], "injection must not leak across sessions")

  // event(message.updated) 的 properties.info.sessionID/agent
  await hooks.event({ type: "message.updated", properties: { info: { sessionID: "s-msg", agent: "other" } } })
  const msgSys = await request("s-msg")
  assertInjects(msgSys, otherBody, "message.updated mapping")
  assert.ok(!msgSys[0].includes("OC-CODE-MEMORY-BODY"), "must not inject another agent's memory")

  // chat.message 输入含 agent
  await hooks["chat.message"]({ sessionID: "s-chat", agent: "code-reviewer", model: {} }, {})
  assertInjects(await request("s-chat"), codeBody, "chat.message mapping")

  // chat.params 输入含 agent
  await hooks["chat.params"]({ sessionID: "s-params", agent: "code-reviewer", model: {}, provider: {} }, {})
  assertInjects(await request("s-params"), codeBody, "chat.params mapping")

  // 映射可被后续 chat.message / chat.params 覆盖
  await hooks.event({ type: "session.created", properties: { info: { id: "s-override", agent: "other" } } })
  await hooks["chat.params"]({ sessionID: "s-override", agent: "code-reviewer" }, {})
  assertInjects(await request("s-override"), codeBody, "mapping override")

  // 未知形状事件/输入静默忽略，不抛错、不建映射
  await hooks.event(null)
  await hooks.event(undefined)
  await hooks.event({ type: "server.connected" })
  await hooks.event({ type: "x", properties: { info: {} } })
  await hooks.event({ type: "x", properties: { info: { agent: "code-reviewer" } } })
  await hooks["chat.message"](undefined, undefined)
  await hooks["chat.params"]({}, {})
  assert.deepEqual(await request("unknown-shape"), [], "malformed input must not create a mapping")

  // transform 输入缺失 sessionID 时不修改、不抛错
  const noSid = { system: [] }
  await hooks["experimental.chat.system.transform"]({}, noSid)
  assert.deepEqual(noSid.system, [])

  console.log("driver-ok")
} else if (mode === "nomem") {
  await hooks.event({ type: "session.created", properties: { info: { id: "s1", agent: "code-reviewer" } } })
  assert.deepEqual(await request("s1"), [], "no memory -> system unchanged")
  console.log("driver-ok")
} else if (mode === "resolverfail") {
  await hooks.event({ type: "session.created", properties: { info: { id: "s1", agent: "code-reviewer" } } })
  let sys
  try {
    sys = await request("s1")
  } catch (err) {
    throw new Error("resolver failure must be fail-open, not throw: " + err)
  }
  assert.deepEqual(sys, [], "resolver failure -> system unchanged")
  console.log("driver-ok")
} else {
  throw new Error("unknown mode: " + mode)
}
JS

# 最终 render：让隔离 HOME 里同时具备插件与受管解析器副本
reset_home
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
assert_file "$PLUGIN"
assert_file "$RESOLVER"

run_plugin() {
  local mode="$1" proj_dir="$2"
  shift 2
  set +e
  NODE_OUT=$(env "$@" node "$TMP/driver.mjs" "$PLUGIN" "$mode" "$proj_dir" \
    "$proj/.pi/agent-memory/code-reviewer/MEMORY.md" \
    "$proj/.pi/agent-memory/other/MEMORY.md" 2>"$TMP/node.err")
  RC=$?
  set -e
  NODE_ERR=$(cat "$TMP/node.err" 2>/dev/null || true)
  [ "$RC" = "0" ] || fail "node plugin test ($mode) failed rc=$RC; out=[$NODE_OUT] err=[$NODE_ERR]"
  assert_contains "$NODE_OUT" "driver-ok"
}

# ---- THEN: event / chat.message / chat.params 学映射，transform 注入项目级 MEMORY.md ----
# ---- AND: 每次请求只注入一次、未知 session / 竞态请求不修改、映射后下一次请求可注入 ----
: > "$TMP/bash.log"
run_plugin happy "$proj" HOME="$HOME" PATH="$TMP/fakebin:$PATH" BASH_LOG="$TMP/bash.log"

# 插件必须显式通过 bash 调用受管解析器，并传 --agent/--cwd/--format text
bash_log=$(cat "$TMP/bash.log")
assert_contains "$bash_log" "$RESOLVER"
assert_contains "$bash_log" "--agent"
assert_contains "$bash_log" "code-reviewer"
assert_contains "$bash_log" "other"
assert_contains "$bash_log" "--cwd"
assert_contains "$bash_log" "$proj"
assert_contains "$bash_log" "--format"
assert_contains "$bash_log" "text"

# ---- AND: 无记忆时不修改 system、不抛错 ----
run_plugin nomem "$nomem" HOME="$HOME"

# ---- AND: 解析器失败时不修改 system、不抛错（fail-open）----
run_plugin resolverfail "$proj" HOME="$emptyhome"

# ---- AND: 受管解析器存在但内容被破坏（非零退出）时仍 fail-open ----
reset_home
run_cmd "$LINK" render --repo "$repo"
assert_rc 0
printf '#!/usr/bin/env bash\nexit 2\n' > "$RESOLVER"
chmod 755 "$RESOLVER"
run_plugin resolverfail "$proj" HOME="$HOME"
