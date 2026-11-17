# Backend Development Guidelines — store-app-center

> **Pre-read**: [Architecture Overview](../../guides/architecture-overview.md)
>
> **上手材料**：`store-app-center/doc/`（9 篇中文文档，面向「前端转 Java」：总览 / 启动 / 分层 / 完整链路 / 套路 / 外部依赖 / 打包 / FAQ）

---

## Overview

- **Package**: `store-app-center`（独立 git 仓库，`master` 分支）
- **Framework**: Java 21 + Spring Boot 3.5.5 + 公司自研 `com.ymt.framework` + MyBatis（手写 XML）+ Maven Wrapper
- **Port**: `8080`（健康检查 `GET /health/check`）
- **Database**: MySQL（Druid 连接池）+ Redis；MyBatis 自动装配，**没有** `@MapperScan` / `mapper-locations`
- **Config**: `src/main/resources/application.properties` + profile（默认 `local`，另有 dev / test / uat / staging / prod）；打包时 `@package.environment@` 占位符按 profile 替换
- **Build**: `./mvnw -P<env> -DskipTests=true clean package -s ./settings.xml` → `target/store.jar`
- **Entry**: `com.bgkj.store.StoreApplication`

### Responsibilities

| 入口前缀 | 调用方 | 典型业务 |
|----------|--------|----------|
| `api/<模块>/**` | 企业微信小程序（经 `storehub-servless` 转发） | 巡店预警、任务、消息、门店/人员配置 |
| `omp/<模块>/**` | 运营后台（直连） | 预警项配置、推送范围配置 |
| `<模块>/**` | 内部 / 服务间调用 | 数据同步、定时任务触发 |

三方对接集中在 `apiclient/`、`third/`、`wedoc/`、`message/`：企业微信、腾讯文档智能表格、大华云睿 IoT、Spring AI（DeepSeek / 通义）、慧云等。

## Key Conventions

### 返回格式 — CRITICAL

- Controller 类必须标 `@AutoResult`，由框架统一包装返回值，**不要手工拼 `{code, data, message}`**
- 文件流 / Excel 导出用 `@AutoResult(value = false)` 关闭包装
- 前端拿到的统一结构由 serverless 的 `result` 配置归一化，见 [architecture-overview.md](../../guides/architecture-overview.md) 的「两层解析模型」

### 跨模块依赖 — CRITICAL

- 允许：引用其他模块的 **Service 接口**
- 允许：引用其他模块的 **`service/handler/*Handler`**（三方 / 跨模块封装）
- **禁止**：直接 `@Autowired` 其他模块的 `dao`
  - 原因：DAO 绕过业务校验与事务边界，改表结构时无法收敛
- 本模块内部：`ServiceImpl` 通过 `getDao()`（`BaseService` 提供）拿自己的 DAO

### 分层职责 — CRITICAL

| 层 | 职责 | 禁止 |
|----|------|------|
| `api` / `omp` / `controller` | 参数校验 + 调 Service | 写业务、直接操作 DAO、拼 SQL |
| `service`（接口） | 业务能力契约 | 放实现细节 |
| `service/impl` | 业务编排、事务 | 重载 `BaseService` 已有默认方法 |
| `service/handler` | 三方 / 跨模块聚合 | 被当 Controller 用 |
| `dao` | 一条语句一个方法 | 写业务判断 |
| `domain/dto` | 表映射对象（与表字段一一对应） | 塞非表字段 |
| `domain/extend` | 请求 / 响应 / 页面模型 | 当 `dto` 传给 `BaseMapper` 的通用 CRUD |

### 文件路由 — CRITICAL（新增文件前先看这里）

| 你要加的 | 放这里 |
|----------|--------|
| 小程序接口 | `src/main/java/com/bgkj/store/<模块>/api/ApiXxxController.java` |
| 运营后台接口 | `…/<模块>/omp/OmpXxxController.java` |
| 内部接口 | `…/<模块>/controller/XxxController.java` |
| 业务逻辑 | `…/<模块>/service/XxxService.java` + `service/impl/XxxServiceImpl.java` |
| SQL | `src/main/resources/mybatis/<模块>/XxxMapper.xml` |
| 表对象 | `…/<模块>/domain/dto/XxxDto.java` |

模块清单：`aixdbasic`（AI 巡店）、`task`、`message`、`basic`（门店/人员/菜单）、`sqqdbasic`、`apiclient`（17 个外部系统子包）、`third`、`wedoc`、`job`、`outer`、`gxlbasic`、`example`、`common`。

### 软删除与状态字段

- `delete_ind = '2'` 表示**未删除**（`'1'` 才是已删除），所有查询必须带 `and x.delete_ind = '2'`
- `is_valid = '1'` 有效 / `'0'` 失效，失效是业务动作（如「作废预警」），不是删除
- 枚举取值统一走 `BaseEnum`（如 `YesOrNo.YES.eq(value)`），不要硬编码 `"1"` / `"0"`

---

## Guidelines Index

| Guide | Description | Status |
|-------|-------------|--------|
| [Directory Structure](./directory-structure.md) | 包结构、三种入口、新增文件落位 | Done |
| [Database Guidelines](./database-guidelines.md) | `BaseMapper` / `BaseService`、XML 位置、namespace、分页、类型处理器 | Done |
| [Error Handling](./error-handling.md) | `BusinessException`、`ValidateHelper`、`@AutoResult` | Done |
| [Logging Guidelines](./logging-guidelines.md) | Logtube 关键字日志、SQL 日志、禁止项 | Done |
| [Quality Guidelines](./quality-guidelines.md) | 无 Lombok、DTO/Entity/Extend、命名、自检命令 | Done |

> 本仓库**不存在** K8s + Istio Sidecar egress 白名单机制（代码与文档均无相关配置），因此没有 `deployment-egress-guidelines.md`。新增外部域名只需按 `store-app-center/doc/06-外部依赖与配置.md` 配好 Feign / 三方前缀与 profile。

---

**⚠️ Self-check after modification**

```bash
# 1) 编译（最快的语法/类型检查）
./mvnw -q -DskipTests compile

# 2) 启动后健康检查
curl -s http://localhost:8080/health/check

# 3) 验证接口（POST 是本项目默认风格）
curl -s -X POST http://localhost:8080/api/aixdbasic/warning/list \
  -H 'Content-Type: application/json' \
  -d '{"storeCode":"S001"}' | python3 -m json.tool
```

---

### ⚠️ Pitfalls（踩过的坑）

1. **`Invalid bound statement (not found)`**：XML 没放在 `src/main/resources/mybatis/<模块>/` 下，或 `namespace` 写了全限定名。本项目 `namespace` 只写**短名**（如 `WarningItemMainMapper`）。
2. **启动必跑状态机 demo**：`StoreApplication.run()` 里有 Spring StateMachine 演示代码，控制台会刷一段 demo 日志，属正常现象，不要误判为报错。
3. **启动失败先查网络**：仓库内没有 `local/` 配置目录，默认读根 `application.properties` 指向内网 MySQL/Redis，未连 VPN 会连接超时。
4. **`settings.xml` 含明文仓库账号密码**：不要提交、不要复制进文档、不要贴进对话。
5. **Entity 无 Lombok**：IDE 生成 getter/setter，不要引 Lombok。
6. **时间差 8 小时**：关注 `ProjectDateUtils` / `@JsonFormat` 与 JDBC `serverTimezone`，不要自己 `new Date()` 拼字符串。
