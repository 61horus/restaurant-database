# 餐厅点餐预约系统 · 数据库设计

课程作业 —— Introduction to Data Modeling and Databases，Lab 14。
陆一睿 · 24046523 · 2026 年 11 月 · MySQL 8.0.39 / MySQL Workbench 8.0

七张表的餐厅点餐与预约数据库：约束、时段冲突触发器、一个汇总视图、18 条查询，
以及按岗位划分的三个角色。按第三范式设计。

## 文件

| 文件 | 内容 |
|---|---|
| `01_schema.sql` | 建库、7 张表（26 个属性）、主外键与 CHECK 约束、时段冲突触发器、样例数据、视图 `v_OrderSummary` |
| `02_queries_view_grants.sql` | 18 条查询（含视图查询）、三个角色的创建与列级授权、一次事务演示 |
| `er-diagram.png` | ER 图，Chen 记号 |
| `er-diagram.drawio` | ER 图源文件（draw.io 可直接编辑） |
| `requirements.docx` | 需求文档：业务规则、实体与属性的来源、范式推导 |

## 运行

先 `01`，再 `02`（`01` 里有 `DROP DATABASE IF EXISTS`，可以反复重跑）。

```powershell
mysql -u root -p --default-character-set=utf8mb4 < 01_schema.sql
mysql -u root -p --default-character-set=utf8mb4 < 02_queries_view_grants.sql
```

## 七张表

```
CUSTOMER ──< RESERVATION >── DINING_TABLE ──< ORDERS >── ORDER_ITEM >── MENU_ITEM >── CATEGORY
```

- 两处多对多各拆一张连接表：顾客 × 桌位 → `RESERVATION`，订单 × 菜品 → `ORDER_ITEM`。
  所以 `RESERVATION` 和 `ORDER_ITEM` 都是消解表，不是第 8 个实体。
- 付款只用一个布尔列 `ORDERS.is_paid`，不单独建表：一笔订单只有一个付款状态，
  拆表只会多一次 JOIN。

## 两条值得说的规则

**同一桌位同一时段不许重复预约。** MySQL 没有 `EXCLUDE` 那样的区间排他约束，
只能在 `BEFORE INSERT` 触发器里判断：一次预约默认占桌 2 小时，
新预约的 `[start, start+2h)` 与已有区间相交就 `SIGNAL SQLSTATE '45000'` 拒绝，
这一行不会写入。

**授权按岗位，不按表。** 三个角色对应餐厅里真实的三类人：

| 角色 | 权限 |
|---|---|
| `r_manager` | 全部 |
| `r_waiter` | 读分类 / 菜品 / 桌位，对订单与订单明细读、插、改 |
| `r_reception` | 建预约、读汇总视图，**只能更新 `ORDERS.is_paid` 这一列** |

列级授权是这套设计最细的地方：前台能标记"已付款"，但不能改金额、不能改桌号。

## 说明

- 这是课程作业，不是上线系统：没有应用层、没有并发压测，触发器在并发插入下的竞态没有验证。
- **公开版本把三个 `CREATE USER` 的密码换成了占位符**（`CHANGE_ME_*`），运行前请自己填。