<!-- TRELLIS:START -->
# Trellis Instructions

These instructions are for AI assistants working in this project.

This project is managed by Trellis. The working knowledge you need lives under `.trellis/`:

- `.trellis/workflow.md` — development phases, when to create tasks, skill routing
- `.trellis/spec/` — package- and layer-scoped coding guidelines (read before writing code in a given layer)
- `.trellis/workspace/` — per-developer journals and session traces
- `.trellis/tasks/` — active and archived tasks (PRDs, research, jsonl context)

If a Trellis command is available on your platform (e.g. `/trellis:finish-work`, `/trellis:continue`), prefer it over manual steps. Not every platform exposes every command.

If you're using Codex or another agent-capable tool, additional project-scoped helpers may live in:
- `.agents/skills/` — reusable Trellis skills
- `.codex/agents/` — optional custom subagents

Managed by Trellis. Edits outside this block are preserved; edits inside may be overwritten by a future `trellis update`.

<!-- TRELLIS:END -->

<!-- AI-COLLAB:START -->
# AI 协作协议（人工维护 · trellis update 不会覆盖本节）

**最高原则：大功能 / 新功能 / 需调研 → 慢而全；简单调整 / 简单改动 → 快而准。**
流程重量由「本次改动的影响面」决定，不由任务大小决定。

## 1. 改动分级（每轮动手前先判定）

| 级别 | 判定 | 处理方式 |
| --- | --- | --- |
| 微调 | 单文件 · 纯样式/文案/常量/间距 · 一行式 bug | **直接改 → 结束**。不建任务、不写文档、不 dispatch 子代理、不跑全量类型检查 |
| 常规 | 1–3 个文件 · 逻辑改动 | 直接改 + 改动文件跑 `eslint`。不写文档 |
| 重活 | 跨端/跨包 · 接口/类型/数据流 · 新功能 · 需求模糊 | 走完整 Trellis 流程（prd/design/implement + 子代理 + 全量校验 + Review gate） |

- 任务处于 `in_progress` **不等于**每一轮都要跑完整流程。
- 拿不准时按**更轻一级**处理，先给出可看的结果，不满意再升级。

## 2. 提问协议
- 需要澄清时**一次性批量问**：用 AskUserQuestion 一轮把所有待确认项列全，**禁止一轮一问**。
- 能靠读代码/文档得出结论的，不要问用户。

## 3. 探索协议
- 先 `Grep` 精准定位，再 `Read` 目标片段。**禁止整文件读大文件来"找东西"**。
- 接口请求/响应结构这类黑盒信息，**一次性索要「真实请求 + 真实响应」**，不要靠猜 + 反复试错。

## 4. 响应协议
- 每批工具调用前用**一行文字**说明正在做什么，**禁止长时间静默连发工具**。
- 收尾只说三件事：改了哪些文件、验证了什么、还剩什么待确认。不复述过程。

## 5. 校验分级
| 改动面 | 校验 |
| --- | --- |
| 纯样式/文案/常量 | 不跑，或仅 `npx eslint <file>` |
| 逻辑（`.ts`/`.vue`） | `npx eslint <changed files>` |
| 接口/类型/跨包 | `npx vue-tsc -b` |

## 6. 任务粒度
- 主体交付完成即 `task.py finish`，不拖到收尾。
- 后续 UI 微调**不塞回老任务**，也**不新开任务**。

## 7. Trellis 在 DSH 下的执行方式
- 平台接线在 `.trae/`（hooks / agents / commands / skills），DSH 不读。DSH 下唯一的强注入是**本文件**（Trellis 块 + 本节）。
- 所有 `task.py` 调用走 `./trellis-task.sh <子命令>`：它把 `DSH_SESSION_ID` 映射成 `TRELLIS_CONTEXT_ID`。直连 `python3 .trellis/scripts/task.py` 会降级——`start` 不写会话指针，跨轮 `current` 恒为 none。
- 征求「是否建任务」**只在判为重活时**发生；微调/常规直接动手，不在每轮开头问。此条优先于 `.trellis/workflow.md` 中 `[workflow-state:no_task]` 的每轮征询描述。
- 重活派子代理时：提示词以 `Active task: <路径>` 开头，并把 `.trellis/agents/implement.md` / `check.md` 当角色说明读入；`implement.jsonl` / `check.jsonl` 要手工读取（DSH 不做自动注入）。
- `trellis-*` 技能在 `.trae/skills/<name>/SKILL.md`，DSH 技能目录里没有；需要时直接 read 该文件。

## 8. 项目结构（5 个包，各自独立 git 子仓库）

| 目录 | 技术栈 | 说明 |
| --- | --- | --- |
| `ai-store-api` | NestJS | 后端 API |
| `storehub-servless` | Node serverless | 中间层 / 函数 |
| `store-app-center` | Java / Maven | 应用中心服务端，构建走 `mvnw` |
| `storehub-uniapp` | uni-app | 小程序（微信为主）+ H5 |
| `storehub-web` | Vue | 管理后台 |

- 规范在 `.trellis/spec/<包>/`，动某个包的代码前先读对应目录。
- **Java 包不用 npm 命令**：`store-app-center` 用 `./mvnw`。

## 9. 各包验证命令

一次性命令。不要跑 `start:dev`、`dev:wx:*` 这类 watch / 长驻进程，会卡住会话。

| 包 | 命令 |
| --- | --- |
| `ai-store-api` | `cd ai-store-api && npm run lint && npm run test` |
| `storehub-servless` | `cd storehub-servless && npm run lint` |
| `store-app-center` | `cd store-app-center && ./mvnw -q test`（只编译：`./mvnw -q -DskipTests compile`） |
| `storehub-uniapp` | `cd storehub-uniapp && npm run build:wx:dev` |
| `storehub-web` | `cd storehub-web && npm run build:test` |

## 10. 工作纪律

- 大改动先给计划（改哪几个文件、怎么验证），确认后再动手。
- 一次只改一个包，明确文件范围，不顺手重构无关代码。
- 每轮收尾列出：改了哪些文件、验证命令的真实输出、剩余风险。
- 不执行 `git push`、`git merge`、`git reset --hard`；commit 由用户确认后执行。
- 不修改 appid、环境配置、密钥文件，不把它们的值打进对话。
- 小程序真机效果用户自己验证，改完把改动点列清楚。

<!-- AI-COLLAB:END -->
