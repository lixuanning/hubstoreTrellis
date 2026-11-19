# 真实登录态样本（已脱敏）

> 取证方式：用浏览器真实会话 cookie 调 `GET /user/getUserInfo`（:3001）。token、手机号、门店联系人信息已剔除。

## 顶层结构
```
data.token        (已剔除)
data.userInfo.user             = 20180801033
data.userInfo.attributes       = 企微/组织侧属性
data.userInfo.postTypeCode     = PTSYS000002
data.userInfo.storeErpCode     = 3068
data.userInfo.roleList         = 10 个角色
data.session / realUsers / success
```

## attributes 字段

| 字段 | 值/数量 | 说明 |
| --- | --- | --- |
| oaid | ['20180801033'] | 员工 OA 号 |
| employeeName | ['杨漫'] | 姓名 |
| postInfoAry | 11 项 | 该人持有的全部岗位类别 |
| postTypeCode | PTSYS000002 | **当前生效**岗位类别（决定 x-position-type） |
| storeErpCode | 3068 | 当前门店 |
| roleList | 10 项 | 角色 + 菜单 + 数据范围 |

## 岗位类别（postInfoAry）

| postTypeCode | postType |
| --- | --- |
| 2001 | 店长 |
| PTSYS000032 | 带店店长 |
| PTSYS000002 | 片区经理 |
| 2009 | 加盟商 |
| PTSYS000005 | 片区政委 |
| jt-test | 集团权限--测试用-功能权限 |
| test-dqy-ym | 单区域-功能-ym |
| test01-ym | 单大区-功能-ym |
| test-ym | 多大区-功能-ym |
| test01-dpq-ym | 多片区-功能-ym |
| yqw_my_function_jms | yqw_自定义功能角色_加盟商 |

## 角色 → 菜单数量 → 数据范围类型

| roleCode | roleName | 菜单数 | dateRange.type | 门店数 | isSysInnerRole |
| --- | --- | --- | --- | --- | --- |
| bgms_dz | 店长（ehr） | 148 | 3 | 3 | 1 |
| bgms_pqjl | 片区经理（ehr） | 167 | 2 | 1 | 1 |
| bgms_jms | 加盟商 | 133 | 3 | 4 | 1 |
| bgms_pqzw | 片区政委（ehr） | 123 | 3 | 1 | 1 |
| jt-test | 集团权限--测试用-功能权限 | 133 | 0 | 1 | 0 |
| test-dqy-ym | 单区域-功能-ym | 162 | 1 | 1 | 0 |
| test01-ym | 单大区-功能-ym | 123 | 0 | 1 | 0 |
| test-ym | 多大区-功能-ym | 176 | 0 | 3 | 0 |
| test01-dpq-ym | 多片区-功能-ym | 107 | 2 | 2 | 0 |
| yqw_my_function_jms | yqw_自定义功能角色_加盟商 | 162 | 3 | 3 | 0 |

## roleMenuList 元素结构

```json
[
 {
  "code": "bgms_wd",
  "name": "我的",
  "tags": "页面",
  "treeNodeSort": 0,
  "treeParentCode": ""
 },
 {
  "code": "bgms_rw",
  "name": "任务",
  "tags": "页面",
  "treeNodeSort": 0,
  "treeParentCode": ""
 },
 {
  "code": "bgms_rw_jrsx",
  "name": "今日事项",
  "tags": "页面",
  "treeNodeSort": 0,
  "treeParentCode": "bgms_rw"
 }
]
```

字段：`code`（菜单码，与 `store_app_center.sys_menu.menu_code` 同域）、`name`、`tags`（页面/按钮）、`treeNodeSort`、`treeParentCode`。

`tags` 取值集合：['None', '按钮', '页面']

## 数据范围（dateRange.scopeList）样例

```json
[
 {
  "label": "琼海市德海路2店",
  "value": "3069"
 },
 {
  "label": "琼海市德海路1店",
  "value": "3068"
 },
 {
  "label": "琼海市元亨街店",
  "value": "3074"
 }
]
```
