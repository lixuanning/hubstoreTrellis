# 新增一个接口 —— 10 步

以「在 `aixdbasic` 模块加一个门店预警备注接口」为例。表 `warning_item_remark`，接口 `POST /api/aixdbasic/warning/remark/save`。

---

## Step 1 定入口与命名

| 项 | 值 |
|----|-----|
| 调用方 | 小程序 → `api` 包，URL `api/aixdbasic/warning/remark/save` |
| Controller | `ApiWarningRemarkController` |
| DTO | `WarningItemRemarkDto`（表映射） |
| Service | `WarningItemRemarkService` / `Impl` |
| DAO | `WarningItemRemarkDao` |
| XML | `src/main/resources/mybatis/aixdbasic/WarningItemRemarkMapper.xml` |

一个 Controller 对应一张表的 CRUD；已有 Controller 时**追加方法**，不要为单个方法新建类。

> **`aixdbasic` 只是本示例选用的 Java 包名**（AI 巡店预警域），不是网关或 URL 公共前缀。真实模块名从 `src/main/java/com/bgkj/store/` 下挑（`basic` / `task` / `sqqdbasic` / `wedoc` / …）。若接口要给小程序用，还要在 `storehub-servless` 对应目录新增一个 `.post.ts`，里面 `apis.storeAppCenter.post('/api/<模块>/<路径>', body)`；前端调的是这个 serverless 文件路由，不是 `/api/...`。

## Step 2 表对象（DTO）

`src/main/java/com/bgkj/store/aixdbasic/domain/dto/WarningItemRemarkDto.java`

```java
package com.bgkj.store.aixdbasic.domain.dto;

import com.bgkj.store.common.base.ServerBaseEntity;

/** 预警备注表 */
public class WarningItemRemarkDto extends ServerBaseEntity {

    private Long id;
    private String warningItemNo;
    private String storeCode;
    private String remark;
    private String deleteInd;   // '2' = 未删除

    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }
    public String getWarningItemNo() { return warningItemNo; }
    public void setWarningItemNo(String warningItemNo) { this.warningItemNo = warningItemNo; }
    public String getStoreCode() { return storeCode; }
    public void setStoreCode(String storeCode) { this.storeCode = storeCode; }
    public String getRemark() { return remark; }
    public void setRemark(String remark) { this.remark = remark; }
    public String getDeleteInd() { return deleteInd; }
    public void setDeleteInd(String deleteInd) { this.deleteInd = deleteInd; }
}
```

- 继承 `ServerBaseEntity`（审计字段由框架管，不要自己写 `createTime`/`updateTime` 的赋值）
- 手写 getter/setter，**不要 Lombok**
- 字段只放表列；联表/统计字段放 `domain/extend/`

## Step 3 Mapper XML

`src/main/resources/mybatis/aixdbasic/WarningItemRemarkMapper.xml`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE mapper PUBLIC "-//mybatis.org//DTD Mapper 3.0//EN"
        "http://mybatis.org/dtd/mybatis-3-mapper.dtd">
<mapper namespace="WarningItemRemarkMapper">

    <sql id="columns"> a.id, a.warning_item_no, a.store_code, a.remark, a.delete_ind </sql>

    <select id="remarkList" parameterType="com.bgkj.store.aixdbasic.domain.dto.WarningItemRemarkDto"
            resultType="com.bgkj.store.aixdbasic.domain.dto.WarningItemRemarkDto">
        select <include refid="columns"/>
        from warning_item_remark a
        <where>
            a.delete_ind = '2'
            <if test="storeCode != null and storeCode != ''"> and a.store_code = #{storeCode} </if>
            <if test="warningItemNo != null and warningItemNo != ''"> and a.warning_item_no = #{warningItemNo} </if>
        </where>
        order by a.id desc
    </select>

</mapper>
```

- `namespace` 只写短名
- 通用 CRUD（save/update/delete/findById/list/page）**不用写**，框架已提供
- 要么整文件不写 `delete_ind` 条件（用框架默认 CRUD 时由框架处理），**要么自己写查询就自己带 `delete_ind='2'`**

## Step 4 DAO

`…/aixdbasic/dao/WarningItemRemarkDao.java`

```java
package com.bgkj.store.aixdbasic.dao;

import com.bgkj.store.aixdbasic.domain.dto.WarningItemRemarkDto;
import com.ymt.mybatis.BaseMapper;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public class WarningItemRemarkDao extends BaseMapper<WarningItemRemarkDto> {

    /** 按门店查备注列表 */
    public List<WarningItemRemarkDto> remarkList(WarningItemRemarkDto param) {
        return this.list("remarkList", param, WarningItemRemarkDto.class);
    }
}
```

方法里第一个字符串 = XML 语句 id，**必须逐字符一致**。

## Step 5 Service 接口

`…/aixdbasic/service/WarningItemRemarkService.java`

```java
package com.bgkj.store.aixdbasic.service;

