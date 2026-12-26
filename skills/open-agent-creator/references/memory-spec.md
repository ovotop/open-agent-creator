# agent 记忆规范

本规范规定 agent 记忆的归属判定、落层校验与后续各节的存储、写入、提交纪律。全部规则按祈使句执行：照做，不自行变通。

## 1 三级判定决策树

按顺序逐问判定，一条记忆只归属一层：前一问判「否」就停止，不问后续问题。

1. 换一台机器还成立吗？否 → 设备级（走本体配置，不进 `MEMORY.md`）。是 → 进入第 2 问。
2. 换一个仓库还成立吗？否 → 项目级。是 → 用户级。

- 设备级经验走本体配置（agent 定义或本机设置），不写入任何 `MEMORY.md`。
- 项目级经验写入当前仓库的项目级记忆目录。
- 用户级经验写入用户级记忆目录。

一条候选同时包含项目级事实与用户级偏好时，拆成两条分别归属：项目级事实进项目级，个人偏好进用户级。

禁止加权评分：不得为内容、受众、共享方式、生命周期打分后合并判定，也不得用评分在两问之间折中。

落层后按第 2 节做四行自洽校验。

## 2 四行自洽校验

候选判定归属某一层后，用四行核对它的内容、受众、共享方式与生命周期是否都与该层一致：

| 行 | 项目级 | 用户级 |
|---|---|---|
| 内容 | 这个仓库的事实 | 这个人的偏好、这个角色的经验 |
| 受众 | 仓库协作者 | agent 使用者 |
| 共享方式 | 项目仓 commit → PR review | 独立仓 remote |
| 生命周期 | 随项目归档失效 | 跨项目长期 |

四行全部一致才允许落层。

任一行不自洽时，结果是拆成两条而不是改判到另一层：把不自洽的那部分剥离到它所属的层，剩余部分留在原层。

## 3 两个存储域

项目级与用户级存放在两个互不重叠的物理位置，同一条经验只存在于其中一处。

### 项目级存储域

- 项目级记忆路径：`<项目>/.pi/agent-memory/<agent>/`。
- 项目级记忆位于项目仓库内。该目录被项目仓库跟踪即表示与协作者共享；被 git 忽略即表示仅本地。
- 唯一注入槽：`memory: {scope: project, path: <agent>}`。
- 注入槽只给项目级：agent 在注入槽内追加了错误内容时，该内容落在项目仓库中，可被代码评审发现并回滚，不落在未经评审的个人仓库。
- 某 agent 的用户级记忆存在但项目级不存在时，自动注入内容为空；该 agent 的正文仍指示它读取用户级记忆。

### 用户级存储域

- 用户级记忆路径：`<用户目录>/.pi/agent/agent-memory/<agent>/`。
- 每个 agent 一个独立 git clone：该目录本身是一个独立的 git 工作副本，远端地址只存在于它自己的 `.git/config` 中。
- agent 定义仓库中不包含任何该远端的默认值，不 bake 默认远端地址。
- 用户级记忆不被自动注入，靠 agent 正文指示读取。

## 4 目录树与项目根解析

### 目录树

项目级（位于项目仓库内）：

```
<项目>/
  .pi/
    agent-memory/
      <agent>/
        MEMORY.md
        scratch.md
        local/
        notes/
        evolution/
```

用户级（位于用户目录下，每个 agent 一个独立 git clone）：

```
<用户目录>/
  .pi/
    agent/
      agent-memory/
        <agent>/
          .git/
            config
          MEMORY.md
          evolution/
```

### 自我进化目录

- 两个存储域的 `<agent>/` 下都有可选 `evolution/` 子目录，与记忆同域：项目级 `<项目>/.pi/agent-memory/<agent>/evolution/`，用户级 `<用户目录>/.pi/agent/agent-memory/<agent>/evolution/`。
- `evolution/` 的布局、记录格式与流程以 `references/evolution.md` 为准。
- 边界一：会话内提交点的触发集显式包含 `evolution/` 变更（扩展 §6 触发集）；`memory.sh sync` 的脏检查与暂存只覆盖 `MEMORY.md` 与 `notes/*`，不自动提交 `evolution/`，sync 前先在会话内完成 `evolution/` 提交。
- 边界二：`evolution/rules/R-*.md` 是 `MEMORY.md` 的合法指针目标（§5「展开内容放在 `notes/`」的显式例外）；既有 `memory.sh lint` 规则 7 只扫描 `](notes/...)` 指针，不检查其断链。

