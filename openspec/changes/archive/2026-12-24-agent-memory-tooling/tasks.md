## 1. memory.sh 基础与 init

- [x] 1.1 创建 `skills/open-agent-creator/scripts/memory.sh`（POSIX shell，`set -euo pipefail`），实现参数解析、`--scope` 显式校验、退出码约定（0 通过 / 1 检查失败 / 2 用法或环境错误），所有子命令先打印将要做的事
- [x] 1.2 实现 `init --scope user`：无 `--remote` 时 `git init` 建无 remote 的独立 git 工作副本并报告 local-only；带 `--remote` 时 `git clone`；目录已存在（本地模式）+ `--remote` 时添加 origin 并 fetch、保留已有 `MEMORY.md`/`notes/*`/`scratch.md`；重入幂等（同步模式一致零退出/不一致改设并 fetch、无 `--remote` 重入报告当前形态）；fetch/clone 失败退 2 且不回滚本地内容
- [x] 1.3 实现 `init --scope project`：只建 `<项目>/.pi/agent-memory/<agent>/`，不建 Claude 路径；默认不改项目 `.gitignore`，`--local` 才追加；重入幂等零退出
- [x] 1.4 实现 pi 根解析（`--scope project` 未给 `--project-root` 时）：从 cwd 往上找最近含项目配置目录（`.pi`）或 `.agents` 的祖先，到 home 为止（home 本身不是候选、不越过 home），否则退回最近 git 根；linked worktree 映射回主 checkout 同名相对路径；连 git 根也找不到报错退出 2；不得用 `git rev-parse --show-toplevel` 代替
- [x] 1.5 实现非法参数组合拒绝：`--remote` 配 `--scope project`、`--local` 配 `--scope user`、`--project-root` 配 `--scope user` → 退出 2

## 2. memory.sh sync 与冲突处理

- [x] 2.1 实现 `sync` 仅支持 `--scope user`（`--scope project` 退 2）；固定顺序：参数与脏检查（脏且缺 `--message` 在 pull 前退 2，不 pull 不提交）→ `git pull --rebase --autostash`（无 remote 跳过）→ lint → 按需 commit → 打印 push 命令（永不执行 push）
- [x] 2.2 实现提交：脏定义为 `MEMORY.md` 或 `notes/*` 下任一未提交改动；提交信息恰为 `mem(<agent>): <一句话>`；工作区干净不提交但仍打印 push 命令
- [x] 2.3 实现 local-only：无 remote 时跳过 pull 与 push 打印、说明本地模式、仍跑 lint 并支持 `--message` 提交；脏且缺 `--message` 仍退 2；lint 失败退 1 优先于零退出
- [x] 2.4 实现冲突中止：rebase 冲突或 autostash 恢复冲突一律退 2、不 commit、冲突现场留在工作区，未提交改动保留在 git stash 并在 stderr 提示位置

## 3. memory.sh lint（8 类）

- [x] 3.1 实现 lint 检查范围：`MEMORY.md` 与被 `MEMORY.md` 指针引用的 `notes/*`（第 1 类）/ `notes/*`（第 6 类）/ 记忆仓 `.gitignore`（第 4 类）/ 目录结构（第 8 类）；对 8 类违规逐个报错并退出 1，合规零退出
- [x] 3.2 实现 8 类具体触发：绝对路径或 `~` 开头；`MEMORY.md` 首个非空行 `---`；`MEMORY.md` 超 200 行或 16KB；`.gitignore` 未覆盖 `scratch.md` 或 `local/`；`MEMORY.md` 出现“必须/禁止/你应该”；`MEMORY.md` 与 `notes/*` 命中 `AKIA[0-9A-Z]{16}`、`-----BEGIN … PRIVATE KEY-----`、`sk-[A-Za-z0-9]{16,}`、`password|secret|token|api[_-]?key` 后跟 `:`/`=` 与非空值；`MEMORY.md` 的 `](notes/...)` 链接目标不存在；软链与根解析（记忆根/路径任一级/`MEMORY.md` 任一为软链，或 project 域解析根不是 pi 会选的根；user 域只查三层软链；有意严于 pi）
- [x] 3.3 实现 `lint --scope both`：两域都查，任一域目录缺失按环境错误退 2

## 4. link.sh render

- [x] 4.1 创建 `skills/open-agent-creator/scripts/link.sh`：参数 `--repo <dir>`（缺省当前目录）、`--agent <name>`、`--harness pi|claude|opencode|all`（缺省 all）；canonical 从 `<repo>/agents/*.md` 发现，`--agent` 不存在退 2；harness 与用户目录一律从 `$HOME` 解析
- [x] 4.2 实现三端渲染：pi 写指向 canonical 的软链；Claude 写文件（`tools` 转大写 CSV、不写 `memory`、未知 key 丢弃）；OpenCode 写文件（`tools` 转 `{tool: bool}` map、显式 `mode: subagent`、`name` 与文件名一致、剥掉 `targets:` 等非受支持 key）；正文三端一致；不创建 `dist/`，不修改 git 索引
- [x] 4.3 实现 `targets:` 处理：缺省三端；`targets: [pi]` 等收窄只渲染对应端且另两端不产出文件；非法值（非 `pi`/`claude`/`opencode` 或空列表）报错退 2
- [x] 4.4 实现缺席 harness：目标 harness 目录不存在时跳过该端并说明，不报错（render 与 --check 同语义）

