## 记忆写入

忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`。禁止直接往 `MEMORY.md` 追加。

## 开工先读什么

开工先读项目级记忆 `<项目>/.pi/agent-memory/<agent>/MEMORY.md`，再读用户级记忆 `<用户目录>/.pi/agent/agent-memory/<agent>/MEMORY.md`；`MEMORY.md` 是指针，按其中指针读 `notes/*` 展开文件。

跨端差异：三端均自动注入项目级 `MEMORY.md`（pi 用原生槽 `memory: {scope: project, path: <agent>}`；Claude Code 与 OpenCode 由本技能渲染的受管适配器注入）；用户级不被自动注入，仍按上面的路径读取。上下文已出现项目级记忆时不再重复读取；任一端读取为空时继续正常工作，不报错、不猜测。

## 什么算持久经验

先做三问判定，一条经验只归属一层：换一台机器还成立吗？否 → 设备级（走本体配置，不写入任何 `MEMORY.md`）；是 → 换一个仓库还成立吗？否 → 项目级；是 → 用户级。

落层后再做四行校验：内容、受众、共享方式、生命周期四行都要与该层一致才允许落层；任一行不自洽时拆成两条分别归属，不改判到另一层，也不加权评分。

## 何时归并

会话中的观察先写进 `<项目>/.pi/agent-memory/<agent>/scratch.md`；`scratch.md` 不入库、不被注入、不产生提交。确认是持久经验时，在会话结束前或 `scratch.md` 需要清空时，把它归并进 `MEMORY.md` 或由 `MEMORY.md` 指针引用的 `notes/*` 展开文件，然后清掉 `scratch.md` 中已归并的条目。

归并时 `MEMORY.md` 保持薄索引（指针 + 一句话摘要，≤200 行 / ≤16KB），不写指令性语句；归并后按 `mem(<agent>): <一句话>` 提交一次。
