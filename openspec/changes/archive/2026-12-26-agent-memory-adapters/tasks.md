## 1. 统一解析器 memory-inject.sh

- [x] 1.1 新建 `skills/open-agent-creator/scripts/memory-inject.sh`（bash + python3 heredoc）：实现 `--agent <name> --cwd <dir> [--format text]` 与 `--format claude-hook` 参数解析；`--format text` 无效参数/非法 agent 名/`--cwd` 不存在退 2 并输出 `error: ...`
- [x] 1.2 实现项目根解析：与 `memory-spec.md` §4、`memory.sh` 同口径（最近含项目配置目录/`.agents` 祖先到 home 不越界 → 否则最近 git 根；linked worktree 映射回主 checkout 同名相对路径）
- [x] 1.3 实现读取与限幅：读取 `<root>/.pi/agent-memory/<agent>/MEMORY.md`，限幅 200 行 / 16384 字节（取先到者）；缺失/空内容输出为空退 0；项目根以下路径任一组件或 `MEMORY.md` 为软链时静默空输出退 0
- [x] 1.4 实现 `--format claude-hook`：读 stdin JSON 取 `agent_type` 与 `cwd`，非空时输出 `{"hookSpecificOutput":{"hookEventName":"SubagentStart","additionalContext":"..."}}` 退 0；任何缺失/异常无输出退 0（该模式永不非零退出）

## 2. Claude 适配器与 link.sh 渲染/检查

- [x] 2.1 在 `link.sh` 渲染逻辑中加入受管解析器副本部署：需要 claude 或 opencode 目标时写 `<用户目录>/.config/open-agent-creator/memory-inject.sh`（chmod 755，内容与仓库脚本一致），去重只写一次
- [x] 2.2 实现 `<用户目录>/.claude/settings.json` 的 `hooks.SubagentStart` 嵌套 hook 项级幂等合并：按 `hooks[].command` 完全相等识别受管项，移除后追加规范条目 `{matcher: ".*", hooks: [{type: "command", command: "bash \"$HOME/.config/open-agent-creator/memory-inject.sh\" --format claude-hook"}]}`；保留用户其他键/其他 hooks/混合条目其他 hooks；settings 缺失则创建；JSON 解析失败（含 JSONC）或形状不符（根非对象/`hooks` 非对象/`SubagentStart` 非数组/元素非对象）退 2 不写文件
- [x] 2.3 实现 `--check` 适配器漂移检查：解析器副本、Claude settings 受管条目（恰好一条嵌套受管项且所在条目等于规范条目）、OpenCode 插件缺失/内容不同退 1 并输出漂移说明；一致静默 0；用户 settings 其他键/其他 hooks 改动不误报
- [x] 2.4 实现 `--check` 的 skipped 与 extra 语义：harness 目录不存在沿用 `skipped <h> (harness dir not found)`；仓库无某端目标但对应适配器产物存在报 extra 漂移；`--agent`/`--harness` 收窄不误报共享产物；`render` 保持不清理 stale 产物；`--report` 既有输出口径不被破坏

## 3. OpenCode 适配器

- [x] 3.1 在 `link.sh` 生成 OpenCode 插件文件 `<用户目录>/.config/opencode/plugins/open-agent-memory.js`（存在 opencode 目标且 harness 目录 `<用户目录>/.config/opencode/agent` 存在时；不存在沿用 skipped；自动创建 `plugins/` 子目录）
- [x] 3.2 实现插件钩子：`event`（session.created/session.updated/message.updated）/`chat.message`/`chat.params` 维护 `sessionID → agent` 映射；`experimental.chat.system.transform` 显式 `bash` 调用受管解析器（`--agent <agent> --cwd <directory> --format text`）并把非空结果注入 `output.system`（是否加固定前缀/换行留给实现者，断言以包含记忆正文为准）
- [x] 3.3 保证 fail-open 与不累积：未知 session/无记忆/解析器失败不修改不抛错；每次请求只注入一次；映射建立后下一次请求可注入；插件文件纳入 `--check` 内容比对

## 4. 文档、模板与主 spec 同步

