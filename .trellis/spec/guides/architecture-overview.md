# StoreHub 项目架构概览

> **Purpose**: AI 在写任何代码前，必须先理解本项目的五仓库架构和调用关系。

---

## 系统架构

本项目是一个 **monorepo**，包含 5 个子项目：

```
storehub/
├── ai-store-api/         ← NestJS 后端，AI识别/核验/预警，端口 3000
├── store-app-center/     ← Java 21 + Spring Boot 业务服务端，端口 8080
├── storehub-servless/    ← Node.js Serverless 中间件/网关，端口 3001
├── storehub-uniapp/      ← UniApp+Vue3 企业微信小程序（主）+ H5
└── storehub-web/         ← Vue3+Vite H5 页面（webview 嵌入）
```

| 子项目 | 语言/框架 | 端口 | 定位 | 独立 git |
|--------|-----------|------|------|----------|
| `ai-store-api` | NestJS + TypeORM | 3000 | AI 识别 / 核验 / 预警 | 是 |
| `store-app-center` | Java 21 + Spring Boot 3.5 | 8080 | 业务 BFF：巡店预警 / 任务 / 消息 / 三方对接 | 是 |
| `storehub-servless` | Node Serverless | 3001 | 唯一网关，认证 + 代理转发 | 是 |
| `storehub-uniapp` | UniApp + Vue3 | — | 企业微信小程序主端 | 是 |
| `storehub-web` | Vue3 + Vite | — | H5 子应用（webview） | 是 |

> **`store-app-center` 与 `ai-store-api` 同层级**：都是被 serverless 代理的业务服务端，只是承担不同业务。它**不是** serverless 的替代，也不直接对外暴露网关。

---

## 核心调用链路

```
uniapp (小程序)
    │
    ├─ [alova HTTP] ──→ serverless (网关, :3001)
    │                       │
    │                       ├─→ ai-store-api (:3000)      NestJS 后端：AI 识别/核验
    │                       ├─→ store-app-center (:8080)  Java 业务服务端：巡店/任务/消息
    │                       ├─→ 慧云 / 魅族 / 消防监       第三方系统
    │                       ├─→ 小程序后端 / ERP / 财务    25+ 后端服务
    │                       └─→ MySQL + Redis
    │
    └─ [webview] ─────→ storehub-web (H5 页面)
```

**关键约束**：
- uniapp **不直接**调用 ai / store-app-center，必须通过 serverless 代理
- serverless 是唯一网关，统一认证 + 代理转发
- web 通过小程序 webview 嵌入，登录走 subAppStore 预登录流程
- `store-app-center` 还有两条**不经过 serverless** 的入口：`omp/**`（运营后台直连）、`controller/**`（内部/服务间调用，无前缀）

### 前端路径 ≠ Java 路径（必读）

serverless **原样透传**路径，不做改写。前端调的是 serverless 的文件路由，Java 侧路径写在 `.post.ts` 内部：

```
uniapp:      /task/today-task/completeTask
serverless:  src/task/today-task/completeTask.post.ts
             → apis.storeAppCenter.post('/api/task/dailyrecord/confirmComplete', ...)
Java:        @RequestMapping("api/task/dailyrecord") + @RequestMapping("confirmComplete")
```

| Java 包名 | 业务域 | serverless 是否已接 |
|-----------|--------|--------------------|
| `basic` | 门店 / 人员 / 菜单 / 角色 | ✅ `/api/basic/*` |
| `task` | 任务与子任务 | ✅ `/api/task/*` |
| `sqqdbasic` | 售罄（sell-out） | ✅ `/api/sqqdbasic/*` |
| `wedoc` | 腾讯文档智能表格 | ✅ `/api/wedoc/*` |
| `message`（`/api/weworkmessage/*`） | 企业微信消息 | ✅ |
| `aixdbasic` | **AI 巡店预警**（`aixd` + `basic`，历史命名） | ❌ 当前无任何 `/api/aixdbasic/*` 调用 |

> `aixdbasic` 只是 Java 内部包名，不是服务名、不是网关、也不是 URL 公共前缀。你在前端 / serverless 里没见过它是正常的——该模块目前未被 serverless 调用（可能由其他客户端或运营后台直连）。新增前端可用的接口时，**要在 serverless 补一个 `.post.ts`** 才会真正出现在小程序链路上。

---

## 响应格式约定

### 两层解析模型

serverless 通过每个后端服务的 `result` 配置，将不同后端的**异构响应格式**统一解析，再经 `setup.ts` 的 `transformer` 标准化为前端统一格式。

```
各后端异构响应              serverless result 解析          前端统一格式
────────────────────────────────────────────────────────────────────
ai-store:                   resCodeKey: 'status'          { code: 0,
  { status: 200,             resDataKey: 'data'              data: {...} }
    data: {...} }           ───────→ ERP:
miniapp:                    resCodeKey: 'code'            { code: 0,
  { code: 200,               resDataKey: 'content'           data: {...} }
    content: {...} }  ERP2:  ─────── →
erp2:                       resCodeKey: 'resultCode'
  { resultCode: '0',         resDataKey: 'data'           { code: 0,
    data: {...} }
    errorMsg: '...' }       ───────→
```

### env-config.result 配置说明

每个后端服务在 `src/api/env-config/<service>.ts` 中定义 4 个解析字段：

| 字段 | 含义 | ai-store 示例 | miniapp 示例 | erp2 示例 |
|------|------|--------------|-------------|----------|
| `resCodeKey` | 响应码字段名 | `status` | `code` | `resultCode` |
| `resSuccessCode` | 成功的 code 值 | `200` | `200` | `'0'` |
| `resDataKey` | 业务数据字段名 | `data` | `content` | `data` |
| `resMessageKey` | 错误信息字段名 | `message` | `error` | `errorMsg` |

