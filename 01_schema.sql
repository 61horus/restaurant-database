-- ======================================================================
-- Lab 14　餐厅点餐预约系统 · 建库 / 建表 / 建视图
-- 课程：Introduction to Data Modeling and Databases
-- 学生：陆一睿　学号：24046523　班级：240465　日期：2026-11-22
-- 环境：MySQL 8.0.39 / Windows 11 / MySQL Workbench 8.0
-- 运行：mysql -u root -p --default-character-set=utf8mb4 < 01_建库建表建视图.sql
-- ----------------------------------------------------------------------
-- 7 张表 26 个属性、约束、时段冲突触发器、样例数据、视图 v_OrderSummary。可单独运行。
-- ======================================================================
SET NAMES utf8mb4;
DROP DATABASE IF EXISTS restaurant_db;
CREATE DATABASE restaurant_db
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE restaurant_db;

-- ① 顾客
CREATE TABLE CUSTOMER (
  customer_id INT         NOT NULL AUTO_INCREMENT,
  name        VARCHAR(50) NOT NULL,
  phone       CHAR(11)    NOT NULL,
  CONSTRAINT pk_customer  PRIMARY KEY (customer_id),
  CONSTRAINT uq_customer_phone UNIQUE (phone)
) ENGINE=InnoDB;

-- ② 桌位
CREATE TABLE DINING_TABLE (
  table_id   INT         NOT NULL AUTO_INCREMENT,
  table_no   VARCHAR(10) NOT NULL,
  seat_count TINYINT     NOT NULL,
  CONSTRAINT pk_dining_table PRIMARY KEY (table_id),
  CONSTRAINT uq_table_no UNIQUE (table_no),
  CONSTRAINT chk_seat CHECK (seat_count BETWEEN 1 AND 20)
) ENGINE=InnoDB;

-- ③ 菜品分类
CREATE TABLE CATEGORY (
  category_id   INT         NOT NULL AUTO_INCREMENT,
  category_name VARCHAR(30) NOT NULL,
  CONSTRAINT pk_category PRIMARY KEY (category_id),
  CONSTRAINT uq_category_name UNIQUE (category_name)
) ENGINE=InnoDB;

