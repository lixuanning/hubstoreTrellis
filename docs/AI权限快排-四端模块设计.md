# AI 权限快排 · 四端模块设计

> 面向：后续开发执行
> 产品依据：[AI权限快排-产品设计.md](./AI权限快排-产品设计.md)
> 权限现状：[三端权限说明.md](./三端权限说明.md)
> 群机器人：[消息推送配置说明 · markdown 类型](https://developer.work.weixin.qq.com/document/path/91770#markdown%E7%B1%BB%E5%9E%8B)
> 日期：2026-12-03
> 本文定模块、接口和播报契约，不含实现代码。
>
> SL 计划去掉。这一层只透传登录态，不承接快排逻辑。去掉之后，小程序改为直连 ai-store 和 Java，路径不变。

---

## 1. 范围

第一期做四件事：

1. 进页展示当前登录人的岗位、岗位下门店、数据权限，并给一句 AI 说明。
2. 快捷问题「没有门店？」走完整举证。
3. 快捷问题「这不是我的片区」走同一套举证交互，规则可后补，结论先标待确认。
4. 举证结果和直接反馈都能确认后发到一个企业微信群，由群机器人以 **markdown** 播报。

不做：代查他人、按责任方拆群、自动建工单、改权限、把快排接进登录。

## 2. 调用关系

小程序现阶段仍只调 SL。SL 把请求原样转到 ai-store 或 Java，不组装结果，不拼消息，不调机器人。

ai-store 负责页面上的结果：自己调 Java 拿数据，再写说明。Java 负责数据和群播报，不调模型。

```mermaid
flowchart LR
    MP[小程序] --> SL[SL 透传]
    SL --> J[Java]
    SL --> AI[ai-store]
    AI --> J
    J --> BOT[企微群机器人 webhook]
    J --> PG[组织权限域]
    J --> MD[门店域]
```

| 用户动作 | SL | 实际处理 |
| --- | --- | --- |
| 进入页面 | 转到 Java `permission-overview` | Java 返回与首页一致的岗位、门店、数据权限 |
| 概览说明 | 转到 ai-store `summary` | ai-store 自己调 Java 概览，只返回一句说明 |
| 快捷问题 | 转到 ai-store `explain` | ai-store 调 Java 举证，按结论码写说明，把证据和说明一起返回 |
| 发送 | 转到 Java `permission-send` | Java 按会话工号重算内容，拼 markdown，调群机器人 |

概览和说明仍是两次请求。卡片不跟模型走。模型失败时，ai-store 仍返回 Java 证据，说明标降级。发送不经过 ai-store。

## 3. 公共约定

### 3.1 身份

一律查**当前会话里的映射后工号**。小程序不传工号。映射仍发生在登录，不在快排接口里再做一遍。

SL 只做现有网关该做的事：把会话工号写成 `X-PAGODA-USER-ID`，把 `x-position-type` 原样带上。不在快排路由里补映射、补姓名、改 body。

Java 和 ai-store 只认 `X-PAGODA-USER-ID`。body 里的 `code` 若与头不一致，以头为准。不返回手机号。ai-store 调 Java 时带同一个头，不改工号。

### 3.2 枚举

场景 `scene`：

| 值 | 含义 | 第一期 |
| --- | --- | --- |
| `STORE_MISSING` | 没有门店 | 规则完整 |
| `AREA_MISMATCH` | 这不是我的片区 | 只拉证，结论固定 `PENDING` |

结论 `verdict`：

| 值 | 含义 | 责任方 `owner` |
| --- | --- | --- |
| `ARCH_NOT_FOUND` | 权限域原始列表没有这家店 | `ORG_AUTH` 权限架构 |
| `FILTERED_MISSING_CODE` | 权限域有，区域或片区为空被滤掉 | `STORE_PLATFORM` 门店中台 |
| `VISIBLE` | 当前岗位最终可见 | `NONE` |
| `ASSEMBLE_ABNORMAL` | 两个码都有，但不在最终列表 | `DEV` |
| `AMBIGUOUS` | 名称命中多家，未选定 | `NONE` |
| `PENDING` | 规则未定，只展示证据 | `NONE` |

过滤原因 `filterReason`，与 [三端权限说明](./三端权限说明.md) 里 `regionDCode`、`regionPCode` 都非空才保留的规则一致：

| 值 | 条件 |
| --- | --- |
| `KEEP` | 区域、片区都非空 |
| `MISSING_REGION` | 片区有，区域空 |
| `MISSING_PIECE` | 区域有，片区空 |
| `MISSING_BOTH` | 两个都空 |
| `NO_ERP_CODE` | 没有 `erp2Code`，未去门店域 |

大区 `regionFCode` 只作展示，不产生 `filterReason`。

### 3.3 过滤谓词

Java 举证的过滤必须和 `UserInfoComposeHandler` 现有谓词是同一个方法，不能复制一份。现有条件是 `regionDCode`、`regionPCode` 都 `!= null` 且不是空串。抽到可复用方法后，登录组装和快排共用。两处各写一遍，后面一定会漂。

## 4. 小程序 `storehub-uniapp`

### 4.1 落点

| 项 | 值 |
| --- | --- |
| 页面 | `src/pages-myInfo/ai-permission-diagnose.vue` |
| 路由注册 | `config/pages.ts`，挂在 `pages-myInfo` 分包，`needLogin: true`。不要手改生成的 `pages.json` |
| 入口 | `src/pages-myInfo/my-info-main.vue`，和「使用反馈」一列，标题「AI 权限快排」 |
| 权限 | 不挂 `auth-code`，不走 `hasMenuPermission` |
| 请求 | `src/api/service/permissionDiagnoseService.ts`。现阶段只打 SL 透传路径；SL 去掉后改为直连 ai-store 和 Java，页面不改 |

### 4.2 页面状态

| 状态 | 用户看到 | 可操作 |
| --- | --- | --- |
| `overviewLoading` | AI 分析中 | 无 |
| `overview` | 身份、岗位、门店、数据权限；说明区可仍是 AI 分析中 | 快捷问题、直接反馈 |
| `evidenceLoading` | AI 分析中 | 无 |
| `evidence` | 结论、证据、复制、发送到群 | 复制、发送 |
| `ambiguous` | 候选门店列表 | 点选一家后重新举证 |

说明接口失败：概览保留，说明区写「暂无 AI 说明」。举证接口里模型失败：结论和证据仍展示，说明区写「AI 说明暂不可用，证据仍可复制或发送到群」。

### 4.3 概览渲染

- 岗位来自 `posts[]`。`current = true` 的排第一，并标「当前」。
- 岗位可展开。`stores` 为空时写「此岗位下没有门店」，不要空白。
- 数据权限读 `dateRange`。`type`：`1` 区域，`2` 片区，`3` 门店，`0` 或其他写「未识别」。`scopeList` 展示名称。区域岗 `stores` 为空时，仍展示区域名称。
- 被滤掉的店不出现在这一屏。

### 4.4 快捷问题

| 按钮 | 下一步 | 请求 |
| --- | --- | --- |
| 没有门店？ | 必填期望门店，名称或编码 | `evidence`，`scene=STORE_MISSING` |
| 这不是我的片区 | 展示当前片区。期望片区可空 | `evidence`，`scene=AREA_MISMATCH` |

`AMBIGUOUS` 时不进结果页，列出 `candidates`，用户选定后用 `erp2Code` 再请求一次。

### 4.5 直接反馈

概览底部输入框。空内容、概览未返回时按钮不可用。确认文案：

> 发送到「权限问题处理群」，由机器人播报。群里能看到你的姓名、工号和这段描述。

确认后调 `send`，`kind=feedback`。成功显示「已发送」和时间。失败留在当前页，可重试。不进入举证页。

### 4.6 小程序不做什么

不传 webhook、不拼 markdown、不本地判责任方、不在进页或分析完成时发群。

## 5. SL `storehub-servless`

只透传。不读业务字段，不合并 Java 和 ai-store 的响应，不拼 markdown，不调 webhook，不做 10 分钟去重。这些如果写在 SL，去掉这一层时还得再搬一次。

路由只是别名，放在 `src/user/permissionDiagnose/`：

| SL 路径 | 转到 | 小程序用途 |
| --- | --- | --- |
| `POST /user/permissionDiagnose/overview` | Java `permission-overview` | 进页卡片 |
| `POST /user/permissionDiagnose/summary` | ai-store `summary` | 一句说明 |
| `POST /user/permissionDiagnose/evidence` | ai-store `explain` | 快捷问题举证 |
| `POST /user/permissionDiagnose/send` | Java `permission-send` | 发群 |

透传时保留现有网关头：`X-PAGODA-USER-ID`、`x-position-type`。body 原样转发。下游超时或非成功码原样返回，SL 不把失败改写成自己的结论。

SL 去掉后，删这四个文件，小程序把基地址分别指到 Java 和 ai-store。页面、入参、出参不变。

## 6. Java `store-app-center`

新接口放在现有 `/api/basic/user` 下，不改 `POST /api/basic/user/detail` 的对外行为。取证逻辑新写一个 handler，远程调用复用 `ZzqxyRemoteHandler`、`MdyRemoteHandler`。

### 6.1 概览 `POST /api/basic/user/permission-overview`

入参：`postTypeCode`。工号只读 `X-PAGODA-USER-ID`。

这一接口要和首页看到的一致，所以走现有 `detail`，**允许命中** `user_login_info` 15 分钟缓存。不要在概览里重新打权限域，否则用户会看到和首页不一样的店。

出参：

```json
{
  "code": "20180801033",
  "name": "张三",
  "postTypeCode": "2001",
  "cacheHit": true,
  "posts": [
    {
      "postTypeCode": "2001",
      "postType": "店长",
      "roleCode": "bgms_dz",
      "current": true,
      "stores": [
        { "storeErpCode": "3068", "storeName": "琼海市德海路1店" }
      ]
    }
  ],
  "dateRange": {
    "type": "3",
    "scopeList": [{ "value": "3068", "label": "琼海市德海路1店" }]
  }
}
```

`posts` 从 `roleList[].positionType` 摊平。当前岗位用入参 `postTypeCode` 对 `postTypeCode`，对不上就用 `detail.postTypeCode`。区域岗的 `stores` 允许为空数组。不返回手机号、头像、菜单全量。

### 6.2 举证 `POST /api/basic/user/permission-diagnose`

入参：

| 字段 | 必填 | 说明 |
| --- | --- | --- |
| `postTypeCode` | 是 | 当前岗位。工号只读头 |
| `scene` | 是 | 见 3.2 |
| `expected` | 门店场景必填 | 名称或编码 |
| `expectedErpCode` | 否 | 消歧后的 ERP 编码 |

**不读** `user_login_info`。当场调用：

1. `listPostTypeByPersonnel`，`supportVirtualConvert=true`。
2. 对当前岗位 `listStoreByPersonnelAndPostType`，同样 `supportVirtualConvert=true`。这是过滤前原始列表。
3. 有 `erp2Code` 的店走门店域 `/common/v2/store/list/detail`，抄区域、片区、大区。
4. 用第 3.3 节的共用谓词标 `filterReason`。
5. 再取一份与首页相同的组装结果，只为对比「最终列表里有没有」，对比时可以读缓存，但原始列表必须是当场查的。

`STORE_MISSING` 匹配顺序：

1. 有 `expectedErpCode` 就只按它精确匹配。
2. 否则输入全是数字则按 `erp2Code` 精确匹配。
3. 否则按店名精确匹配。命中多家：`verdict=AMBIGUOUS`，`candidates` 只含编码和名称，到此停止。
4. 原始列表没有：`ARCH_NOT_FOUND`。不再用档案缺码去派门店中台。
5. 原始列表有，且 `filterReason` 不是 `KEEP`：`FILTERED_MISSING_CODE`。`missingFields` 写 `regionDCode` 和/或 `regionPCode`。
6. 最终可见列表有：`VISIBLE`。
7. 两个码都有，但不在最终列表：`ASSEMBLE_ABNORMAL`。

`AREA_MISMATCH` 第一期不跑上面的匹配。返回当前 `dateRange`、可见门店上的 `regionPCode` / `regionPName`，以及「片区范围是否只取了过滤后第一家店」。`verdict` 固定 `PENDING`，`owner` 固定 `NONE`。

出参骨架：

```json
{
  "scene": "STORE_MISSING",
  "verdict": "FILTERED_MISSING_CODE",
  "owner": "STORE_PLATFORM",
  "postTypeCode": "2001",
  "postType": "店长",
  "expected": { "input": "3068", "erp2Code": "3068", "name": "琼海市德海路1店" },
  "permissionDomainHit": true,
  "rawStoreCount": 4,
  "target": {
    "erp2Code": "3068",
    "name": "琼海市德海路1店",
    "regionDCode": "0301",
    "regionDName": "某区域",
    "regionPCode": "",
    "regionPName": "",
    "regionFCode": "",
    "regionFName": "",
    "filterReason": "MISSING_PIECE"
  },
  "missingFields": ["regionPCode"],
  "candidates": [],
  "virtualConvertNoted": true
}
```

`virtualConvertNoted` 固定 true，只表示这次请求开了虚拟工号转换，不表示一定发生了转换。权限域不回传是否转换，不要据此派责。

后续场景只加字段，不新开接口。未知 `scene` 返回参数错误，不要默默当成门店缺失。

### 6.3 发送 `POST /api/basic/user/permission-send`

群播报在 Java，不在 SL，也不在 ai-store。入参只带动作，不带客户端拼好的证据或 markdown。Java 用头里的工号自己重算，避免群里播出被改过的结论。

| 字段 | 必填 | 说明 |
| --- | --- | --- |
| `kind` | 是 | `evidence` 或 `feedback` |
| `scene` | 举证必填 | `STORE_MISSING` 或 `AREA_MISMATCH` |
| `expected` / `expectedErpCode` | 与举证相同 | 用来重跑 `permission-diagnose` |
| `text` | 直接反馈必填 | 用户原话，去首尾空格后 1～200 字 |
| `postTypeCode` | 是 | 当前岗位 |
| `force` | 否 | 10 分钟内重复发送，用户确认仍要再发才为 true |

处理：

1. 无工号、反馈为空、举证场景非法：拒绝，不调机器人。
2. `kind=evidence` 时重跑第 6.2 节。`AMBIGUOUS` 未选定则拒绝发送。
3. `kind=feedback` 时重跑第 6.1 节概览，不写结论和责任方。
4. Redis 去重键 `permission-diagnose:send:{code}:{kind}:{scene}:{target}:{verdict}`，TTL 10 分钟。命中且 `force` 不为 true：返回 `duplicate=true`，不发群。
5. 按第 8.3 节拼 markdown，截到 4096 字节内，再调 webhook。
6. 成功返回 `{ sent: true, sentAt }`。失败不返回 key。日志打工号、`kind`、`scene`、`verdict`、`errcode`，不打完整 webhook。

## 7. ai-store `ai-store-api`

新模块 `src/permission-diagnose/`，不走现有 `/chat/stream`。自己用服务间调用访问 Java `/api/basic/user/permission-overview` 和 `permission-diagnose`，把头里的 `X-PAGODA-USER-ID`、`x-position-type` 原样带上。不查权限域，不查门店域，不持有机器人 key。

页面上的 AI 结果只从这里出。Java 只出数据和结论码。

### 7.1 `POST /permission-diagnose/summary`

无业务入参，或只带 `postTypeCode`。不接收小程序传来的概览当事实。

自己调 Java 概览，再写一句说明。出参：`{ "text": "当前岗位是店长，能看到 3 家门店，数据范围是这 3 家店。" }`

约束：只概括卡片，不出现责任方、不出现「权限架构」「门店中台」。一句话，不超过 80 字。Java 概览失败则本接口失败。模型失败返回业务失败，小程序把说明区写成「暂无 AI 说明」，卡片仍用已经拿到的概览。

### 7.2 `POST /permission-diagnose/explain`

入参与 Java 举证相同：`scene`、`expected`、`expectedErpCode`、`postTypeCode`，可加用户原话。不接收调用方传入的 `verdict`。

1. 调 Java `permission-diagnose`。
2. `AMBIGUOUS` 时不调模型，原样返回候选。
3. 其他结论把 Java 证据交给模型写说明。
4. 模型失败，或说明与 `verdict` / `owner` 冲突：丢掉说明，仍返回 Java 证据，`summaryStatus=degraded`。

出参是 Java 证据加 `aiText`、`todo`、`otherPossibilities`、`summaryStatus`（`ok` / `degraded` / `skipped`）。

| 字段 | 约束 |
| --- | --- |
| `aiText` | 给用户看的一句说明。降级时为空 |
| `todo` | 给责任方的待办。`owner=NONE` 时为空 |
| `otherPossibilities` | 可空。不能否定 `verdict` |

说明里的责任方必须与 `owner` 映射表一致。`PENDING`、`VISIBLE`、`AMBIGUOUS` 不得写成已经派给权限架构或门店中台。校验失败按降级处理，不要把整单失败丢给调用方。

`owner` 与播报用词：

| owner | 说明里允许出现的责任方 |
| --- | --- |
| `ORG_AUTH` | 权限架构 |
| `STORE_PLATFORM` | 门店中台 |
| `NONE` | 不写责任方 |
| `DEV` | 开发排查，不派外部 |

## 8. 群机器人

官方文档：[消息推送配置说明](https://developer.work.weixin.qq.com/document/path/91770#markdown%E7%B1%BB%E5%9E%8B)。第一期只用其中的 **markdown 类型**。不用 text，因此不支持 `@成员`。不用通信触达域。

### 8.1 怎么发

在处理群里添加群机器人，得到 webhook。请求：

| 项 | 值 |
| --- | --- |
| 方法 | `POST` |
| 地址 | `https://qyapi.weixin.qq.com/cgi-bin/webhook/send?key=KEY` |
| `KEY` | 只放 Java 环境变量，例如 `WECOM_PERMISSION_ROBOT_KEY`。不进仓库、不进小程序、不进 SL、不进 ai-store、不进日志 |

```json
{
  "msgtype": "markdown",
  "markdown": {
    "content": "markdown内容"
  }
}
```

| 参数 | 必填 | 说明 |
| --- | --- | --- |
| `msgtype` | 是 | 固定 `markdown` |
| `markdown.content` | 是 | markdown 内容，最长 **4096 字节**，必须是 UTF-8 |

成功：

```json
{ "errcode": 0, "errmsg": "ok" }
```

`errcode !== 0` 即失败。官方限制每个机器人发送的消息不能超过 **20 条/分钟**。触达限制时对用户显示发送失败，可重试或复制，不要自动连打。

### 8.2 markdown 子集

这个类型不是完整 markdown。第一期只用官方支持的子集：

| 语法 | 写法 | 用途 |
| --- | --- | --- |
| 标题 | `# 标题`，`#` 与文字之间要有空格 | 区分「AI 权限快排」和「直接反馈」 |
| 加粗 | `**文字**` | 结论 |
| 引用 | `> 文字` | 用户原话、证据行 |
| 行内代码 | `` `编码` `` | 工号、门店编码。不支持跨行代码块 |
| 字体颜色 | 见下表 | 缺码、待确认、正常 |

只支持三种颜色：

| color | 颜色 | 本功能用法 |
| --- | --- | --- |
| `info` | 绿色 | 当前岗位已可见 |
| `comment` | 灰色 | 直接反馈、待确认、补充说明 |
| `warning` | 橙红色 | 缺区域、缺片区、架构未挂店 |

```xml
<font color="warning">片区编码为空</font>
```

用户输入先做两件事再放进 `content`：去掉首尾空格；把 `<`、`>` 换成全角，避免截断 `<font>` 或注入颜色标签。不要把用户原文放进颜色标签里面。

### 8.3 两条播报

举证：

```markdown
# AI 权限快排
发起人：张三 `20180801033`
> 岗位：店长 `2001`
> 问题：期望门店 `3068` 琼海市德海路1店
**结论：** 权限架构有此店，门店档案缺片区编码，已被过滤
**责任方：** 门店中台
> 权限域已返回 `3068`
> 区域 `0301`，片区 <font color="warning">空</font>，大区空
请补齐该店片区编码。用户需重新登录，或等待约 15 分钟缓存过期
```

`VISIBLE` 和 `PENDING` 的责任方行改成灰色「无需外部改配置」，不要写门店中台或权限架构。

直接反馈：

```markdown
# 直接反馈
发起人：张三 `20180801033`
> 原话：这不是我的店
> 当前岗位：店长 `2001`，可见 3 家：琼海市德海路1店、琼海市德海路2店、元亨街店
> 其他岗位：片区经理 3 家
> 数据权限：门店，3 家
```

标题必须是「直接反馈」。不写结论，不写责任方。当前岗位列出店名；其他岗位只写岗位名和店数。

超长时按这个顺序丢，直到 UTF-8 不超过 4096 字节：其他岗位摘要、可见店名只留编码、用户原话截到 80 字。身份、标题、结论、缺码字段不丢。仍然超长则发送失败，让用户复制。

## 9. 配置与安全

| 配置 | 放哪 | 不放哪 |
| --- | --- | --- |
| 机器人 `key` | Java 环境变量 | 仓库、小程序、SL、ai-store、日志、错误响应 |
| 处理群名称「权限问题处理群」 | 小程序确认文案常量 | 不要让用户输入群名或 key |

发送只认 `X-PAGODA-USER-ID`。body 里的工号与头不一致时忽略 body，并打一条告警日志。

## 10. 开发顺序

1. Java 抽出共用过滤谓词，完成 `permission-overview`、`permission-diagnose`、`permission-send`。用两个已知工号对一下：架构没挂的店、缺片区被滤掉的店。先在测试群发一条 markdown，确认颜色和 4096 限制。
2. ai-store `summary` 和 `explain` 直接调 Java。模型关掉时，`explain` 仍返回证据。
3. SL 只加四条透传，不写分支。小程序进页打概览，说明和举证打 ai-store，发送打 Java。
4. 「这不是我的片区」只接通到 `PENDING`。规则另开任务，不挡第一期。

## 11. 验收对照

对应产品设计第 10 节，开发完成时要能直接核对：

| 验收 | 由谁保证 |
| --- | --- |
| 进页不填表能看到岗位、每岗门店、数据权限 | 小程序 + Java overview |
| 等待文案是「AI 分析中」 | 小程序 |
| 架构没挂的店，责任方是权限架构，证据写明权限域未返回 | Java `ARCH_NOT_FOUND` |
| 缺区域或片区，责任方是门店中台，空字段与门店详情一致；大区空不能单独成结论 | Java `FILTERED_MISSING_CODE` |
| 模型关掉，两张单仍可复制、可发送 | ai-store 降级返回 Java 证据 |
| 确认后群里出现 markdown，正文与页面证据一致，带发起人；未确认不进群 | Java `permission-send` |
| 直接反馈标题是「直接反馈」，含原话和权限摘要，不含责任方 | Java 模板 |
| SL 路由里没有结论判断、markdown 拼接和 webhook 调用 | 代码评审 |
