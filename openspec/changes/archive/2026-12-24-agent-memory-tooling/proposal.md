## Why

规范与模板（`agent-memory-spec`）落库后，记忆同步与三端部署仍靠人工维护；拷贝替代软链、三端各存一份都会静默失真。本 change 把两类漂移变成可执行的命令与非零退出码。本 change 是串行拆分中的第 2 个（`series: 2 of 2`），依赖 `agent-memory-spec` 先归档，因为测试夹具直接引用其 `templates/agent/*` 与 `MEMORY.md` 章节约定。

## What Changes

- 新增 `skills/open-agent-creator/scripts/memory.sh`：`init`（用户级/项目级记忆目录初始化、根解析、幂等重入）、`sync`（仅用户级；`pull --rebase --autostash` → lint → 按需提交 → 打印 push 命令；冲突中止）、`lint`（8 类违规检查，有意严于 pi）。
- 新增 `skills/open-agent-creator/scripts/link.sh`：`render`（canonical 渲染到 pi/Claude/OpenCode 三端目标文件，`--repo` 缺省当前目录，`--harness` 缺省 `all`）、`--check`（双向 diff 漂移检测，悬空软链判漂移）、`--report`（渲染耗时与 token 估算，达到阈值打印告警）。
- 新增 `tests/run.sh`：在临时目录跑真实 `git`（并重设 `HOME` 隔离），逐条覆盖 8 条成功标准。
- 更新 `skills/open-agent-creator/SKILL.md` 三处因脚本落地而失真的条目（待办勾选、目录说明、第 27 行 lint 覆盖条数）。

## Capabilities

### New Capabilities

（无）

### Modified Capabilities

- `agent-memory`: 新增记忆目录初始化、同步、内容检查，以及三端渲染、漂移检查与渲染报告的规范要求

## Impact

- 不修改 `agent-memory-spec` 已交付的规范与模板（唯一例外是 `skills/open-agent-creator/SKILL.md` 的三处白名单条目）。
- 不实现 12 条可移植性 lint 的完整集合（留 C3）；不实现自我进化闭环（留 C4）。
- 不执行 `git push`（`sync` 只打印 push 命令）。
- 验收摘要：`bash tests/run.sh` 全绿，覆盖 8 条 Success Criteria（init / sync / rebase 冲突 / lint 8 类 / render / --check / targets 与 `--harness` / `--report`）。
