# 实施计划：三端权限文档

## 前置（已完成）

- [x] 建任务 `11-19-permission-doc`
- [x] 真实会话取证：`GET /user/getUserInfo` 返回已落 `research/real-user-sample.md`（脱敏）
- [x] 库内配置取证：`research/db-snapshot.md`（5 张表行数 + 20 条岗位映射 + 菜单树）
- [x] 4 个子代理分头考古（小程序 / SL / Java / 权限系统）

## 执行清单

| # | 动作 | 产出 | 校验 |
| --- | --- | --- | --- |
| 1 | 收齐 4 份子代理结论 | 四段 markdown | ✅ 每段都有 file:line |
| 2 | 交叉验证矛盾点 | — | ✅ 登录态（token vs cookie）两处均已写入，不冲突 |
| 3 | 写文档第 1–2 章（链路图 + 数据形状） | `docs/权限体系-三端链路说明.md` | ✅ mermaid 3 张 |
| 4 | 写第 3–5 章（三端各自机制） | 同上 | ✅ 19 处 file:line |
| 5 | 写第 6 章（一次请求的生命周期） | 同上 | ✅ 序号图 + 4 个拒绝点 |
| 6 | 写第 7 章（排障手册） | 同上 | ✅ 4 类症状 |
| 7 | 写第 8 章（坑 + 未确认项） | 同上 | ✅ 10 坑 + 4 未确认 |
| 8 | 脱敏复查 | — | ✅ grep 无 token/cookie/密码/手机号 |
| 9 | 用户 review | — | ⏳ 待确认 |
| 10 | `task.py finish` | — | ⏳ review 后 |

## 产物 2：产品/业务视角文档

用户追加需求（"基于这个再弄一份产品业务方向的"）。

- [x] 从真实 `roleList` 拆出 251 个唯一菜单码（242 页面 / 6 按钮 / 3 其他）
- [x] 8 个顶层入口 × 10 角色的可见性矩阵
- [x] 店长 vs 片区经理的菜单差异（工作台为真子集：独有 7 个门店经营应用 vs 6 个下钻/排名）
- [x] 修正一处事实错误：`dateRange.type = 0` 不是"全国"，而是未定义（前端判为无数据范围）；全国 = type 1 + `scopeList` 值 `*`
- [x] 产出 `docs/权限体系-产品业务说明.md`

## 产物 3：两条主链路时序图（用户补充）

用户在 review 时指出两份文档都缺"两条主链路"的直观时序图。

- [x] 链路 A（岗位自动授权）：工号 → 查岗位 → 岗位+工号查门店 → 门店域补详情 → **过滤（区域+片区编码都非空）** → 定范围类型 → 返前端
      - 代码对齐：`UserInfoComposeHandler.java:791-810`（过滤）、`:1080-1140`（范围类型）、`ZzqxyRemoteHandler.java:168-186`（getStores + getStoreDetails）
- [x] 链路 B（外部数据源数据权限）：数仓 `distribution_code` 分片 → 权限系统授权 → `getUserDistributions` → `WHERE distribution_code IN (...)`
      - 代码对齐：`rbac.service.ts:297-315`、`warnings.service.ts:1825-1833`
- [x] 技术版新增 §6.1 / §6.2，原"请求生命周期"降为 §6.3
- [x] 产品版新增附录 A（两张业务语言时序图 + 三链路的症状归属表）
- [x] 复核：两处 `<b>` 标签会破坏 mermaid 渲染，已改为【】

## 校验命令

```bash
# 脱敏检查：文档里不允许出现这些
grep -nE "s%3A|sk-|1371137|http_serverless_runtime|password" docs/permission-model.md

# 证据完整性：file:line 引用数量
grep -cE "（代码：|（数据：" docs/permission-model.md
```

## 回滚点

文档是纯新增文件，回滚 = 删除 `docs/permission-model.md`，不影响代码。

## 风险

- 会话已过期（实测 `[false|false] 登录失效`），后续若要再实测接口需重新取一次 cookie
- 外部权限系统（pagoda）内部实现不可见，涉及它的结论只能到「调了哪个接口」这一层
