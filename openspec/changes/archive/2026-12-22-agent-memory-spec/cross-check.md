# Cross-Check: agent-memory-spec

| Contract item | Type | Landed in | Status |
|---|---|---|---|
| skills/open-agent-creator/references/memory-spec.md | scope | proposal.md §What Changes / spec.md Requirement: 每条记忆归属唯一, 两个存储域互不重叠, 写入分两段, 提交与冲突有固定纪律, 无远端时可用, 软链需具备可验证的依据 / tasks.md 1.1-1.4 | mapped |
| skills/open-agent-creator/references/three-end-matrix.md | scope | proposal.md §What Changes / spec.md Scenario: 三端 frontmatter 映射, 工具名与模型映射表 / tasks.md 1.5 | mapped |
| skills/open-agent-creator/templates/agent/agent.example.md | scope | proposal.md §What Changes / spec.md Requirement: 唯一注入槽只给项目级 / tasks.md 2.4 | mapped |
| skills/open-agent-creator/templates/agent/MEMORY.md | scope | proposal.md §What Changes / spec.md Scenario: 归并后的经验, 索引里的指令句 / tasks.md 2.1 | mapped |
| skills/open-agent-creator/templates/agent/.gitignore | scope | proposal.md §What Changes / spec.md Scenario: 未验证的观察 / tasks.md 2.2 | mapped |
| skills/open-agent-creator/templates/agent/memory-body.md | scope | proposal.md §What Changes / spec.md Scenario: 正文指示覆盖三个问题, 注入块与归并通道冲突 / tasks.md 2.3 | mapped |
| skills/open-agent-creator/SKILL.md | scope | proposal.md §What Changes / tasks.md 3.1-3.2 | mapped |
| checks/ac*.sh + checks/run_all.sh | scope | proposal.md §What Changes, §Impact / tasks.md 4.1-4.9 | mapped |
| 不交付任何可执行脚本（memory.sh、link.sh） | non-goal | proposal.md §Impact / spec.md（不出现 CLI 行为要求） | mapped |
| 不实现 12 条可移植性 lint 的完整集合 | non-goal | proposal.md §Impact | mapped |
| 不实现自我进化闭环 | non-goal | proposal.md §Impact | mapped |
| 不修改 pi 主包源码 | non-goal | proposal.md §Impact | mapped |
| `references/memory-spec.md` 含八个可照做章节 | success-criteria | spec.md Requirement: 每条记忆归属唯一 / 两个存储域互不重叠（含 Scenario: 项目根的解析）/ 写入分两段（含 Scenario: 注入块与归并通道冲突）/ 提交与冲突有固定纪律（含 Scenario: 两个提交点, 本地模式的同步）/ 无远端时可用 / 软链需具备可验证的依据（判定树落为 Scenario 组，四行校验落为 Scenario: 落层后的自洽校验）/ checks/ac1.sh | mapped |
| `references/three-end-matrix.md` 含证据等级标注 | success-criteria | spec.md Scenario: 三端 frontmatter 映射, 工具名与模型映射表 / checks/ac2.sh | mapped |
| `templates/agent/MEMORY.md` 为薄索引且无指令句 | success-criteria | spec.md Scenario: 归并后的经验, 索引里的指令句 / checks/ac3.sh | mapped |
| `templates/agent/.gitignore` 恰好忽略两项 | success-criteria | spec.md Scenario: 未验证的观察, 设备相关的本地内容 / checks/ac4.sh | mapped |
| `templates/agent/memory-body.md` 含三段指令 | success-criteria | spec.md Scenario: 正文指示覆盖三个问题, 注入块与归并通道冲突 / checks/ac5.sh | mapped, 二次落点 tasks.md 2.3 |
| `templates/agent/agent.example.md` 是可用 canonical 样例 | success-criteria | spec.md Scenario: canonical 样例可直接加载 / checks/ac6.sh | mapped |
| `SKILL.md` 增补章节且无冲突旧说法 | success-criteria | spec.md Scenario: 技能入口与规范不冲突 / checks/ac7.sh | mapped |
| 交付 `.md` 中示例路径无绝对路径或 `~` | success-criteria | spec.md Scenario: 示例路径的写法 / checks/ac8.sh | mapped, 二次落点 templates/agent/MEMORY.md 的指针格式示例 |