命名对齐规则：目录名 = `memory.path` = 三端正文引用路径末段 = agent 文件名。

### 项目根解析

按以下顺序解析项目级记忆的仓库根：

1. 从当前目录往上找最近一个含项目配置目录或 `.agents` 的祖先目录，到 home 为止（home 本身不是候选，也不越过 home 向上找）。
2. 找不到才退回最近 git 根。
3. 位于 linked worktree 时映射回主 checkout 的同名相对路径。
4. 不得用 git toplevel 代替上述规则。

解析出项目根后，拼接 `.pi/agent-memory/<agent>/` 得到项目级记忆目录。

## 5 写入两段

写入分两段执行：先落草稿，再归并进 `MEMORY.md`。草稿是进入索引的必经通道，跳过草稿直接写 `MEMORY.md` 的写入一律撤销。

### 草稿文件

- 会话中产生的尚未验证的观察一律写入草稿文件 `scratch.md`，路径为 `<项目>/.pi/agent-memory/<agent>/scratch.md`。
- `scratch.md` 被记忆仓库忽略且不被注入：模板 `.gitignore` 含 `scratch.md`，注入槽只注入 `MEMORY.md`。
- `scratch.md` 的变化不产生提交。

### 设备相关的本地内容

- 只在本机成立且需要随记忆目录落地的信息写入被忽略的 `local/` 目录，路径为 `<项目>/.pi/agent-memory/<agent>/local/`。
- `local/` 不进入 `MEMORY.md`、不被注入、不产生提交。
- 模板 `.gitignore` 恰好两行：第一行 `scratch.md`，第二行 `local/`。

### 归并

- 经剪枝去重后被判定为持久经验的观察写入 `MEMORY.md` 或由 `MEMORY.md` 指针引用的展开文件。
- `MEMORY.md` 是薄索引：只放指针与一句话摘要，展开内容放在 `notes/` 展开文件。
- 归并后 `MEMORY.md` 保持在 200 行与 16KB 之内。
- 指针格式示例：`- [部署步骤](notes/deploy.md)`。

### 索引里的指令句

- `MEMORY.md` 中出现「必须」「禁止」「你应该」这类指令性语句时，该文件被判定为不合规。
- 指令只写在 agent 正文中，不写进任何 `MEMORY.md`。

### 注入块与正文的冲突

- pi 的记忆注入段落排在 agent 正文之后，且指示 agent 直接往 `MEMORY.md` 追加内容。
- 以 agent 正文中的覆盖句为准：注入块中「直接追加」的指示不生效。
- 覆盖句逐字为：忽略注入块中"直接追加"的指示，一切写入先落 `scratch.md`，再归并进 `MEMORY.md`

## 6 提交与冲突规则

记忆内容的提交只有两个提交点：agent 在会话内自己 commit 一次，`memory.sh sync` 在同步时提交一次。除此之外任何流程都不提交。

### 提交点一：agent 会话内提交

- 会话内 `MEMORY.md` 或由 `MEMORY.md` 指针引用的 `notes/*` 展开文件发生变化时产生一次提交，提交信息固定形如 `mem(<agent>): <一句话>`。
- 提交前先跑 lint；lint 不通过时不提交，先修到通过。
- 工作区干净时不提交，不产生空提交。
- `scratch.md` 与 `local/` 的变化不产生提交：草稿文件的变化不产生提交。

### 提交点二：`memory.sh sync` 同步时提交

- `memory.sh sync` 按固定顺序执行：`git pull --rebase`、lint、按需提交、打印 push 命令。
- 工作区存在未提交的记忆变更（`MEMORY.md` 或 `notes/*`）且不是会话内改动时，只有 `memory.sh sync` 能提交，且必须由调用方给出 `--message <一句话>`。
- 同步提交不自行编造提交信息。
- 未给 `--message` 且工作区有未提交的记忆变更时，`memory.sh sync` 以非零状态退出（退出码 2），不提交。
- 工作区没有未提交的记忆变更时不提交。

