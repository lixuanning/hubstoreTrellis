# store-app-center — 日志指南

> 日志用 **Logtube**（`io.github.logtube`），不是 SLF4J + Logback 直连。配置文件：`src/main/resources/logtube.properties`。

## 1. 声明方式

```java
import io.github.logtube.Logtube;
import io.github.logtube.core.IEventLogger;

private IEventLogger logger = Logtube.getLogger(XxxServiceImpl.class);
```

- 用当前类做 `getLogger` 的参数，别复制别的类的（现有代码里有 `ReportRemoteTaskHandler` 用错成 `UserInfoComposeHandler.class` 的历史遗留，不要跟着抄）
- 不要用 `@Slf4j`（项目无 Lombok）

## 2. 关键字日志（本项目惯例）

```java
logger.keyword("getStoreManager").info("获取门店的管理人员请求参数：{}", JSON.toJSONString(param));
logger.keyword("warningReport").error("预警上报失败，storeCode={}, err={}", storeCode, err);
```

- `keyword` 是**检索维度**，写业务动作名（`warningReport`、`pushMessage`、`getStoreManager`），不要写类名
- 占位符用 `{}`（不是 `%s`），参数按顺序传
- 三方请求 / 响应日志必须带 `keyword`，方便按关键字捞整条链路

## 3. 级别约定

| 级别 | 用途 | 示例 |
|------|------|------|
| `info` | 业务关键节点、三方出入参 | 上报成功、拉取配置条数 |
| `warn` | 可恢复异常、降级 | 三方返回非成功码但已兜底 |
| `error` | 需要人工介入 | 数据落库失败、核心链路异常 |
| `debug` | 本地排查细节 | 循环内逐条明细（生产不输出） |

## 4. 禁止项

- ❌ `System.out.println` / `e.printStackTrace()` —— 不进 Logtube，线上查不到
- ❌ 在循环里打 `info` 全量列表 —— 改用条数 + 抽样
- ❌ 打印**明文敏感信息**：密码、token、`settings.xml` 凭据、企业微信 secret、数据库连接串密码
- ❌ 打印完整身份证 / 手机号 —— 需要时用 `framework.security.sensitive.*` 脱敏配置
- ❌ 拼接字符串日志（`"a" + b`）—— 用占位符，避免无谓的 `toString` 开销

## 5. SQL 日志

- 本地 `application.properties` 里 MyBatis 的 `log-impl=StdOutImpl`，SQL 与参数直接打到控制台
- 看不到 SQL 时按顺序查：① `log-impl` 是否被 profile 覆盖 ② 方法是否真的走了 DAO ③ XML 语句 id 是否匹配
- 生产不要打开全量 SQL 日志

## 6. 异常日志写法

```java
try {
    thirdService.push(msg);
} catch (Exception e) {
    // 保留堆栈：把异常对象作为最后一个参数传，不要只传 e.getMessage()
    logger.keyword("pushMessage").error("推送企业微信失败，msgId={}", msg.getId(), e);
    throw new BusinessException("消息推送失败，请稍后重试");
}
```

- 记录异常时**必须带异常对象**，否则丢堆栈
- 记录后要么继续抛 `BusinessException`，要么明确降级；不要静默 catch

## 7. 自检

```bash
# 启动后确认 Logtube 已初始化、SQL 已打印
./mvnw spring-boot:run 2>&1 | head -80
```
