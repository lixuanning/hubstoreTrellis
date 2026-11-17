---
name: store-app-center-dev
description: "在 Java 仓库 store-app-center（Spring Boot 3.5 + 自研 com.ymt.framework + MyBatis 手写 XML，端口 8080）里开发业务的标准流程：判断入口前缀（api/omp/controller）→ 按 DTO/XML/DAO/Service/Controller 五件套落文件 → 参数校验/异常/幂等/日志按项目约定写 → 编译与 curl 自检；也用于排错（Invalid bound statement、SQL 不打印、分页 total 异常、Feign 调不通、时间差 8 小时、启动连不上内网 DB）。当用户说「在 store-app-center 加个接口」「这个 Java 服务怎么改」「巡店/任务/消息模块加功能」「store-app-center 报错」时使用。"
---

# store-app-center 开发与排错

Java 21 + Spring Boot 业务服务端，**独立 git 仓库**（`.trellis/spec/store-app-center/backend/`）。与 `ai-store-api` 同层级，都由 `storehub-servless` 代理给小程序。

## 触发

- 「在 store-app-center 新增 / 修改一个接口」
- 「这个 Java 服务怎么启动 / 怎么调试」
- 「加张表 / 加个字段 / 改 SQL」
- 「store-app-center 报错：Invalid bound statement / 查不到数据 / 时间差 8 小时 / Feign 调不通」

## 前置（必做，别跳过）

1. `.trellis/spec/store-app-center/backend/index.md` —— 入口约定、分层红线、踩坑清单
2. `.trellis/spec/guides/architecture-overview.md` —— 五仓库调用链，确认这次改动该不该落在这个仓库
3. 具体主题按需：`database-guidelines.md`、`error-handling.md`、`logging-guidelines.md`、`quality-guidelines.md`
4. 人类可读的上手材料：`store-app-center/doc/`（`README.md` 有阅读顺序，`03` 分层、`05` 套路最常用）

## 第一条判断：入口前缀

| 谁调用 | 放哪个包 | URL 前缀 |
|--------|----------|----------|
| 企业微信小程序（经 serverless） | `<模块>/api/ApiXxxController` | `api/<模块>/**` |
| 运营后台（直连） | `<模块>/omp/OmpXxxController` | `omp/<模块>/**` |
| 内部 / 服务间 | `<模块>/controller/XxxController` | `<模块>/**` |

写错前缀不会报错，但网关转发不到 / 权限模型不对。

> **包名 ≠ 前端路由**：`aixdbasic` / `basic` / `task` 这些是 Java 内部包名。uniapp 调的是 serverless 文件路由（如 `/task/today-task/completeTask`），serverless 在 `.post.ts` 里 `apis.storeAppCenter.post('/api/<模块>/...')` 原样透传。想让某个 Java 接口被小程序调用，必须在 serverless 补一个 `.post.ts`。当前 serverless **没有**任何 `/api/aixdbasic/*` 调用。

## 标准流程

新增接口 → 读 [references/new-feature-playbook.md](./references/new-feature-playbook.md)（10 步 + 五个文件的完整骨架）。

常用写法（分页、幂等、JSON 字段查询、Redis、Excel 导出、枚举、时间）→ 读 [references/cookbook.md](./references/cookbook.md)。

报错排查 → 读 [references/troubleshooting.md](./references/troubleshooting.md)（先看异常栈 → 再看 SQL 与参数 → 最后断点）。

## 红线（违反会被返工）

- Controller 只做 `ValidateHelper.validateNull` + 调 Service，**不写业务**
- 跨模块只引 **Service 接口** 或 `service/handler/*Handler`，**禁止引外部 dao**
- 不重载 `BaseService` 默认方法（`save`/`edit`/`deleteObject`/`findById`/`list`/`page`）
- 不用 Lombok，手写 getter/setter
- Mapper XML 放 `src/main/resources/mybatis/<模块>/`，`namespace` 用**短名**
- 不加 `@MapperScan` / `mapper-locations`
- 查询必须带 `delete_ind = '2'`（`'2'` = 未删除）
- 返回统一 `@AutoResult`；导出用 `@AutoResult(value = false)`
- 不写任何真实密钥 / 密码 / 仓库凭据（`settings.xml` 里的账号密码不许复制到代码、文档、对话）

## 自检

```bash
cd store-app-center

# 1) 编译
./mvnw -q -DskipTests compile

# 2) 启动（IDEA 里跑 StoreApplication 也可以；启动会刷一段状态机 demo 日志，属正常）
./mvnw spring-boot:run

# 3) 健康检查 + 目标接口
curl -s http://localhost:8080/health/check
curl -s -X POST http://localhost:8080/api/aixdbasic/warning/list \
  -H 'Content-Type: application/json' -d '{"storeCode":"S001"}' | python3 -m json.tool
```

## 两个环境前提

- 默认 profile `local`，但仓库里**没有** `local/` 配置目录，实际读根 `application.properties` → 内网 MySQL / Redis，**必须连 VPN**
- 打包：`./mvnw -P<test|staging|prod> -DskipTests=true clean package -s ./settings.xml` → `target/store.jar`
