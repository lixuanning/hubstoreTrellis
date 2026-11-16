# Backend Development Guidelines — ai-store-api

> **Pre-read**: [Architecture Overview](../../guides/architecture-overview.md)
>
> **必须预先理解**: NestJS 框架 + 本项目的 Response 归一化约定 + curl 自检机制。详见下方 Key Conventions。

NestJS 后端服务（端口 3000）。基于 DashScope（阿里云大模型），负责核心业务逻辑和 AI 能力。
<!-- 以下英文由 Trellis 维护，中文注释为团队补充 -->

---

## Overview

**Package**: `ai-store-api`  
**Framework**: NestJS 7.x + TypeScript 5.x  
**Database**: TypeORM 0.2.x (MySQL) + Redis  
**Port**: 3000 (local dev)  
**Config**: `env/.env.*` (loaded by `ConfigModule`)

---

## Key Conventions

### Response Format — CRITICAL

All API responses MUST follow the pattern matching serverless result config:

```ts
// serverless env-config/ai-store.ts expects:
// resCodeKey: 'status', resSuccessCode: 200, resDataKey: 'data'

// Correct
{ status: 200, data: { ... }, message?: '...' }

// Wrong
{ code: 0, ok: true, data: { ... } }
```

Use the project's response classes:
- `ResponseData<T>` — `{ status, data?, message? }`
- `NormalResponse` — `{ status, message? }` (no data)
- `ResponseDto<T>` — `{ status: HttpStatus.OK, message, data }`

### Outbound Whitelist — CRITICAL

本服务运行在 K8s + Istio Sidecar 环境，**任何新增外部域名 / 跨命名空间服务调用都必须同步在 GitOps apps 仓库的 Sidecar `egress.hosts` 加白**，每个服务、每个环境独立配置。

漏配的表现是**下游 502 且响应 body 为空 `{}`**，极易误判成「三方服务挂了」。判据：空 body 502 = Sidecar 拦截；有 body 的 5xx = 下游业务报错。

详见 [Deployment Egress Guidelines](./deployment-egress-guidelines.md)。

### Controller Annotations
- `@ApiExcludeEndpoint()` → skip Swagger generation for internal APIs
- `@UseGuards(JwtAuthGuard)` → require JWT authentication

### Module Structure
```
src/<module>/
├── <module>.controller.ts
├── <module>.service.ts
├── <module>.module.ts
├── <module>.config.ts (NestJS ConfigModule register)
├── dto/   (request DTOs)
└── interfaces/   (response interfaces)
```

### API Call Pattern
```ts
// In service (serverless uses apis.aiStore):
apis.aiStore.post('/api/path', body)  // POST
apis.aiStore.get('/api/path', params)  // GET
```

---

## Guidelines Index

| Guide | Description | Status |
|-------|-------------|--------|
| [Directory Structure](./directory-structure.md) | Module organization and file layout | To fill |
| [Database Guidelines](./database-guidelines.md) | ORM patterns, queries, migrations | To fill |
| [Error Handling](./error-handling.md) | Error types, handling strategies | To fill |
| [Quality Guidelines](./quality-guidelines.md) | Code standards, forbidden patterns | To fill |
| [Logging Guidelines](./logging-guidelines.md) | Winston logging conventions | To fill |
| [Deployment Egress Guidelines](./deployment-egress-guidelines.md) | GitOps Sidecar 出站白名单（新增外部域名必配） | Done |

---

**⚠️ Self-check after modification**:
```bash
curl -s http://localhost:3000/<new-endpoint> -X POST \
  -H "Content-Type: application/json" | python3 -m json.tool
# Verify: { "status": 200, "data": {...} }
```
