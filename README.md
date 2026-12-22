# open-agent-creator

创建、适配、分享跨工具（pi / Claude Code / OpenCode）agent 的 skill 仓库。

与 [`open-skill-creator`](../open-skill-creator) 并列：那边造 **skill**，这边造 **agent**。

## 状态

骨架。当前只有一个 `SKILL.md` 与 `references/` 占位。
调研事实与设计过程在 `.omo/handoff/`（**本机，不入库**）：
- `handoff-agent-memory-2026-12-18.md` — 源码实测事实、已拍板决策、待办
- `refs/omwf-agents/memory/` — 二手网络调研（可信度警告见 handoff 第 7 节）

## 产物形态

被创建的 agent：

1. 一份 canonical（pi 方言）+ 三端可加载；
2. 自带 `init`：同步记忆仓库、补齐插件、准备目录、自检；
3. 记忆符合三级标准（项目 / 用户 / 设备）；
4. 仓库自包含，外部人 `clone + init` 即可用。

## 与 one-workspace-os 的边界

- 本仓库：**造 agent**（定义、记忆标准、init 实现、lint、分享）。
- `one-workspace-os`：**注册与部署**（注册表、sync、调用 agent 的 `init`）。

## 安装（本机）

```bash
ln -s ~/Documents/skills/open-agent-creator/skills/open-agent-creator ~/.agents/skills/open-agent-creator
```
