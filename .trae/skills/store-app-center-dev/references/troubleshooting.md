# store-app-center 排错

排查顺序固定：**异常栈 → SQL 与参数 → 断点**。不要一上来就 debug。

## 启动类

| 现象 | 可能原因 | 处理 |
|------|----------|------|
| 启动卡住 / 连接超时 | 没连 VPN，内网 MySQL / Redis 不可达 | 连 VPN；确认根 `application.properties` 的 DB 地址可达 |
| 启动后刷一堆状态机日志 | `StoreApplication` 里 Spring StateMachine demo 每次都跑 | 正常现象，忽略 |
| 端口被占用 | 8080 已有实例 | `lsof -i :8080`，停掉旧进程或改 `server.port` |
| 找不到配置项 | profile 覆盖缺失 | 默认 `local` 读根配置；`prod/` `staging/` `test/` 只有覆盖项，新增配置要四处同步 |
| 编译报缺依赖 | 私有仓库未生效 | 用 `-s ./settings.xml`（不要提交/外传该文件） |
| 启动报 `@package.environment@` 未替换 | 直接跑了 IDE 默认打包 | IDE 跑 `StoreApplication` 不走资源过滤；打包用 `./mvnw -P<env> ...` |

## SQL / 持久层

| 现象 | 排查 |
|------|------|
| `Invalid bound statement (not found)` | ① XML 是否在 `src/main/resources/mybatis/<模块>/`（**不是** `java/` 目录）② `namespace` 是否短名 ③ DAO 字符串与 `<select id>` 是否逐字符一致 ④ 改过 XML 后是否重新编译（`target/classes` 里的旧副本） |
| SQL 不打印 | ① `log-impl=StdOutImpl` 是否被 profile 覆盖 ② 方法是否真的走到 DAO ③ 是否被 `@Transactional` 外的分支短路 |
| 查询结果字段全 null | `resultType` 与列别名不对齐；`PageResponse` 缺无参构造/setter；联表字段没起别名 |
| 分页 total 偏大 | count 语句一对多 JOIN 放大行数；改成 `count(distinct a.id)` 或独立 count |
| 查不到本应存在的数据 | 漏 `delete_ind = '2'`，或把 `'1'/'2'` 搞反（**`'2'` 才是未删除**） |
| `in ()` 语法错误 | 集合为空仍拼了 `<foreach>`；Service 里先判空 |
| 更新影响 0 行 | 条件里带了 `is_valid='1'` 但记录已作废；或漏了 `delete_ind` |

## Feign / 三方

| 现象 | 排查 |
|------|------|
| 域名解析失败 / 连接拒绝 | `@FeignClient(name="aistore-region")` ↔ `feign.client.aistore-region` 是否配对；profile 里该环境是否配了地址 |
| 401 / 签名失败 | 三方凭据（企业微信 secret、腾讯文档 token）是否当前环境有效；不要打印明文凭据 |
| 三方返回成功但数据为空 | 看 Handler 里的响应字段映射，是否需要解一层 `data` |
| 偶发超时 | `resilience4j.timelimiter.instances.*.timeout-duration` 配置（当前仅 `apiBasicUserDetail` 启用 10s） |

## 配置 / 环境

| 现象 | 排查 |
|------|------|
| 时间差 8 小时 | JDBC `serverTimezone`、`@JsonFormat(timezone="GMT+8")`、`LocalDate` vs `Date` 混用 |
| 配置改了不生效 | IDE 跑的是 `target/classes` 旧副本 → Rebuild；或改错 profile 文件 |
| 脱敏不生效 | `framework.security.sensitive.*` 的字段名是否与出参字段一致 |

## 业务规范类

| 现象 | 说明 |
|------|------|
| 跨模块注入 DAO 报循环依赖 / 事务不生效 | 不允许引外部 DAO，改引 Service 接口或 Handler |
| 重载 `BaseService` 方法后软删失效 | 框架默认方法不要 override，另起方法名 |
| 返回值前端解析不了 | 接口缺 `@AutoResult`，或导出接口没加 `value=false` 导致双重包装 |
| 断点进不去 | 端口被旧进程占用，实际请求打到了旧代码；或 IDEA 连的是远程进程 |

## 调试建议

- 先在 Controller 打断点确认**请求进来了**，再在 ServiceImpl 打断点
- 参数问题在 Controller 第一行看 `condition`；SQL 问题开 `log-impl` 看最终语句
- 三方问题在 Handler 出入口看请求/响应 JSON
- 改完必须 `./mvnw -q -DskipTests compile`，再 `curl :8080/health/check` + 目标接口