- [x] 4.1 更新 `templates/agent/memory-body.md` 跨端差异说明为“三端均自动注入项目级、用户级仍按路径读取”，保留逐字覆盖句与三问/四行/归并纪律、禁止直接追加
- [x] 4.2 更新 `references/memory-spec.md`：增补三端自动注入适配契约（注入点、单一解析器、限幅/软链规则 8 根以下口径/fail-open、产物位置、受 `link.sh` 管理、路径用 `<用户目录>/...` 占位）；§3/§8 不变
- [x] 4.3 更新 `references/three-end-matrix.md` `memory` 行：补齐 pi/Claude/OpenCode 源码级或实测证据、停用 Claude 原生 memory 原因、适配器说明；证据等级按整行取最低档
- [x] 4.4 更新 `SKILL.md`：记忆章节补适配器摘要，勾选“调研 Claude Code / OpenCode 的记忆如何与 pi 兼容”待办
- [x] 4.5 更新 `openspec/specs/agent-memory/spec.md`：新增本 change 的 Requirement/Scenario（archive 时由 delta 合并；当前以 delta 为准），核对既有“正文指示覆盖三个问题”场景与新正文一致

## 5. 新增测试（ac42–ac48）

- [x] 5.1 新建 `tests/test_ac42.sh`（SC1）：解析器项目根解析（`.pi`/`.agents` 祖先、git 根、worktree）、限幅 200 行/16384 字节、空/缺失退 0 空输出、非法 agent/`--cwd`/参数退 2、路径软链静默空输出；与 `memory.sh` 同夹具根判定一致
- [x] 5.2 新建 `tests/test_ac43.sh`（SC2）：Claude render 写解析器副本（可执行；opencode-only 仓库 render 也写解析器副本）与 settings 合并：保留其他键与其他 hooks、混合条目保留用户 hooks、重复 render 幂等、缺失创建、非法 JSON/JSONC/形状不符退 2 不写文件、Claude target 不变
- [x] 5.3 新建 `tests/test_ac44.sh`（SC3）：`bash memory-inject.sh --format claude-hook` 正常输出 hook JSON 含 additionalContext；无记忆/缺失输入/异常无输出退 0
- [x] 5.4 新建 `tests/test_ac45.sh`（SC4）：OpenCode render 生成插件；node 加载 mock `PluginInput`，经 event/chat.message/chat.params 建立映射，`system.transform` 注入一次不累积；未知 session/无记忆/解析器失败 fail-open；映射建立后下一次注入
- [x] 5.5 新建 `tests/test_ac46.sh`（SC5）：`--check` 检出解析器副本/Claude hook 条目/OpenCode 插件缺失与内容不同（退 1 有漂移说明）；一致静默 0；用户 settings 其他改动不误报；harness 缺失 skipped；无目标时 extra 漂移；`--agent`/`--harness` 收窄正确
- [x] 5.6 新建 `tests/test_ac47.sh`（SC6）：断言 `memory-body.md` 跨端说明与逐字覆盖句、`memory-spec.md` 适配器节与 §8/§3 保留、`three-end-matrix.md` memory 行证据更新、`SKILL.md` 待办勾选、主 spec 与模板一致
- [x] 5.7 新建 `tests/test_ac48.sh`（SC7）：静态断言 `tests/quality.sh` 依次调用 `coverage.sh` 与 `mutation.sh`（不递归执行 quality.sh），并做脚本语法/可执行性检查与既有回归基线确认（不修改 tests/quality.sh）

## 6. 质量门扩展

- [x] 6.1 更新 `tests/coverage.sh`：参数化/扩展到 `link.sh` 与 `memory-inject.sh` 两个脚本（各自 hash/offset 提取与 trace），断言合计行覆盖率 > 80% 且每脚本有覆盖，保持退出码保真
- [x] 6.2 更新 `tests/mutation.sh`：变异范围扩展 `link.sh` 新增适配器区域函数与 `memory-inject.sh` 核心函数；杀手测试集统一取 ac36–ac48；双脚本备份与 `trap` 恢复；强度 > 60%
- [x] 6.3 视需要仅更新 Scope 内的 `tests/lib.sh` 辅助函数；不修改 `tests/quality.sh`（既有入口已串联 coverage.sh 与 mutation.sh，直接复用），确保输出实测数值且全过退 0、任一不达标退 1

## 7. 验证与回归

- [x] 7.1 运行 `bash tests/run.sh` 全绿（既有 41 + 新增 ac42–ac48，不改既有断言）
- [x] 7.2 运行 `bash tests/quality.sh` 记录覆盖率与测试强度实测数值并确认 >80% / >60%；确认运行后双脚本复原无残留
- [x] 7.3 运行 `git diff --stat` 核对仅改动契约 Scope 内文件与 change 目录产物（arch 阶段按 W4 单次提交）
