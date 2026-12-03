-- ======================================================================
-- Lab 14　餐厅点餐预约系统 · 查询 / 视图 / 授权
-- 课程：Introduction to Data Modeling and Databases
-- 学生：陆一睿　学号：24046523　班级：240465　日期：2026-11-22
-- 环境：MySQL 8.0.39 / Windows 11 / MySQL Workbench 8.0
-- 运行：mysql -u root -p --default-character-set=utf8mb4 < 02_查询_视图_授权.sql
-- ----------------------------------------------------------------------
-- 18 条查询（含视图查询）、三岗位授权、事务演示。先执行 01 建好库，再跑本文件。
-- ======================================================================
SET NAMES utf8mb4;
USE restaurant_db;

-- --------------------------------------------------------------------
-- Q1　全部菜品按价格从高到低（单表排序）
SELECT menu_item_id, item_name, price
FROM   MENU_ITEM
ORDER  BY price DESC, menu_item_id;

-- --------------------------------------------------------------------
-- Q2　主菜这一类有哪些菜（JOIN + WHERE）
SELECT m.menu_item_id, m.item_name, m.price
FROM   MENU_ITEM m
JOIN   CATEGORY c ON m.category_id = c.category_id
WHERE  c.category_name = '主菜'
ORDER  BY m.price DESC;

-- --------------------------------------------------------------------
-- Q3　每个分类的菜品数、均价、最高价（COUNT / AVG / MAX + GROUP BY）
SELECT c.category_name,
       COUNT(*)               AS Dishes,
       ROUND(AVG(m.price), 2) AS AvgPrice,
       MAX(m.price)           AS MaxPrice
FROM   CATEGORY c
LEFT   JOIN MENU_ITEM m ON c.category_id = m.category_id
GROUP  BY c.category_id, c.category_name
ORDER  BY AvgPrice DESC;

-- --------------------------------------------------------------------
-- Q4　比全店均价更贵的菜（子查询放在 WHERE 里）
SELECT menu_item_id, item_name, price
FROM   MENU_ITEM
WHERE  price > (SELECT AVG(price) FROM MENU_ITEM)
ORDER  BY price DESC;

-- --------------------------------------------------------------------
-- Q5　每张桌的订单数和营业额（JOIN 后分组求和）
SELECT t.table_no,
       COUNT(DISTINCT o.order_id)         AS Orders,
       SUM(oi.quantity * oi.unit_price)   AS Revenue
FROM   DINING_TABLE t
JOIN   ORDERS o     ON t.table_id = o.table_id
JOIN   ORDER_ITEM oi ON o.order_id = oi.order_id
GROUP  BY t.table_id, t.table_no
ORDER  BY Revenue DESC;

-- --------------------------------------------------------------------
-- Q6　从来没有下过单的桌位（LEFT JOIN 找差集）
SELECT t.table_id, t.table_no, t.seat_count
FROM   DINING_TABLE t
LEFT   JOIN ORDERS o ON t.table_id = o.table_id
WHERE  o.order_id IS NULL
ORDER  BY t.table_id;

-- --------------------------------------------------------------------
-- Q7　从来没有被点过的菜（LEFT JOIN 找差集）
SELECT m.menu_item_id, m.item_name, m.price
FROM   MENU_ITEM m
LEFT   JOIN ORDER_ITEM oi ON m.menu_item_id = oi.menu_item_id
WHERE  oi.item_id IS NULL
ORDER  BY m.menu_item_id;

-- --------------------------------------------------------------------
-- Q8　每笔订单的桌号、时间、是否结账和小计（三表 JOIN + GROUP BY）
SELECT o.order_id, t.table_no, o.order_time, o.is_paid,
       COUNT(*)                         AS ItemLines,
       SUM(oi.quantity)                 AS Dishes,
       SUM(oi.quantity * oi.unit_price) AS Amount
FROM   ORDERS o
JOIN   DINING_TABLE t ON o.table_id = t.table_id
JOIN   ORDER_ITEM oi  ON o.order_id = oi.order_id
GROUP  BY o.order_id, t.table_no, o.order_time, o.is_paid
ORDER  BY o.order_id;