import com.bgkj.store.aixdbasic.domain.dto.WarningItemRemarkDto;

import java.util.List;

public interface WarningItemRemarkService {

    List<WarningItemRemarkDto> remarkList(WarningItemRemarkDto condition);

    int saveRemark(WarningItemRemarkDto condition);
}
```

## Step 6 Service 实现

`…/aixdbasic/service/impl/WarningItemRemarkServiceImpl.java`

```java
package com.bgkj.store.aixdbasic.service.impl;

import com.bgkj.store.aixdbasic.dao.WarningItemRemarkDao;
import com.bgkj.store.aixdbasic.domain.dto.WarningItemRemarkDto;
import com.bgkj.store.aixdbasic.service.WarningItemRemarkService;
import com.ymt.common.base.BaseService;
import com.ymt.common.context.UserInfoContext;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
@Transactional
public class WarningItemRemarkServiceImpl extends BaseService<WarningItemRemarkDto>
        implements WarningItemRemarkService {

    @Autowired
    private WarningItemRemarkDao warningItemRemarkDao;

    @Override
    public List<WarningItemRemarkDto> remarkList(WarningItemRemarkDto condition) {
        return warningItemRemarkDao.remarkList(condition);
    }

    @Override
    public int saveRemark(WarningItemRemarkDto condition) {
        condition.setDeleteInd("2");
        // 需要当前用户编码时：UserInfoContext.getCurrentUserCode()
        return this.save(condition);   // BaseService 默认方法
    }
}
```

- 类上 `@Transactional`
- 只有一个 DAO 时用字段注入；不要 `new` DAO
- 不要 override `save` / `edit` / `list` / `page`

## Step 7 Controller

`…/aixdbasic/api/ApiWarningRemarkController.java`

```java
package com.bgkj.store.aixdbasic.api;

import com.bgkj.store.aixdbasic.domain.dto.WarningItemRemarkDto;
import com.bgkj.store.aixdbasic.service.WarningItemRemarkService;
import com.ymt.common.annotation.AutoResult;
import com.ymt.web.helper.ValidateHelper;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestMethod;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@AutoResult
@RestController
@RequestMapping("api/aixdbasic/warning/remark")
public class ApiWarningRemarkController {

    @Autowired
    private WarningItemRemarkService warningItemRemarkService;

    @RequestMapping(value = "list", method = RequestMethod.POST)
    public List<WarningItemRemarkDto> list(@RequestBody WarningItemRemarkDto condition) {
        ValidateHelper.validateNull(condition, new String[]{"storeCode"});
        return this.warningItemRemarkService.remarkList(condition);
    }

    @RequestMapping(value = "save", method = RequestMethod.POST)
    public int save(@RequestBody WarningItemRemarkDto condition) {
        ValidateHelper.validateNull(condition, new String[]{"storeCode", "warningItemNo", "remark"});
        return this.warningItemRemarkService.saveRemark(condition);
    }
}
```

- 本项目统一 `@RequestMapping(value = "xxx", method = RequestMethod.POST)`，不用 `@PostMapping`
- 必填字段一次性列全
- 写接口考虑加 `@Idempotent(key = "warningItemNo", time = 3000)`

## Step 8 请求/响应模型（按需）

入参比表字段多、或出参要联表时，建 `domain/extend/` 模型：

```java
// domain/extend/WarningRemarkSaveRequest.java
// domain/extend/data/WarningRemarkData.java（列表行）
```

`PageQueryBean` 分页：

```java
public PageQueryBean<WarningRemarkData> remarkPage(PageQueryBean<WarningItemRemarkDto> page) {
    return warningItemRemarkDao.page2("getRemarkPage", page, WarningRemarkData.class);
}
```

## Step 9 编译 + 启动 + 验证

```bash
./mvnw -q -DskipTests compile
curl -s http://localhost:8080/health/check
curl -s -X POST http://localhost:8080/api/aixdbasic/warning/remark/save \
  -H 'Content-Type: application/json' \
  -d '{"storeCode":"S001","warningItemNo":"W001","remark":"已整改"}' | python3 -m json.tool
curl -s -X POST http://localhost:8080/api/aixdbasic/warning/remark/list \
  -H 'Content-Type: application/json' -d '{"storeCode":"S001"}' | python3 -m json.tool
```

## Step 10 收尾检查

- [ ] 入口前缀与调用方匹配（api / omp / controller）
- [ ] 跨模块依赖只引 Service / Handler
- [ ] 写接口是否要 `@Idempotent`
- [ ] 三方调用日志带 `logger.keyword("...")`
- [ ] 没有 Lombok / 明文密钥 / `System.out`
- [ ] 若沉淀了新规律 → 同步 `.trellis/spec/store-app-center/backend/`
