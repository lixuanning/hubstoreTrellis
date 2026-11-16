# ai-store-api — 部署与出站白名单（Istio Sidecar Egress）

> **触发场景**：新增任何跨服务 / 外部域名调用（第三方 API、COS、数据库、Redis、集群内其他 svc）时，**必须同步改 GitOps apps 仓库的 Sidecar 白名单**，否则线上表现为下游 502 空 body，极易误判为「对方服务挂了」。

---

## 1. Scope / Trigger

- 适用：K8s 集群内运行的后端服务（`ai-store-api` 等，命名空间 `aixundian`）。
- 不适用：`storehub-servless`（SLR 平台运行，无该 Sidecar 限制）。
- 触发条件（任一命中即必须提 GitOps 变更）：
  - 新增 `process.env.XXX_BASE_URL` 指向新的外部域名
  - 新增 COS / OSS / 对象存储域名访问（`putObject` / `getObjectBuffer` 等服务端直连调用）
  - 调用集群内另一个命名空间的服务（走 `*.svc.cluster.local`）
  - 代码能本地跑通、但部署到 test/uat/prod 后调用外部接口失败

## 2. Signatures

配置位置：**GitOps apps 仓库**（独立仓库，不在 storehub 四个业务仓库内），文件为 libsonnet，形如：

```jsonnet
local clusterParams = import '../clusterParams.libsonnet';

{
  apiVersion: 'networking.istio.io/v1alpha3',
  kind: 'Sidecar',
  metadata: { name: 'default' },
  spec: {
    egress: [
      { hosts: [ /* 逐条追加 */ ] },
    ],
  },
}
```

host 条目格式：`<命名空间>/<目标域名>`

| 目标类型 | 写法示例 |
| --- | --- |
| 集群内其他服务 | `diep-commons/llm-knowledge-platform-misc.diep-commons.svc.cluster.local` |
| 外部域名（固定） | `aixundian/dashscope.aliyuncs.com` |
| 外部域名（COS 等多地域域名） | `aixundian/*.cos.ap-guangzhou.myqcloud.com` |

## 3. Contracts

- **白名单按服务隔离**：`aixundian` 命名空间的 Sidecar 只放行本服务需要出站的域名，**其他服务已配的域名不会自动继承**。每个服务、每个新域名都要独立追加。
- **精确字符串匹配**：host 必须与实际请求的域名逐字符一致（含 `*.` 通配位置）。子域名、协议、端口不参与匹配判断，写错即等于没配。
- **同一命名空间共享**：同一 `namespace` 下的多个服务共用该 Sidecar 配置时，条目是并集（追加不影响现有服务）。
- **环境独立**：test / uat / prod 集群各自有 GitOps 配置，**test 配置不会同步到生产**，上线前需再次确认生产白名单。

## 4. Validation & Error Matrix

| 现象 | 判定 |
| --- | --- |
| 集群内调用返回 **502、响应 body 为空 `{}`** | 高度怀疑 egress 白名单缺失（envoy 直接拒绝，非下游业务报错） |
| 日志出现 `x-envoy-attempt-count: '2'` 仍 502 | 同样是 envoy 侧拦截/重试，不是下游服务多次失败 |
| 本地 / 直连网关域名正常，集群内调 `http://svc.namespace` 失败 | 白名单缺失（集群内走服务名，不经过你直连的网关域名） |
| 下游返回 4xx/5xx 且 **body 有业务内容** | 不是白名单问题，是下游真实报错 |
| 下游连接超时（非 502） | 可能是域名解析或网络策略问题，先查白名单再查 DNS |

> 关键判据：**空 body 502 = 网关/Sidecar 层，有 body 的 5xx = 下游业务层**。

## 5. Good / Base / Bad Cases

- **Good**：新增 `CHAT_KNOWLEDGE_FILE_BASE_URL` 前，先确认 `diep-commons/llm-knowledge-platform-misc.diep-commons.svc.cluster.local` 已在白名单，部署后一次通过。
- **Base**：只是改已有域名的路径（同一 host），无需改白名单。
- **Bad**：本地 `DIFY_BASE_URL` 指向公网域名测通 → 线上直接配集群内 `dify.diep-dify` → 忘记加白名单 → 全量 502，排查方向误指「Dify 挂了」。

## 6. Tests Required

- 部署后对**每个新增出站域名**做一次真实调用并断言：
  - 断言点 1：HTTP 状态码不是 502
  - 断言点 2：响应 body 非空且能被 JSON 解析
- 端到端：走一遍依赖该域名的业务接口，确认返回 `{ status: 200, data: ... }`。
  ```bash
  curl -s "https://<test-bff>/chat/files?ids=xxx" | python3 -m json.tool
  # 期望 status=200；若 502 且 body 为空 → 回查 egress 白名单
  ```

## 7. Wrong vs Correct

#### Wrong
```typescript
// 只加环境变量就算「接好了」，直接部署
CHAT_NEW_SERVICE_BASE_URL = 'http://new-service.diep-xxx.svc.cluster.local';
// → 集群内调用 502 空 body，误判为「三方服务挂了」，白排查半天
```

#### Correct
```text
1) 代码：新增 env 读取 + 调用
2) GitOps：在 aixundian Sidecar egress.hosts 追加
   'aixundian/new-service.diep-xxx.svc.cluster.local'
3) 部署后 curl 验证 status / body 非空
4) 上线前再确认 uat / prod 集群各自的白名单
```

---

## 自查清单（新增外部依赖时逐条过）

- [ ] 新域名是否已加到 GitOps apps 仓库对应命名空间的 Sidecar `egress.hosts`
- [ ] host 字符串与实际请求域名逐字符一致（含 `*.` 通配、`.svc.cluster.local` 后缀）
- [ ] test / uat / prod 三套集群是否都确认
- [ ] 部署后 curl 验证：非 502、body 非空
- [ ] 若报 502 空 body，先怀疑白名单，再看下游服务