### 关键规则

1. **每个后端有自己的响应格式** — 没有统一标准，取决于各自后端团队
2. **serverless 负责归一化** — 通过 `result` 配置 + `transformer` 统一输出 `{ code: 0, data: {...} }` 给前端
3. **新增 ai 接口时**：返回 `{ status: 200, data: {...} }`，匹配 `ai-store.ts` 的 result 配置
4. **新增其他后端代理时**：先确认该服务的 `resCodeKey` 和 `resSuccessCode`，不要假设是 `code: 0`

---

## 各端 API 约定

### uniapp: 三层架构（不可跳层）

```
src/api/
├── apis/        ← 第1层: 路径常量  API_XXX = '/xxx'
├── service/     ← 第2层: 服务函数  export async fn() { alova.Post(API_XXX) }
└── index.ts     ← alova 实例
```

**页面只能 import service/**，禁止内联 `alova.Post()`。

**TabBar 安全区**：uniapp 有 5 个原生 TabBar（见 `pages.json`），底部占约 180rpx。浮动按钮/底部弹窗需用 `bottom: 180rpx` 而非 `marginBottom`，避免被遮挡。详见 [storehub-uniapp/frontend/index.md](./storehub-uniapp-frontend-index.html)。

### web: 两层架构

```
src/api/
├── modules/     ← API 函数 (glob 自动加载)  http.post('/xxx')
└── http.ts      ← axios 实例 (拦截器 + token)
```

### serverless: 文件路由

```
src/
├── xxx/
│   └── yyy.post.ts  ← 文件路径 = URL: POST /xxx/yyy
│                    export main: Main, 通过 apis.xxx 代理到后端
```

### ai: NestJS 模块化

- 简单接口 → `app.controller.ts`
- 复杂模块 → `src/<module>/` (controller + service + module)
- 使用 `@ApiExcludeEndpoint()` 标记非 Swagger 接口
- 使用 `@UseGuards(JwtAuthGuard)` 保护需要认证的接口

### store-app-center: Java 三层 + 三种入口前缀

```
src/main/java/com/bgkj/store/
├── StoreApplication.java     ← 启动类（端口 8080，GET /health/check）
├── <业务模块>/               ← aixdbasic / task / message / basic / apiclient / wedoc ...
│   ├── api/                  ← /api/<模块>/**      小程序端（经 serverless）
│   ├── omp/                  ← /omp/<模块>/**      运营后台
│   ├── controller/           ← /<模块>/**          内部/服务间调用
│   ├── service/ + impl/      ← 业务逻辑（extends BaseService<Dto>）
│   ├── service/handler/      ← 跨模块/三方封装（唯一允许被其他模块引用的出口）
│   ├── dao/                  ← extends BaseMapper<Dto>，方法内 this.list("语句id", ...)
│   └── domain/{dto,entity,extend}
└── common/                   ← 配置、枚举、工具、BaseEntity
src/main/resources/mybatis/<业务模块>/XxxMapper.xml   ← SQL（namespace 用短名）
```

- Controller 只做 `ValidateHelper.validateNull` + 调 Service，**不写业务**
- 统一用 `@AutoResult` 包装返回；文件流/Excel 导出用 `@AutoResult(value = false)`
- 跨模块只允许引用 **Service 接口** 或 **Handler**，禁止直接引外部 `dao`
- 详细规范见 [store-app-center/backend/index.md](../store-app-center/backend/index.md)，上手材料见 `store-app-center/doc/`（9 篇）

---

## 环境映射

| 环境 | serverless | ai | uniapp BASE_API_URL |
|------|-----------|----|--------------------|
| 本地 | :3001 | :3000 | :3001 |
| dev | kdev.pagoda.com.cn | ai-store-api...test.bghdkj.com | serverless dev |
| test | ktest.pagoda.com.cn | ai-store-api.aixundian | serverless test |
| prod | pagoda.com.cn | ai-store-api.aixundian | serverless prod |

**store-app-center**：本地固定 `:8080`；dev/test/uat/staging/prod 地址由 CI 的 `-P<env>` profile + `@package.environment@` 资源占位符注入，**不在代码里硬编码域名**。profile 默认 `local`，仓库内没有 `local/` 配置目录，实际读根 `application.properties`（内网 DB/Redis，必须连 VPN）。

---

## 修改后自检流程

| 改动范围 | 验证方式 |
|----------|---------|
| 仅改 ai | `curl :3000/xxx` → 验证 `{ status: 200, data: {...} }` |
| 仅改 store-app-center | `curl -X POST :8080/api/xxx -H 'Content-Type: application/json' -d '{...}'` → 验证 `@AutoResult` 包装体；启动后先 `curl :8080/health/check` |
| 改 serverless | `curl :3001/xxx` → 验证 `{ code: 0, data: {...} }` |
| 两端都改 | 先 `curl :3000/xxx`（或 `:8080/...`）确认服务端正确，再 `curl :3001/xxx` 验证完整链路 |

### ⚠️ serverless 自检与登录白名单

serverless 有 CAS 登录中间件，curl 自检时可能被拦截返回登录提示。正常业务流程中小程序自带登录态，**不应**将接口永久加入白名单。

**自检时的正确做法**（零副作用，验证完即清理）：

```
1. 临时加入白名单 → curl :3001 验证 → 验证通过后立即移除
```

```bash
# 在 contacts.ts 的 allowedToPass 中临时加一行
# 验证: curl -s http://localhost:3001/demo/hello | python3 -m json.tool
# 通过后立即删除该行，不留残留
```

**规则**：`allowedToPass` 只放无需登录的公共接口（如 login/logout）。自检用的临时路径必须在验证完成后删除。 |
