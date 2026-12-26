---
name: open-agent-creator
description: >-
  Create, adapt, and share cross-tool coding agents (pi, Claude Code, OpenCode) that carry a
  portable memory standard and a built-in `init` command. Use when the user wants to build a new
  agent from scratch, port an existing agent to another harness, define how agent memory is stored
  in git, make an agent installable on a new device, or fix an agent that silently fails to load.
  Covers agent frontmatter dialects, tool-name mapping, memory scopes, .pi/agent-memory layout,
  and the init contract (sync memory repo, install missing plugins, prepare directories).
license: MIT
metadata:
  status: delivered
  handoff: .omo/handoff/handoff-agent-memory-2026-12-18.md
---

# Open Agent Creator

> **状态：已交付。** 记忆规范与三端映射表见 `references/memory-spec.md`、`references/three-end-matrix.md`，模板见 `templates/agent/`；调研事实见 `.omo/handoff/handoff-agent-memory-2026-12-18.md`（本机，不入库）。

## 这个 skill 负责什么

把一个 agent 从“一个写死的 md 文件”提升为**可移植、可分享、可自我初始化**的资产：

1. **三端定义**：canonical 用 pi 方言；pi 侧软链；Claude Code / OpenCode 由 `link` 生成适配文件。
2. **记忆标准**：项目级 / 用户级 / 设备级三级判定，`MEMORY.md` 为薄索引，正文与 docs 分离。
3. **`init` 契约**：每个被创建的 agent 自带 `init`，负责同步记忆仓库、补齐缺失插件、准备目录、自检。
4. **可移植性 lint**：`link.sh lint` 覆盖 11 条可静态检查的静默失效（规则 1–4、6–12）；第 5 条（记忆 200 行/16KB）由 `memory.sh lint` 负责；第 12b 条（Claude 记忆以 cwd 为基准）是运行时约束，lint 不判。
5. **分享**：仓库自包含（`install.sh` / `init`），外部使用者不依赖私有工具链。
6. **自我进化**：lesson → rule → eval → gate——日常任务采集 lesson，按阈值升级为 rule，复现真实场景验证后生效并观察回滚，记录落 `<记忆根>/evolution/`；规范见 `references/evolution.md`，记录模板见 `templates/evolution/`。

## 不负责什么

- **注册与部署编排**属于 `one-workspace-os`：agent 的注册表、sync、按 `init` 部署。本 skill 只产出 agent 本身与它的 `init`。
- 具体项目的业务 agent 内容。

## 记忆模型（结论摘要）

判定三问：

```
换一台机器还成立吗？ 否 → 设备级（本地配置，不进 MEMORY.md）
  是 → 换一个仓库还成立吗？ 否 → 项目级
        是 → 用户级
```

唯一注入槽是 `memory: {scope: project, path: <agent>}`；用户级每 agent 一个独立 git 仓 + 正文指示额外读取。写入默认落 `scratch.md`（不入库），归并后才改 `MEMORY.md`（入库、被注入、≤200 行 / ≤16KB）。

## 记忆与部署

结论以 `references/memory-spec.md`（记忆规范）与 `references/three-end-matrix.md`（三端 frontmatter / 工具名 / 模型映射）为准，本节只做摘要：

- **项目级是唯一注入槽**：`memory: {scope: project, path: <agent>}`，路径 `<项目>/.pi/agent-memory/<agent>/`；注入槽只给项目级，注入内容落在项目仓库内，可被代码评审发现并回滚。
- **用户级是每 agent 一个独立 git 仓**：路径 `<用户目录>/.pi/agent/agent-memory/<agent>/`，远端只存在于该目录自己的 `.git/config`，agent 定义仓库不 bake 默认远端地址；不被自动注入，靠 agent 正文指示读取。
- **写入两段**：先落草稿 `scratch.md`（不入库、不被注入），再归并进 `MEMORY.md`；正文含逐字覆盖句，禁止直接往 `MEMORY.md` 追加。
- **提交纪律**：会话内提交信息固定形如 `mem(<agent>): <一句话>`；`memory.sh sync` 的同步提交必须带 `--message`，缺 `--message` 非零退出；push 只打印命令，由人执行。
- **软链政策**：软链默认禁用，只有同时具备源码级或本机实测证据、且 `link --check` 有断言能发现其未生效时才允许使用；不满足时改用拷贝并由 `link --check` 发现漂移。
- **三端自动注入适配器**：三端都自动注入项目级 `MEMORY.md`——pi 用原生 `memory` 槽，Claude Code 与 OpenCode 由 `link.sh` 渲染的受管适配器注入（共用解析器 `memory-inject.sh`；Claude 走用户级 `settings.json` 的 `SubagentStart` hook，OpenCode 走全局插件 `experimental.chat.system.transform`）；用户级不被自动注入，仍靠正文指示读取。

## `init` 契约（被创建的 agent 必须实现）

`init` 是 agent 仓库自带的入口，幂等、可重复执行、失败可诊断：

1. 探测本机存在哪些 harness（`<用户目录>/.pi/agent`、`<用户目录>/.claude`、`<用户目录>/.config/opencode`）；
2. 同步记忆仓库（clone / pull；缺失则按 `.example` 生成模板，不覆盖本地已有内容）；
3. 补齐 agent 依赖的插件 / 扩展（缺失则报告并给出安装命令；不得静默跳过）；
4. 创建/修正软链与适配文件（`link --check` 语义）；
5. 自检并输出一份可读报告：加载路径、记忆路径、缺失项、下一步。

约束：`init` 不得写入任何设备无关但会被 git 跟踪的文件；任何改动前先打印将要做什么。

## 已知的硬约束（不要试图绕过）

- 三端 frontmatter 无法共用一份文件（`tools` 类型、`permission` 语义、`memory` 类型互斥）。
- pi 拒绝软链的记忆目录与根；Claude 允许软链；OpenCode 没有原生 agent 记忆。
- pi 每个 agent 只注入一个固定文件 `MEMORY.md`，格式不可定制。
- “必须去读某些文档”是**指令**，只能写在 agent 正文，不能写在 MEMORY.md 里。

细节与源码行号：`.omo/handoff/handoff-agent-memory-2026-12-18.md`。

## 下一步（在 open-agent-creator 仓库内完成）

- [x] 读 handoff，定稿记忆仓库形态（用户级每 agent 一个独立 git 仓，不与 agent 同仓库）
- [x] 写 `references/memory-spec.md`、`three-end-matrix.md`
- [x] 实现 `link` / `init` 脚本与 `--check`
- [x] 可移植性 lint 规则
- [x] 调研 Claude Code / OpenCode 的记忆如何与 pi 兼容
- [x] 自我进化流程（lesson → rule → eval → gate）

## 目录

```
skills/open-agent-creator/
├── SKILL.md
├── references/          # memory-spec.md、three-end-matrix.md、evolution.md
├── templates/agent/     # MEMORY.md、.gitignore、memory-body.md、agent.example.md
├── templates/evolution/ # lesson.md、rule.md、replay.md、config.md
└── scripts/             # memory.sh、link.sh、memory-inject.sh
.omo/handoff/            # 本机，不入库：调研事实与设计过程
```