## 5. link.sh --check 与 --report

- [x] 5.1 实现 `link.sh --check`：比对渲染结果与磁盘目标文件，一致零退出静默；漂移输出双向 diff（缺文件 / 多文件 / 内容不同）并退出 1；悬空软链或解析目标不符判为内容不同（漂移）退出 1；缺席 harness 跳过并说明
- [x] 5.2 实现 `link.sh --check --report`：输出每个 agent 的渲染耗时与 token 估算（`floor(渲染产物字节数 / 4)`，标明是估算值）；单 agent 耗时 ≥ 30s 或估算 token ≥ 500 时打印“考虑改为提交生成物”告警

## 6. tests/run.sh（8 条成功标准逐条覆盖）

- [x] 6.1 创建 `tests/run.sh`（在仓库根调用 `bash tests/run.sh`）：每个用例自建临时目录、重设 `HOME` 到临时目录、跑真实 `git`（不用 mock）；聚合运行所有 `test_ac<N>` 用例并汇总退出码
- [x] 6.2 测试项 1（init）：无 `--remote` 建 git 工作副本报 local-only；带 `--remote` clone 与 remote 正确；本地目录上再 `init --remote` 转同步且已有文件保留；重复 `init --remote` 幂等；已存在未给 `--remote` 重入幂等；fetch 失败退 2 不回滚；`--scope project` 只建目录、不建 Claude 路径、默认不改 `.gitignore`（`--local` 才改）、project 重入幂等；根解析 home 边界与 linked worktree 映射断言；无 git 根退 2；三组非法参数组合退 2
- [x] 6.3 测试项 2（sync，夹具 remote 已分叉且工作区脏）：有变更 + `--message` → pull --rebase --autostash、lint 通过、恰一次 `mem(<agent>): <一句话>` 提交、stdout 含 push 命令；脏但缺 `--message` → 退 2 不 pull 不提交；干净 → 不提交仍打印 push；无 remote → 跳过 pull 与 push 打印、lint、零退出说明本地模式，且 local + 脏 + `--message` → 恰一次提交零退出，脏缺 message 退 2、lint 失败退 1；`sync --scope project` 退 2
- [x] 6.4 测试项 3（冲突）：rebase 冲突夹具（remote 分叉含冲突提交 + 工作区脏 + `--message`）→ 退 2、不 commit、冲突现场保留、未提交改动在 git stash 且 stderr 提示；autostash 恢复冲突夹具 → 同退出码与不 commit 语义
- [x] 6.5 测试项 4（lint）：8 类违规逐类夹具各断言退出 1 与报错；合规文件零退出；`lint --scope both` 任一域缺失退 2；断言根解析子检查仅 project 域、user 域只查三层软链
- [x] 6.6 测试项 5（render）：临时 HOME 自建三端 harness 目录 → `render --repo` 产出 pi 软链 + Claude + OpenCode 三者齐备、不建 `dist/`、不改 git 索引、`memory` 只在 pi 那份且 Claude 不含 `memory`；不给 `--repo` 用当前目录；`--harness pi` 只产出 pi；`--agent` 不存在退 2
- [x] 6.7 测试项 6（--check）：漂移（缺/多/内容不同）→ 退 1 + 双向 diff；一致 → 零退出静默；缺 harness → 跳过并说明；悬空/目标不符软链 → 判漂移退 1
- [x] 6.8 测试项 7（targets）：`targets: [pi]` 只建 pi 软链、另两端无文件；OpenCode 产物不含 `targets:` 与 `memory`；targets 非法值或空列表 → 退 2
- [x] 6.9 测试项 8（--report）：输出每个 agent 耗时与 token 估算（`floor(渲染产物字节数 / 4)` 且标明估算值）；≥500 token 夹具触发“考虑改为提交生成物”告警并断言输出含耗时数值
- [x] 6.10 运行 `bash tests/run.sh` 全绿，且每条断言做“删掉目标句/节 → 必红”自检

## 7. SKILL.md 三处白名单更新

- [x] 7.1 勾选 `SKILL.md` `下一步` 里 `[ ] 实现 link / init 脚本与 --check` 为 `[x]`
- [x] 7.2 更新 `SKILL.md` 目录说明里 `(scripts/ 待实现)` 为已实现的 `scripts/memory.sh`、`scripts/link.sh`
- [x] 7.3 更新 `SKILL.md` 第 27 行 lint 覆盖条数为“8 类最小集（12 条全集留 C3）”
