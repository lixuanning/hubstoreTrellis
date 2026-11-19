# 库内权限配置快照

> 数据源：MySQL `10.201.35.8:3306/store_app_center`（只读查询，2026-11-19）。
> 连接凭据与主机信息见 `store-app-center/src/main/resources/application.properties`。

## 行数（实测）

| 表 | 行数 | 作用 |
| --- | --- | --- |
| `sys_menu` | 58 | 小程序菜单树（`menu_code`/`parent_menu_code`/`menu_name`） |
| `sys_role` | 132 | 角色字典：30 个 `role_type=1`、46 个 `role_type=2`、56 个 `role_type=3` |
| `sys_role_post` | 20 | 岗位类别 → 角色 映射 |
| `sys_role_datarole` | 49 | 功能角色 → 数据角色 映射 |
| `store_menu_config` | 35 | 菜单的组织生效范围（`effect_range`） |

## 字段易错点

- **`delete_ind = '2'` 才是「有效」**。整张 `sys_menu` 58 行全是 `'2'`；按常规 `'0'` 过滤会得到空结果。用户 `getUserInfo` 里的 `positionType[].deleteInd` 同样是 `"2"`。
- `sys_menu.menu_type / level_num / is_leaf / order_num / auth_way` 在现有 58 行里**全部为 NULL**，不要按字段注释去理解（注释写的是 1应用/2菜单/3按钮，实际未启用）。
- 菜单的层级关系完全靠 `parent_menu_code` 表达，根节点该字段为 NULL。
- `store_menu_config.effect_type` 目前只见到 `3`，`effect_range` 是组织编码（如 `yxpszx`、`cdpszx`），表示该菜单对哪些组织开放。

## 岗位类别 → 角色（`sys_role_post` 全量 20 条）

| post_type_code | 岗位 | role_code | 角色 |
| --- | --- | --- | --- |
| 2001 | 店长 | bgms_dz | 店长（ehr） |
| PTSYS000032 | 带店店长 | bgms_dz | 店长（ehr） |
| 2002 | 副店 | bgms_dy | 店员（ehr111） |
| 2003 | 店助 | bgms_dy | 店员（ehr111） |
| 2004 | 班长 | bgms_dy | 店员（ehr111） |
| 2005 | 储干/管培生 | bgms_dy | 店员（ehr111） |
| 2006 | 营业员 | bgms_dy | 店员（ehr111） |
| 2007 | 实习生 | bgms_dy | 店员（ehr111） |
| 2008 | 实习营业员 | bgms_dy | 店员（ehr111） |
| 2010 | 实习储干/管培生 | bgms_dy | 店员（ehr111） |
| 2011 | 时薪伙伴 | bgms_dy | 店员（ehr111） |
| 2009 | 加盟商 | bgms_jms | 加盟商 |
| PTSYS000010 | 合伙人 | bgms_jms | 加盟商 |
| PTSYS000002 | 片区经理 | bgms_pqjl | 片区经理（ehr） |
| PTSYS000006 | 分区经理 | bgms_pqjl | 片区经理（ehr） |
| PTSYS000005 | 片区政委 | bgms_pqzw | 片区政委（ehr） |
| PTSYS000007 | 运营经理 | bgms_yyjl | 运营经理 |
| PTSYS000008 | 区总 | bgms_qz | 区总 |
| PTSYS000009 | 防损督察 | bgms_fsdc | 防损督察 |
| PTSYS000031 | 门店实际经营者 | bgms_qt | 其他（ehr） |

要点：**多个岗位类别可以落到同一个角色**（2002–2011 全部 → `bgms_dy`），所以「岗位」比「角色」细，配置时先看岗位落在哪个角色。

## 菜单树（根节点 + 子节点数，前 12）

| menu_code | 名称 | 子节点数 |
| --- | --- | --- |
| bgms_gzt_shfkzs | 售后反馈助手 | 9 |
| bgms_gzt_jmOA | 加盟OA | 7 |
| bgms_gzt_klbb | 客流报表 | 0 |
| bgms_gzt_sjxt | 测试 | 0 |
| bgms_gzt_wttb | 问题/任务提报 | 0 |
| bgms_gzt_xxcd | 信息触达 | 0 |
| bgms_gzt_dzcnj | 电子秤年检 | 0 |
| bgms_gzt_mdts | 门店投诉 | 0 |
| bgms_gzt_Cruiseshop | 巡店 | 0 |
| bgms_gzt_yjbz | 一键报障（生产环境不要填写数据） | 0 |
| ceshi2 | 测试2 | 0 |
| bgms_gzt_fxyj | 分享有奖 | 0 |

## `sys_role_datarole` 样例

| role_code | role_name | data_role_code | data_role_name |
| --- | --- | --- | --- |
| bgms_dy | 店员（ehr111） | rr_56789 | 2集团总裁_数据 |
| bgms_dy | 店员（ehr111） | uu_3245 | 2防损/区总/运营经理_数据_深圳区 |
| ee_567 | 1全国（除深圳区）防损督查 | rr_56789 | 2集团总裁_数据 |
| lj_qz | 立军_区总 | uu_3245 | 2防损/区总/运营经理_数据_深圳区 |

一个功能角色可对应多个数据角色，说明「能看哪些菜单」和「能看哪些数据」是两个独立维度。

## `store_menu_config` 样例

| menu_code | effect_type | effect_range |
| --- | --- | --- |
| bgms_gzt_spsq | 3 | yxpszx |
| bgms_gzt_spsq | 3 | cdpszx |

同一菜单可配多条 effect_range，表示对多个组织生效。
