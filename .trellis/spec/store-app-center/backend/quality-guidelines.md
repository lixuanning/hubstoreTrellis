# store-app-center — 质量指南

## 1. 硬约束（违反即打回）

| 规则 | 说明 |
|------|------|
| **不用 Lombok** | Entity / DTO / Extend 全部手写 getter/setter（IDE 生成）；`pom.xml` 里也没有 Lombok 依赖 |
| **不重载 `BaseService` 默认方法** | `save` / `edit` / `deleteObject` / `findById` / `list` / `page` 不要 override，重载会绕过框架的软删与审计字段 |
| **不跨模块引 DAO** | 跨模块只引 Service 接口或 `service/handler/*Handler` |
| **Controller 不写业务** | 只做 `ValidateHelper` 校验 + 调 Service |
| **`namespace` 用短名** | `<mapper namespace="XxxMapper">`，不带包路径 |
| **不加 `@MapperScan` / `mapper-locations`** | 框架自动装配 |
| **返回 `@AutoResult`** | 导出类接口用 `@AutoResult(value = false)` |

## 2. 命名与对象职责

| 后缀 | 位置 | 职责 | 示例 |
|------|------|------|------|
| `XxxDto` | `domain/dto` | 表映射对象，字段与表列一一对应，`extends ServerBaseEntity` | `WarningItemMainDto` |
| `XxxEntity` | `domain/entity` | 聚合 / 视图实体 | — |
| `XxxRequest` / `XxxResponse` | `domain/extend` | 接口入参 / 出参 | `FeedBackSubmitRequest` |
| `XxxData` / `XxxVo` | `domain/extend/data` | 页面 / 统计行模型 | `WarningItemData` |
| `ApiXxxController` | `api/` | 小程序入口 | `ApiWarningItemMainController` |
| `OmpXxxController` | `omp/` | 运营后台入口 | `OmpWarningItemMainController` |
| `XxxHandler` | `service/handler` | 三方 / 跨模块聚合 | `WarningReportHandler` |

- 分页行模型必须单独建模（`XxxPageResponse`），不要复用 `dto` 接收联表字段
- 联表 / 统计字段一律放 `extend`，不要污染 `dto`

## 3. 枚举与常量

```java
// 实现 BaseEnum，提供三个静态方法：getValue / getDesc / message
public enum YesOrNo implements BaseEnum {
    YES("1", "是"), NO("0", "否");
    private String value;
    private String desc;
    @Override public boolean eq(String value) { return this.value.equals(value); }
    public static String getValue(String desc) { return EnumUtil.getValue(values(), desc); }
    public static String getDesc(String value) { return EnumUtil.getDesc(values(), value); }
    public static String message() { return EnumUtil.toString(values()); }
}
```

- 判断用 `YesOrNo.YES.eq(value)`，不要写 `"1".equals(value)`
- 新增枚举放 `common/enums/`（跨模块）或模块自己的 `domain/`（仅本模块）
- 魔法值（状态码、类型码）必须落成枚举或常量

## 4. 时间处理

- 统一用 `ProjectDateUtils`（`common/utils/`）做格式化 / 解析，不要各处 `new SimpleDateFormat`
- 出参时间字段加 `@JsonFormat(pattern = "yyyy-MM-dd HH:mm:ss", timezone = "GMT+8")`
- 时间差 8 小时先查：JDBC `serverTimezone`、`@JsonFormat` 时区、`LocalDate` vs `Date` 混用
- 数据库默认值字段（`create_time` / `update_time`）不要手填

## 5. 配置读取

- 业务配置统一走 `common/ConfigProperties`（内部按 `store` / `zzqxy` / `mdy` / `mdzyy` / `txcdy` / `aixd` / `wedoc` / `aistore` 分组）
- 三方前缀：企业微信 `config.txcdy.*`、腾讯文档 `config.wedoc.*`、大华 `cloud.dahua.*`、Spring AI `spring.ai.deepseek.*` / `spring.ai.dashscope.*`
- 不要在代码里硬编码环境域名 / 密钥；新增配置项要同时补 `application.properties` 与 `prod/`、`staging/`、`test/` 覆盖
- 不把任何真实密钥、密码、仓库凭据写进代码、文档、spec

## 6. 事务

- `ServiceImpl` 类上标 `@Transactional`，方法内不要自己 `try/catch` 吞掉异常（否则回滚失效）
- 需要不回滚的旁路操作（发消息、写日志、调三方）放到事务方法之外或用独立 Handler
- 大循环内的逐条写库先评估批量语句（`foreach` / `batchUpdateXxx`）

## 7. 代码风格

- 缩进 **Tab**（与现有文件一致，IDE 已按项目配置）
- 类头 Javadoc 保留 `@author / @since / @version`；新增方法至少一行说明
- import 不留未使用项，不用通配 `import xxx.*`（现有 `WarningItemMainServiceImpl` 里的 `domain.extend.*` 属历史遗留，新代码别学）
- 一个方法只做一件事，超过 ~80 行考虑拆到 Handler

## 8. 改动后自检

```bash
# 编译（必跑，最快的类型检查）
./mvnw -q -DskipTests compile

# 只改配置 / XML：确认能启动 + 目标接口通
curl -s http://localhost:8080/health/check
curl -s -X POST http://localhost:8080/<api>/<模块>/<方法> \
  -H 'Content-Type: application/json' -d '{...}'
```

## 9. 提交前清单

- [ ] `./mvnw -q -DskipTests compile` 通过
- [ ] 新增 XML 语句 id 与 DAO 字符串一一对应，`namespace` 是短名
- [ ] 查询都带 `delete_ind = '2'`
- [ ] 跨模块依赖走 Service / Handler，没有引外部 DAO
- [ ] 没有重载 `BaseService` 默认方法
- [ ] 没有 Lombok、没有 `System.out`、没有明文密钥
- [ ] 写接口评估过是否要 `@Idempotent`
- [ ] 导出接口是 `@AutoResult(value = false)`