-- --------------------------------------------------------------------
-- Q9　还没结账的订单（WHERE 过滤 + 汇总）
SELECT o.order_id, t.table_no, o.order_time,
       SUM(oi.quantity * oi.unit_price) AS UnpaidAmount
FROM   ORDERS o
JOIN   DINING_TABLE t ON o.table_id = t.table_id
JOIN   ORDER_ITEM oi  ON o.order_id = oi.order_id
WHERE  o.is_paid = FALSE
GROUP  BY o.order_id, t.table_no, o.order_time
ORDER  BY UnpaidAmount DESC;

-- --------------------------------------------------------------------
-- Q10　一天里哪个时段最忙（按小时分组）
SELECT HOUR(order_time) AS HourOfDay,
       COUNT(*)         AS Orders
FROM   ORDERS
GROUP  BY HOUR(order_time)
ORDER  BY Orders DESC, HourOfDay;

-- --------------------------------------------------------------------
-- Q11　每位顾客的预约次数，一次没约过的人也要列出来（LEFT JOIN）
SELECT c.customer_id, c.name, c.phone,
       COUNT(r.reservation_id) AS Reservations
FROM   CUSTOMER c
LEFT   JOIN RESERVATION r ON c.customer_id = r.customer_id
GROUP  BY c.customer_id, c.name, c.phone
ORDER  BY Reservations DESC, c.customer_id;

-- --------------------------------------------------------------------
-- Q12　每个分类里最贵的那道菜（相关子查询）
SELECT c.category_name, m.item_name, m.price
FROM   MENU_ITEM m
JOIN   CATEGORY c ON m.category_id = c.category_id
WHERE  m.price = (SELECT MAX(m2.price)
                  FROM   MENU_ITEM m2
                  WHERE  m2.category_id = m.category_id)
ORDER  BY c.category_name;

-- --------------------------------------------------------------------
-- Q13　点过水煮鱼的订单（EXISTS）
SELECT o.order_id, t.table_no, o.order_time
FROM   ORDERS o
JOIN   DINING_TABLE t ON o.table_id = t.table_id
WHERE  EXISTS (SELECT 1
               FROM   ORDER_ITEM oi
               JOIN   MENU_ITEM m ON oi.menu_item_id = m.menu_item_id
               WHERE  oi.order_id = o.order_id
                 AND  m.item_name = '水煮鱼')
ORDER  BY o.order_id;

-- --------------------------------------------------------------------
-- Q14　单笔金额高于全店平均单笔金额的订单（派生表 + HAVING）
SELECT o.order_id, t.table_no,
       SUM(oi.quantity * oi.unit_price) AS Amount
FROM   ORDERS o
JOIN   DINING_TABLE t ON o.table_id = t.table_id
JOIN   ORDER_ITEM oi  ON o.order_id = oi.order_id
GROUP  BY o.order_id, t.table_no
HAVING SUM(oi.quantity * oi.unit_price) > (
         SELECT AVG(amt) FROM (
           SELECT SUM(oi2.quantity * oi2.unit_price) AS amt
           FROM   ORDER_ITEM oi2
           GROUP  BY oi2.order_id) x)
ORDER  BY Amount DESC;

-- --------------------------------------------------------------------
-- Q15　营业额最高的前三张桌（ORDER BY + LIMIT）
SELECT t.table_no, SUM(oi.quantity * oi.unit_price) AS Revenue
FROM   DINING_TABLE t
JOIN   ORDERS o      ON t.table_id = o.table_id
JOIN   ORDER_ITEM oi ON o.order_id = oi.order_id
GROUP  BY t.table_id, t.table_no
ORDER  BY Revenue DESC
LIMIT  3;

-- --------------------------------------------------------------------
-- Q16b　查视图（前台结账只跑这一句）
SELECT order_id, table_no, order_time, Amount
FROM   v_OrderSummary
WHERE  is_paid = FALSE
ORDER  BY order_time;

-- --------------------------------------------------------------------
-- C1　Challenge：一个报表查询同时用上 JOIN + GROUP BY + HAVING + 子查询
-- 人均消费高于全店人均的订单：谁吃得多、吃得多到什么程度
SELECT t.table_no,
       t.seat_count,
       SUM(oi.quantity * oi.unit_price)                    AS Amount,
       ROUND(SUM(oi.quantity * oi.unit_price) / t.seat_count, 2) AS PerHead
