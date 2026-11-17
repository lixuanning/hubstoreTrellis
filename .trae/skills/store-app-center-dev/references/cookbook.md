# store-app-center 常用写法速查

## 1. 统一返回 `@AutoResult`

```java
@AutoResult                      // 统一包装（成功/失败结构由框架决定）
@RestController
@RequestMapping("api/aixdbasic/warning")

@AutoResult(value = false)       // 关闭包装：文件流、Excel 导出、下载
```

不要在 Controller 里手工构造 `Result` / `Map` 响应体。

## 2. 参数校验

```java
ValidateHelper.validateNull(condition, new String[]{"storeCode", "warningItemNo"});
```

字段为 null / 空串时由框架抛参数异常；一次列全必填项。Service 层（服务间调用场景）再兜一次。

## 3. 当前用户

```java
String userCode = UserInfoContext.getCurrentUserCode();
```

不要在请求头里手找 token，也不要信任前端传的 userCode。

## 4. 业务异常

```java
throw new BusinessException("该预警项已作废，不能重复提交");
throw new BusinessException("字段:{},字段类型：{}不符合要求", fieldName, inputFieldType);
```

## 5. 通用 CRUD（`BaseService` 默认方法，勿重载）

```java
this.save(dto);            // 新增
this.edit(dto);            // 按主键更新
this.deleteObject(dto);    // 删除（框架处理软删）
this.findById(id);         // 主键查询
this.list(condition);      // 条件列表
this.page(pageQueryBean);  // 分页
```

自定义语句走本模块 DAO：`this.list("语句id", param, Xxx.class)` / `this.edit("语句id", param)` / `dao.page2("语句id", page, RowClass)`。

## 6. 分页

```java
// 入参：PageQueryBean<XxxDto>（前端 pageNum / pageSize + 业务条件）
// 出参：PageQueryBean<XxxPageResponse>
return xxxDao.page2("getXxxPage", page, XxxPageResponse.class);
```

- 行模型必须是独立类，不要复用 `dto`
- count 语句若一对多 JOIN 会导致 total 放大

## 7. 幂等

```java
@Idempotent(key = "code", time = 3000)
@RequestMapping(value = "submit", method = RequestMethod.POST)
```

`key` = 请求对象字段名；`time` = 毫秒窗口。只加写接口。

## 8. 日志

```java
private IEventLogger logger = Logtube.getLogger(XxxServiceImpl.class);

logger.keyword("warningReport").info("上报参数：{}", JSON.toJSONString(param));
logger.keyword("warningReport").error("上报失败，storeCode={}", storeCode, e);
```

关键字用业务动作名；异常对象放最后一个参数保留堆栈。

## 9. JSON 字段查询（MySQL）

```xml
and JSON_SEARCH(a.inner_person_info, 'one', #{personCode}, NULL, '$[*].personCode') IS NOT NULL
```

读写用 `JSONArrayTypeHandler` / `JSONObjectTypeHandler`。

## 10. 枚举

```java
public enum YesOrNo implements BaseEnum {
    YES("1", "是"), NO("0", "否");
    ...
}
// 判断
YesOrNo.YES.eq(value);
// 取值/描述
YesOrNo.getDesc("1");
```

## 11. 时间

```java
@JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss", timezone = "GMT+8")
private Date warningDate;

ProjectDateUtils.format(...);   // 统一用工具类，不要 new SimpleDateFormat
```

## 12. Redis

```java
// 走 common 里的 RedisCacheHelper + StoreRedisKey，不要直接注入 RedisTemplate 拼 key
```

## 13. Excel 导出

- 字段用导出枚举声明（顺序 + 表头）
- 接口标 `@AutoResult(value = false)`，直接写 `HttpServletResponse`
- 大数据量分页查 + 流式写，不要一次性全查

## 14. 集合处理

```java
// 取字段集合、分组、转 Map 用 Stream；注意空集合判空
Map<String, List<XxxDto>> group = list.stream().collect(Collectors.groupingBy(XxxDto::getStoreCode));
```

## 15. 代码风格

- 缩进 Tab；类头保留 `@author/@since/@version`
- 无 Lombok；不用通配 import；不留未使用 import
- 状态码/类型码必须枚举化
