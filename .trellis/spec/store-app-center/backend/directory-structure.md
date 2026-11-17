# store-app-center 目录结构

> Java 21 + Spring Boot 业务服务端（端口 8080）。**两层分包**：先按业务模块（`aixdbasic` / `task` / …），再按分层（`api` / `service` / `dao` / `domain`）。

```
store-app-center/
├── pom.xml / mvnw / mvnw.cmd / settings.xml      # Maven Wrapper + 私有仓库配置（含明文凭据，勿外传）
├── Dockerfile                                   # acicn/jdk:21 → target/store.jar
├── doc/                                         # 9 篇上手文档（导航见 doc/README.md）
└── src/main/
    ├── java/com/bgkj/store/
    │   ├── StoreApplication.java                # 启动类：端口 8080，每次启动跑状态机 demo
    │   ├── common/                              # 跨模块基础设施
    │   │   ├── base/ServerBaseEntity.java        # 所有 Entity 父类（继承 com.ymt.common.entity.BaseEntity）
    │   │   ├── config/  enums/  utils/  properties/  handler/
    │   │   ├── ConfigProperties.java             # 8 组业务配置聚合（store/zzqxy/mdy/mdzyy/txcdy/aixd/wedoc/aistore）
    │   │   └── enums/YesOrNo.java                # BaseEnum 实现示例
    │   ├── aixdbasic/                            # AI 巡店预警（api/omp/controller/dao/service/domain）
    │   ├── basic/                                # 门店、人员、菜单、角色（系统基础域）
    │   ├── task/                                 # 任务与子任务
    │   ├── message/                              # 企业微信消息
    │   ├── sqqdbasic/                            # 售罄（sell-out）业务
    │   ├── apiclient/                            # 外部系统 HTTP 客户端（17 个子包，每个含 Feign + handler）
    │   ├── third/                                # 三方能力封装（预警上报等）
    │   ├── wedoc/                                # 腾讯文档智能表格
    │   ├── job/                                  # 定时任务
    │   ├── outer/                                # 对外接口
    │   ├── gxlbasic/  example/                   # 小模块 / 示例
    │   └── <模块>/                                # 单模块内的标准布局 ↓
    │       ├── api/ApiXxxController.java          # /api/<模块>/**
    │       ├── omp/OmpXxxController.java          # /omp/<模块>/**
    │       ├── controller/XxxController.java      # /<模块>/**（内部）
    │       ├── service/XxxService.java
    │       ├── service/impl/XxxServiceImpl.java
    │       ├── service/handler/XxxHandler.java
    │       ├── dao/XxxDao.java
    │       └── domain/
    │           ├── dto/                           # 表映射对象（与表字段一一对应）
    │           ├── entity/                        # 聚合/视图实体
    │           └── extend/                        # 请求/响应模型（extend/data 放返回数据）
    └── resources/
        ├── application.properties                 # 默认 profile=local，实际生效配置
        ├── logtube.properties                     # 日志上报
        ├── mybatis/<模块>/XxxMapper.xml            # SQL（namespace 用短名）
        └── prod/ staging/ test/                   # profile 覆盖配置
```

## 三种入口前缀（不可混用）

| 前缀 | 目录 | 调用方 | 示例 |
|------|------|--------|------|
| `api/<模块>/**` | `api/` | 小程序（经 serverless） | `/api/aixdbasic/warning/list` |
| `omp/<模块>/**` | `omp/` | 运营后台 | `/omp/aixdbasic/pushrangeconfig/save` |
| `/<模块>/**` | `controller/` | 内部 / 服务间 | `/aixdbasic/warningfeedbackrecord/page` |

同一个业务两端都要暴露时，**复制一份 Controller**（`ApiXxxController` / `OmpXxxController`），不要靠 if 判断来源——两端参数校验与权限模型不同。

## 单模块标准代码（以 `aixdbasic` 为例）

```java
// api/ApiWarningItemMainController.java
@AutoResult
@RestController
@RequestMapping("api/aixdbasic/warning")
public class ApiWarningItemMainController {
    @Autowired
    private WarningItemMainService warningItemMainService;

    @RequestMapping(value = "list", method = RequestMethod.POST)
    public List<WarningItemMainDto> list(@RequestBody WarningItemMainDto condition) {
        ValidateHelper.validateNull(condition, new String[]{"storeCode"});
        return this.warningItemMainService.itemMainList(condition);
    }
}
```

```java
// dao/WarningItemMainDao.java —— 一条语句一个方法，不自带业务判断
@Repository
public class WarningItemMainDao extends BaseMapper<WarningItemMainDto> {
    public List<WarningItemData> warningInStoreItemDataList(WarningInStoreReceiveRequest request) {
        return this.list("warningInStoreItemDataList", request, WarningItemData.class);
    }
}
```

```java
// service/impl/WarningItemMainServiceImpl.java —— 不重载 BaseService 默认方法
@Service
@Transactional
public class WarningItemMainServiceImpl extends BaseService<WarningItemMainDto>
        implements WarningItemMainService {
    @Autowired
    private WarningFileRefService warningFileRefService;   // 跨模块只引 Service / Handler
}
```

## 新增功能时文件落位

1. 表对象 → `domain/dto/XxxDto.java`（`extends ServerBaseEntity`，手写 getter/setter）
2. SQL → `src/main/resources/mybatis/<模块>/XxxMapper.xml`（`namespace="XxxMapper"` 短名）
3. DAO → `dao/XxxDao.java`（`extends BaseMapper<XxxDto>`）
4. Service → `service/XxxService.java` + `service/impl/XxxServiceImpl.java`
5. 接口 → 按调用方选 `api/` / `omp/` / `controller/`
6. 请求/响应模型 → `domain/extend/`（页面模型放 `domain/extend/data/`）
7. 需要三方或跨模块聚合 → `service/handler/XxxHandler.java`