### 推送只打印不执行

- 同步流程完成时，`memory.sh sync` 只打印一条可复制的 push 命令给人执行，流程本身不执行推送。
- `AGENTS.md` 禁止 agent push，push 命令由人复制执行。

### 跨设备冲突

- 同步的 `git pull --rebase` 产生冲突时，流程以非零状态中止且不产生提交。
- 冲突现场保留给人裁决，不自动合并 `MEMORY.md`，不自动合并记忆内容。

## 7 local-only 降级

没有配置远端的记忆目录仍然完全可用，只牺牲跨设备同步。本节规定本地模式的初始化、同步与事后补远端。

### 初始化未配置远端

- `memory.sh init` 不带 `--remote` 时，把记忆目录作为普通目录创建，并报告当前为 local-only（本地模式）。
- 本地模式下 agent 的读写行为与已配置远端时一致：读 `MEMORY.md` 与 `notes/*`、写草稿 `scratch.md`、归并进 `MEMORY.md` 的流程不变。

### 本地模式的同步

- 记忆目录未配置远端时执行 `memory.sh sync`：跳过拉取与推送打印，只跑检查，以及给了 `--message` 时的提交。
- 本地模式只豁免拉取与推送打印；工作区脏且缺 `--message` 时仍以非零状态退出（退出码 2）。
- 除上述情况外以零状态退出，并说明当前为本地模式。

### 事后补上远端

- 在本地模式的记忆目录上执行 `memory.sh init --remote <url>`，该目录转为同步模式。
- 已有本地内容不被覆盖：补远端不覆盖已有文件，`MEMORY.md`、`notes/*`、`scratch.md` 原样保留。

## 8 软链政策

软链默认禁用。只有同时具备源码级或本机实测证据、且 `link --check` 有断言能发现它未生效的软链才允许使用。

任一条不满足时，该软链不被采用。

### 拒绝软链的范围

- pi 的记忆根、路径段、`MEMORY.md` 三层都拒绝软链：记忆根是软链即静默跳过，路径上任何一级软链指向根外即静默跳过，`MEMORY.md` 是软链即被 `O_NOFOLLOW` 拒绝。
- 上述拒绝的失效形态是静默空读取：不报错、不提示，注入内容为空。
- 唯一被授权的软链是 pi 的 agent 定义文件：枚举条件接受 `isFile() || isSymbolicLink()`，且读取跟随软链。
- Claude 侧与 OpenCode 侧不建任何记忆软链；跨 harness 的文件软链只保留 pi 的 agent 定义文件这一处。

### 无依据软链的处置

- 某条共享路径只能靠软链实现，且该软链没有证据支撑时，该软链不被采用。
- 某条共享路径只能靠软链实现，且该软链不生效时表现为静默空读取时，该软链不被采用。
- 不采用软链的共享路径改用拷贝，由漂移检查（`link --check`）发现不一致。
- 拷贝与源文件不一致时，`link --check` 以非零状态退出并打印双向 diff，由人决定是否重渲染。

## 9 三端自动注入适配

三端的项目级自动注入由同一份解析器与两端薄适配器实现，产物由 `link.sh render` 渲染、`link.sh --check` 校验漂移。本节只描述适配器契约；第 3 节的唯一注入槽与第 8 节的软链政策不变。

### 共享解析器

