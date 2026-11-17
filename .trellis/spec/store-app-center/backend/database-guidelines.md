# store-app-center — 数据库指南

> MyBatis + 手写 XML（无 JPA / 无 MyBatis-Plus）。DAO 继承自研 `com.ymt.mybatis.BaseMapper<T>`，Service 继承 `com.ymt.common.base.BaseService<T>`。

## 1. 装配方式（不要手动加扫描）

框架自动完成，**不要**新增以下配置，否则会与自研装配冲突：

- ❌ `@MapperScan`
- ❌ `mybatis.mapper-locations`
- ❌ 在 DAO 上标 `@Mapper`（本项目用 `@Repository`）

唯一约定：XML 放在 `src/main/resources/mybatis/<业务模块>/`，`namespace` 用**短名**。

```xml
<!-- src/main/resources/mybatis/aixdbasic/WarningItemMainMapper.xml -->
<mapper namespace="WarningItemMainMapper">
  <sql id="selectWarningItemMainCloumns"> a.id, a.warning_date, ... a.store_code, a.store_name </sql>
  <select id="getWarningPage" parameterType="...domain.dto.WarningItemMainDto"
          resultType="...domain.extend.WarningItemMainPageResponse"> ... </select>
</mapper>
```

**语句 id 与 DAO 方法里的字符串一一对应**：DAO 传 `"getWarningPage"`，XML 里就必须有 `<select id="getWarningPage">`。改 id 时两处同步改，否则运行时 `Invalid bound statement`。

## 2. 通用 CRUD（走 `BaseService` 默认方法，不要重载）

| 能力 | 调用 | 落点 |
|------|------|------|
| 新增 | `service.save(entity)` / `service.saveObject(entity)` | 框架默认实现 |
| 修改 | `service.edit(entity)` / `service.updateObject(entity)` | 框架默认实现 |
| 删除 | `service.deleteObject(entity)` | 框架默认实现 |
| 主键查询 | `service.findById(id)` | 框架默认实现 |
| 条件列表 | `service.list(condition)` | 框架默认实现 |
| 分页 | `service.page(page)` | 框架默认实现 |

业务里有额外逻辑时，**新写方法名**（如 `itemMainList`），不要 override 上述默认方法——重载会绕过框架的软删 / 审计字段填充。

## 3. 自定义语句的三种包法

```java
@Repository
public class WarningItemMainDao extends BaseMapper<WarningItemMainDto> {

    // 列表：语句 id + 入参 + 返回类型
    public List<WarningItemData> warningInStoreItemDataList(WarningInStoreReceiveRequest request) {
        return this.list("warningInStoreItemDataList", request, WarningItemData.class);
    }

    // 更新：语句 id + 入参
    public void batchUpdateSonTaskStatus(Object param) {
        this.edit("batchUpdateSonTaskStatus", param);
    }
}
```

```java
// 分页：语句 id + PageQueryBean + 返回模型（Service 层调用）
public PageQueryBean<WarningItemMainPageResponse> getWarningPage(PageQueryBean<WarningItemMainDto> page) {
    return warningItemMainDao.page2("getWarningPage", page, WarningItemMainPageResponse.class);
}
```

- `page2` 的第三个参数是**分页行模型**（`domain/extend/*PageResponse`），不是 `dto`；列不匹配会导致字段全 null
- 分页 SQL 不要自己写 `limit`，由框架拼接
- 自定义返回模型必须有无参构造 + 手写 setter（MyBatis 反射赋值）

## 4. 软删与状态字段

```xml
<!-- 列表查询：必须带未删除条件 -->
<where>
  a.delete_ind = '2'
  <if test="storeCode != null and storeCode != ''"> and a.store_code = #{storeCode} </if>
</where>
```

| 字段 | 语义 |
|------|------|
| `delete_ind = '2'` | **未删除**（`'1'` = 已删除） |
| `is_valid = '1'` / `'0'` | 业务有效 / 失效（作废不是删除） |

```xml
<!-- 作废：改 is_valid，同时拦住还有有效附件的记录 -->
<update id="invalidateWarningItemMain">
  update warning_item_main a set a.is_valid = '0'
  where a.id = #{id} and a.delete_ind = '2'
    and not exists(select 1 from warning_file_ref b
                   where b.warning_main_id = a.id and b.is_valid = '1' and b.delete_ind = '2')
</update>
```

## 5. 参数与 SQL 写法

- 用 `#{}`，禁止 `${}` 拼业务参数（注入 + 无法预编译）；需要动态表名/排序时先做白名单校验
- `<if test="x != null and x != ''">` 是本项目最常见的空值判断写法（字符串同时判空串）
- `in` 查询用 `<foreach collection="xxx" item="item" open="(" separator="," close=")">#{item}</foreach>`，调用前在 Service 里判空，避免 `in ()` 语法错误
- 每条 `<select>` 显式写 `resultType`（或 `resultMap`）；跨表字段用别名对齐模型属性，不要依赖 `map-underscore-to-camel-case` 处理别名歧义
- 联表条件里被关联表也要带 `delete_ind = '2'`

## 6. JSON 字段查询

MySQL JSON 列（如 `inner_person_info`）用 `JSON_SEARCH` 判断包含：

```xml
and JSON_SEARCH(a.inner_person_info, 'one', #{personCode}, NULL, '$[*].personCode') IS NOT NULL
```

读写 JSON 列时用框架提供的 `JSONArrayTypeHandler` / `JSONObjectTypeHandler`，不要在 Java 里手写字符串拼接。

## 7. 分页入参与出参

```java
// 入参：PageQueryBean<Dto>，前端传 pageNum / pageSize + 业务条件
// 出参：PageQueryBean<Response>，total 由框架 count 语句得出
```

- `total` 异常先查 count 语句是否与被关联表重复 JOIN（一对多会放大行数）
- 分页接口统一 POST，参数放 body

## 8. 表对象（DTO）约定

- `domain/dto/XxxDto extends ServerBaseEntity`，字段与表列一一对应
- 不写 Lombok，手写 getter/setter
- 字段名 camelCase，列名 snake_case，由框架映射
- 非表字段（统计值、联表字段）放 `domain/extend/`，不要塞进 `dto`