FROM   ORDERS o
JOIN   DINING_TABLE t ON o.table_id = t.table_id
JOIN   ORDER_ITEM oi  ON o.order_id = oi.order_id
GROUP  BY o.order_id, t.table_no, t.seat_count
HAVING SUM(oi.quantity * oi.unit_price) / t.seat_count > (
         SELECT AVG(x.amount / x.seats)
         FROM  (SELECT o2.order_id,
                       SUM(oi2.quantity * oi2.unit_price) AS amount,
                       dt.seat_count AS seats
                FROM   ORDERS o2
                JOIN   DINING_TABLE dt ON o2.table_id = dt.table_id
                JOIN   ORDER_ITEM oi2  ON o2.order_id = oi2.order_id
                GROUP  BY o2.order_id, dt.seat_count) x)
ORDER  BY PerHead DESC;

-- ---------------------------------------------------------------- 事务：一笔订单要么全成、要么全不成
START TRANSACTION;

INSERT INTO ORDERS (order_id, table_id, order_time, is_paid)
VALUES (99, 2, '2026-11-22 21:00:00', FALSE);

INSERT INTO ORDER_ITEM (order_id, menu_item_id, quantity, unit_price)
VALUES (99, 4, 1, 48.00), (99, 10, 2, 2.00);

SELECT * FROM v_OrderSummary WHERE order_id = 99;   -- 事务内可见

ROLLBACK;                                           -- 不提交，两行一起消失

SELECT COUNT(*) AS Order99Left FROM ORDERS WHERE order_id = 99;   -- 0

-- ---------------------------------------------------------------- 访问控制设计
-- 三个岗位：店长 / 服务员 / 前台。原则：只给这个岗位真正需要的对象和动作。
DROP USER IF EXISTS 'lab14_manager'@'localhost',
                    'lab14_waiter'@'localhost',
                    'lab14_reception'@'localhost';
DROP ROLE IF EXISTS r_manager, r_waiter, r_reception;
CREATE ROLE r_manager, r_waiter, r_reception;

-- 店长：本库全部权限
GRANT ALL PRIVILEGES ON restaurant_db.* TO r_manager;

-- 服务员：能看菜单与桌位，能开单加菜；不能改菜价、不能删订单
GRANT SELECT ON restaurant_db.CATEGORY      TO r_waiter;
GRANT SELECT ON restaurant_db.MENU_ITEM     TO r_waiter;
GRANT SELECT ON restaurant_db.DINING_TABLE  TO r_waiter;
GRANT SELECT, INSERT, UPDATE ON restaurant_db.ORDERS     TO r_waiter;
GRANT SELECT, INSERT, UPDATE ON restaurant_db.ORDER_ITEM TO r_waiter;

-- 前台：只负责预约与结账；订单只给 is_paid 这一列的 UPDATE（列级权限）
GRANT SELECT, INSERT ON restaurant_db.RESERVATION TO r_reception;
GRANT SELECT ON restaurant_db.v_OrderSummary      TO r_reception;
GRANT UPDATE (is_paid) ON restaurant_db.ORDERS    TO r_reception;

CREATE USER 'lab14_manager'@'localhost'   IDENTIFIED BY 'CHANGE_ME_manager';
CREATE USER 'lab14_waiter'@'localhost'    IDENTIFIED BY 'CHANGE_ME_waiter';
CREATE USER 'lab14_reception'@'localhost' IDENTIFIED BY 'CHANGE_ME_reception';
GRANT r_manager   TO 'lab14_manager'@'localhost';
GRANT r_waiter    TO 'lab14_waiter'@'localhost';
GRANT r_reception TO 'lab14_reception'@'localhost';
SET DEFAULT ROLE ALL TO 'lab14_manager'@'localhost',
                        'lab14_waiter'@'localhost',
                        'lab14_reception'@'localhost';

-- 复核：每个角色实际拿到了什么
SHOW GRANTS FOR r_waiter;
SHOW GRANTS FOR r_reception;