-- ④ 菜品
CREATE TABLE MENU_ITEM (
  menu_item_id INT           NOT NULL AUTO_INCREMENT,
  category_id  INT           NOT NULL,
  item_name    VARCHAR(50)   NOT NULL,
  price        DECIMAL(10,2) NOT NULL,
  CONSTRAINT pk_menu_item PRIMARY KEY (menu_item_id),
  CONSTRAINT chk_price CHECK (price > 0),
  CONSTRAINT fk_item_category FOREIGN KEY (category_id)
      REFERENCES CATEGORY (category_id)
      ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ⑤ 订单（付款只用一个布尔列，不单独建表）
CREATE TABLE ORDERS (
  order_id   INT      NOT NULL AUTO_INCREMENT,
  table_id   INT      NOT NULL,
  order_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  is_paid    BOOLEAN  NOT NULL DEFAULT FALSE,
  CONSTRAINT pk_orders PRIMARY KEY (order_id),
  CONSTRAINT fk_order_table FOREIGN KEY (table_id)
      REFERENCES DINING_TABLE (table_id)
      ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ⑥ 订单项（订单 1—N 菜品 的消解表，单价做快照）
CREATE TABLE ORDER_ITEM (
  item_id      INT           NOT NULL AUTO_INCREMENT,
  order_id     INT           NOT NULL,
  menu_item_id INT           NOT NULL,
  quantity     SMALLINT      NOT NULL,
  unit_price   DECIMAL(10,2) NOT NULL,
  CONSTRAINT pk_order_item PRIMARY KEY (item_id),
  CONSTRAINT uq_order_dish UNIQUE (order_id, menu_item_id),
  CONSTRAINT chk_qty CHECK (quantity > 0),
  CONSTRAINT fk_oi_order FOREIGN KEY (order_id)
      REFERENCES ORDERS (order_id)
      ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_oi_item FOREIGN KEY (menu_item_id)
      REFERENCES MENU_ITEM (menu_item_id)
      ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ⑦ 预约（顾客 M—N 桌位 的消解表）
CREATE TABLE RESERVATION (
  reservation_id INT      NOT NULL AUTO_INCREMENT,
  customer_id    INT      NOT NULL,
  table_id       INT      NOT NULL,
  start_time     DATETIME NOT NULL,
  party_size     TINYINT  NOT NULL,
  CONSTRAINT pk_reservation PRIMARY KEY (reservation_id),
  CONSTRAINT chk_party CHECK (party_size > 0),
  CONSTRAINT fk_res_customer FOREIGN KEY (customer_id)
      REFERENCES CUSTOMER (customer_id)
      ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_res_table FOREIGN KEY (table_id)
      REFERENCES DINING_TABLE (table_id)
      ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ⑧ 同一桌位同一时段不许被两个人订到（MySQL 没有区间排他约束，只能自己守）
--    规则：一次预约默认占桌 2 小时，判定式 [start, start+2h) 与已有区间相交即冲突。
DELIMITER //
CREATE TRIGGER trg_reservation_no_overlap
BEFORE INSERT ON RESERVATION
FOR EACH ROW
BEGIN
  DECLARE clash INT DEFAULT 0;

  SELECT COUNT(*) INTO clash
  FROM   RESERVATION r
  WHERE  r.table_id = NEW.table_id
    AND  NEW.start_time < r.start_time + INTERVAL 2 HOUR
    AND  NEW.start_time + INTERVAL 2 HOUR > r.start_time;

  IF clash > 0 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = '该桌位在这段时间已被预约（每桌默认占用 2 小时）';
  END IF;
END//
DELIMITER ;

-- ---------------------------------------------------------------- 样例数据
INSERT INTO CATEGORY (category_id, category_name) VALUES
  (1, '前菜'), (2, '主菜'), (3, '汤羹'), (4, '主食'), (5, '饮品'), (6, '甜点');

INSERT INTO MENU_ITEM (menu_item_id, category_id, item_name, price) VALUES
  (1,  1, '凉拌黄瓜',  12.00),
  (2,  1, '口水鸡',    28.00),
  (3,  1, '蒜泥白肉',  32.00),
  (4,  2, '宫保鸡丁',  48.00),
  (5,  2, '水煮鱼',    88.00),
  (6,  2, '红烧肉',    58.00),
  (7,  2, '干锅花菜',  42.00),
  (8,  3, '番茄蛋汤',  18.00),
  (9,  3, '酸辣汤',    22.00),
  (10, 4, '米饭',       2.00),
  (11, 4, '牛肉面',    32.00),
  (12, 4, '扬州炒饭',  28.00),
  (13, 5, '可乐',       6.00),
  (14, 5, '柠檬水',    12.00),
  (15, 5, '啤酒',      15.00),
  (16, 6, '红豆双皮奶', 16.00),
  (17, 6, '芒果班戟',  22.00),
  (18, 6, '冰淇淋',    10.00);

INSERT INTO DINING_TABLE (table_id, table_no, seat_count) VALUES
  (1,  'T01', 2),
  (2,  'T02', 2),
  (3,  'T03', 4),
  (4,  'T04', 4),
  (5,  'T05', 4),
  (6,  'T06', 6),
  (7,  'T07', 6),
  (8,  'T08', 8),
  (9,  'T09', 2),
  (10, 'T10', 4);

INSERT INTO CUSTOMER (customer_id, name, phone) VALUES
  (1, '王小明', '13800000001'),
  (2, '李静',   '13800000002'),
  (3, '张伟',   '13800000003'),
  (4, '陈晓',   '13800000004'),
  (5, '刘洋',   '13800000005'),
  (6, '赵敏',   '13800000006'),
  (7, '孙浩',   '13800000007'),
  (8, '周雨',   '13800000008');

-- 11 笔订单：T10 从没下过单，用来演示 LEFT JOIN 找差集
INSERT INTO ORDERS (order_id, table_id, order_time, is_paid) VALUES
  (1,  1, '2026-11-20 18:05:00', TRUE),
  (2,  3, '2026-11-20 19:10:00', TRUE),
  (3,  2, '2026-11-20 12:30:00', TRUE),
  (4,  6, '2026-11-21 12:15:00', FALSE),
  (5,  8, '2026-11-21 18:40:00', TRUE),
  (6,  4, '2026-11-21 20:05:00', TRUE),
  (7,  5, '2026-11-22 12:20:00', TRUE),
  (8,  9, '2026-11-22 18:10:00', FALSE),
  (9,  7, '2026-11-22 19:00:00', FALSE),
  (10, 1, '2026-11-22 18:15:00', TRUE),
  (11, 3, '2026-11-22 12:45:00', FALSE);

-- 菜品 9（酸辣汤）和 17（芒果班戟）从没被点过，用来演示 LEFT JOIN 找差集
INSERT INTO ORDER_ITEM (order_id, menu_item_id, quantity, unit_price) VALUES
  (1,  4, 1, 48.00), (1, 10, 2, 2.00), (1, 13, 2, 6.00),
  (2,  5, 1, 88.00), (2,  7, 1, 42.00), (2, 10, 4, 2.00), (2, 14, 2, 12.00),
  (3, 11, 1, 32.00), (3, 13, 1, 6.00),
  (4,  2, 1, 28.00), (4,  6, 1, 58.00), (4, 12, 2, 28.00), (4, 8, 1, 18.00), (4, 10, 6, 2.00),
  (5,  5, 2, 88.00), (5,  3, 1, 32.00), (5,  7, 1, 42.00), (5, 10, 7, 2.00), (5, 15, 3, 15.00),
  (6,  1, 1, 12.00), (6,  6, 1, 58.00), (6, 10, 3, 2.00), (6, 16, 2, 16.00),
  (7,  4, 2, 48.00), (7,  8, 1, 18.00), (7, 10, 4, 2.00), (7, 13, 4, 6.00),
  (8, 12, 1, 28.00), (8, 14, 2, 12.00),
  (9,  5, 1, 88.00), (9,  2, 1, 28.00), (9,  3, 1, 32.00), (9, 10, 6, 2.00), (9, 15, 2, 15.00),
  (10, 11, 2, 32.00), (10, 14, 2, 12.00),
  (11, 6, 1, 58.00), (11, 7, 2, 42.00), (11, 12, 1, 28.00), (11, 10, 4, 2.00), (11, 16, 1, 16.00);

INSERT INTO RESERVATION (reservation_id, customer_id, table_id, start_time, party_size) VALUES
  (1, 1, 1, '2026-11-20 18:00:00', 2),
  (2, 2, 3, '2026-11-20 19:00:00', 4),
  (3, 3, 6, '2026-11-21 12:00:00', 6),
  (4, 4, 8, '2026-11-21 18:30:00', 7),
  (5, 1, 2, '2026-11-22 12:00:00', 2),
  (6, 5, 4, '2026-11-22 18:00:00', 3),
  (7, 6, 9, '2026-11-22 19:30:00', 2),
  (8, 7, 5, '2026-11-23 18:00:00', 4);

-- --------------------------------------------------------------------
-- Q16　建视图 v_OrderSummary：一笔订单一行，金额和时间都算好
CREATE OR REPLACE VIEW v_OrderSummary AS
SELECT o.order_id, t.table_no, o.order_time, o.is_paid,
       COUNT(*)                         AS ItemLines,
       SUM(oi.quantity)                 AS Dishes,
       SUM(oi.quantity * oi.unit_price) AS Amount
FROM   ORDERS o
JOIN   DINING_TABLE t ON o.table_id = t.table_id
JOIN   ORDER_ITEM oi  ON o.order_id = oi.order_id
GROUP  BY o.order_id, t.table_no, o.order_time, o.is_paid;
