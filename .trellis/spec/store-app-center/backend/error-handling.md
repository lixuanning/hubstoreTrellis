# store-app-center — 错误处理

> 统一由 `com.ymt.framework` 的 `@AutoResult` + 全局异常处理接管。业务代码只负责**校验**和**抛错**，不手工拼响应体。

## 1. 参数校验（Controller 层）

```java
@AutoResult
@RestController
@RequestMapping("api/aixdbasic/warning")
public class ApiWarningItemMainController {

    @RequestMapping(value = "list", method = RequestMethod.POST)
    public List<WarningItemMainDto> list(@RequestBody WarningItemMainDto condition) {
        ValidateHelper.validateNull(condition, new String[]{"storeCode"});
        return this.warningItemMainService.itemMainList(condition);
    }
}
```

- `ValidateHelper.validateNull(bean, new String[]{...})`：字段为 `null` / 空串时由框架抛参数异常，**不需要**自己 `if (x == null) throw`
- 必填字段全部列进数组，一次校验完，不要一个字段一次
- 校验放 Controller，Service 假设入参已合法（服务间调用例外，需在 Service 再兜一次）

## 2. 业务错误（Service / Handler 层）

```java
import com.ymt.common.exception.BusinessException;

// 只给文案
throw new BusinessException("该预警项已作废，不能重复提交");

// 带错误码（对接三方时透传对方错误）
throw new BusinessException(result.getErrcode(), result.getErrmsg());

// 带占位符
throw new BusinessException("字段:{},字段类型：{}不符合要求", fieldName, inputFieldType);
```

框架捕获后转换为标准错误响应，前端经 serverless 拿到统一格式。

## 3. 禁止项

| ❌ 不要 | 原因 |
|--------|------|
| `try { ... } catch (Exception e) { return null; }` | 吞异常，前端拿到「成功但无数据」，排查成本极高 |
| `catch (Exception e) { e.printStackTrace(); }` | 不走 Logtube，线上无日志 |
| 在 Controller 里 `return new Result<>(500, ...)` | 与 `@AutoResult` 双重包装，结构错乱 |
| 用返回值 `0` / `-1` 表示失败 | Java 侧统一用异常表达失败 |
| `@AutoResult` 方法里手工写 `response.getWriter()` | 包装器会二次写响应 |

需要关闭包装时（文件流 / Excel 导出）：

```java
@AutoResult(value = false)
@RequestMapping(value = "export", method = RequestMethod.POST)
public void export(@RequestBody XxxDto condition) { ... }
```

## 4. 三方调用失败处理

约定：**三方异常在 Handler 内消费并转成 `BusinessException`**，不把三方异常类型抛到 Controller。

```java
// service/handler/ScyRemoteHandler.java
if (!response.isSuccess()) {
    throw new BusinessException(response.getErrorMsg());
}
```

- 可重试的三方（幂等查询类）才加重试；写操作不加自动重试
- 三方超时 / 网络异常要带上下文（哪个系统、哪个接口、哪个门店），日志用 `logger.keyword(...)`，见 [logging-guidelines.md](./logging-guidelines.md)

## 5. 幂等（防重复提交）

```java
@Idempotent(key = "code", time = 3000)   // 3 秒内相同 code 只处理一次
@RequestMapping(value = "submit", method = RequestMethod.POST)
public void submit(@RequestBody FeedBackSubmitRequest request) { ... }
```

- `key` 是请求对象里的字段名（必填，作为去重键），不是任意字符串
- 只加在**写接口**（提交 / 保存 / 支付类），查询接口不要加

## 6. 自检

```bash
# 缺参场景：期望返回框架的参数错误（含提示），而不是 200 + null
curl -s -X POST http://localhost:8080/api/aixdbasic/warning/list \
  -H 'Content-Type: application/json' -d '{}'

# 业务异常场景：期望错误文案原样透出
curl -s -X POST http://localhost:8080/api/aixdbasic/warning/detail \
  -H 'Content-Type: application/json' -d '{"id":-1}'
```