- 统一解析器副本：`<用户目录>/.config/open-agent-creator/memory-inject.sh`，由仓库内 `scripts/memory-inject.sh` 渲染拷贝而来（chmod 755），Claude Code 与 OpenCode 两个适配器共用同一份。
- 调用方言固定为 bash：适配器与测试一律显式 `bash <脚本路径> ...` 调用，不依赖 shebang 被 `sh`/`dash` 执行。
- 两种调用形态：
  - `bash <用户目录>/.config/open-agent-creator/memory-inject.sh --agent <name> --cwd <dir> [--format text]`：按第 4 节解析项目根，读取 `<项目>/.pi/agent-memory/<agent>/MEMORY.md` 并输出正文；文件缺失或为空时输出为空、退出 0；参数错误、非法 agent 名（空、含 `/` 或 `\`、`.`、`..`、`~` 前缀）或 `--cwd` 不存在时退出 2。
  - `bash <用户目录>/.config/open-agent-creator/memory-inject.sh --format claude-hook`：从 stdin 读 Claude 钩子 JSON，取 `agent_type` 与 `cwd`；解析到非空记忆时输出 `{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"<block>"}}`。
- 限幅：200 行 / 16384 字节，取先到者，按整行截断，与 pi 上限一致。
- 软链拒绝：项目根到 `MEMORY.md` 的路径上任一组件为软链时静默空输出退出 0，与 `memory.sh lint` 规则 8 对项目根以下组件同口径；该口径有意严于 pi（pi 只拒绝指向根外的软链），属已知跨端分歧。项目根以上的祖先软链不拒，以免系统临时目录的软链误伤。
- fail-open：记忆缺失、损坏或解析失败时一律空输出、不打印错误、不阻塞宿主；`--format claude-hook` 永不非零退出。

### Claude Code 适配器

- 注入点：用户级 `<用户目录>/.claude/settings.json` 的 `hooks.SubagentStart` 受管条目，matcher `.*`（正则匹配任意 `agent_type`），hook 命令固定为 `bash "$HOME/.config/open-agent-creator/memory-inject.sh" --format claude-hook`，类型 `command`。
- 不走 per-agent frontmatter 的 `hooks`：Claude Code 先执行用户级 settings 注册的 `SubagentStart`，之后才把该 agent 自己的 `hooks` 注册进 registry，per-agent 的 `hooks` 无法给自己注入。
- 受管身份下沉到嵌套 hook 项：仅 `hooks.SubagentStart[].hooks[]` 中 `command` 与期望命令完全相等的项视为受管；渲染时先移除这些受管项（所在条目因此变空才移除该条目），再在数组末尾追加恰好一条规范条目，重复 render 幂等。
- 保留用户已有的其他键、其他 hook 事件、其他条目与嵌套项及其顺序；`settings.json` 缺失则创建。
- `settings.json` 按严格 JSON 解析：解析失败（含 JSONC 注释）、根不是对象、`hooks` 不是对象、`hooks.SubagentStart` 不是数组或数组元素不是对象时，`link.sh render` 以退出码 2 退出、不写文件、不覆盖用户内容。
- 不启用 Claude 原生 `memory` 字段，渲染出的 Claude target 文件不写 `memory`/`hooks` 字段。

### OpenCode 适配器

- 注入点：全局插件 `<用户目录>/.config/opencode/plugins/open-agent-memory.js`，由 `link.sh render` 从内置模板生成（一个共享插件覆盖所有 agent）。
- 插件经 `event` / `chat.message` / `chat.params` 学到 `sessionID → agent` 映射，在 `experimental.chat.system.transform`（参数 `{sessionID, model}`，输出 `{system: string[]}`）中显式 `bash` 调用共享解析器，把该 agent 的项目级 `MEMORY.md` 注入 `system` 数组。
- 每次模型请求独立注入一次，不跨请求累积；未知 session（含首个请求尚未建立映射的竞态）、无记忆或解析器失败时不修改 `system`、不抛错（fail-open）。
- `experimental.*` 属实验 API，OpenCode 升级可能改变签名；以本机 1.18.31 行为为准。

### 受管与漂移检查

- 解析器副本、Claude `settings.json` 受管 hook 条目、OpenCode 插件文件三者都纳入 `link.sh render` 的受管产物与 `link.sh --check` 的漂移检查：缺失或内容不同判漂移并以退出码 1 退出；一致时静默。
- 用户 `settings.json` 其他键、其他 hooks 的改动不算漂移。
- 仓库没有任何某端目标但对应适配器产物仍存在时，按 extra 语义报漂移；`--harness` / `--agent` 收窄时不误报仓库共享产物。
- 本节所有路径示例用 `<用户目录>/...` 占位；适配器产物是拷贝而非软链，第 8 节软链政策不变。

