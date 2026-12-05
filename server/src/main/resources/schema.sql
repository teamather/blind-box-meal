CREATE DATABASE IF NOT EXISTS blind_box_meal DEFAULT CHARSET utf8mb4 COLLATE utf8mb4_general_ci;
USE blind_box_meal;

-- 用户表：role 区分 customer / merchant / admin
CREATE TABLE IF NOT EXISTS `user` (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  username VARCHAR(50) UNIQUE NOT NULL,
  password VARCHAR(100) NOT NULL,               -- 课设可明文，注明生产环境应加盐哈希
  nickname VARCHAR(50) DEFAULT '',
  role VARCHAR(20) NOT NULL DEFAULT 'customer', -- customer 顾客 / merchant 商家 / admin 管理员
  status TINYINT NOT NULL DEFAULT 1,            -- 1 正常 0 禁用（禁用后无法登录）
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_role_status (role, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 商家店铺表：与商家账号一对一
CREATE TABLE IF NOT EXISTS shop (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  user_id BIGINT UNIQUE NOT NULL,
  name VARCHAR(100) NOT NULL,
  address VARCHAR(200) DEFAULT '',
  notice VARCHAR(500) DEFAULT '',               -- 店铺公告
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES `user`(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 菜品表
CREATE TABLE IF NOT EXISTS dish (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  shop_id BIGINT NOT NULL,
  name VARCHAR(100) NOT NULL,
  price DECIMAL(10,2) NOT NULL,                 -- 单点参考价（仅展示用）
  image VARCHAR(500) DEFAULT '',                -- 图片 URL
  stock INT NOT NULL DEFAULT 0,                 -- 剩余可做份数
  taboo_tags VARCHAR(500) DEFAULT '[]',         -- JSON 数组字符串，如 ["辣","花生"]
  on_sale TINYINT NOT NULL DEFAULT 1,           -- 1 上架 0 下架
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (shop_id) REFERENCES shop(id),
  INDEX idx_shop_sale (shop_id, on_sale)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 盲盒价位档表
CREATE TABLE IF NOT EXISTS box_tier (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  shop_id BIGINT NOT NULL,
  title VARCHAR(100) NOT NULL,                  -- 如「9.9 元单菜盲盒」
  price DECIMAL(10,2) NOT NULL,
  dish_count INT NOT NULL DEFAULT 1,            -- 每盒菜品道数
  description VARCHAR(500) DEFAULT '',
  enabled TINYINT NOT NULL DEFAULT 1,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (shop_id) REFERENCES shop(id),
  INDEX idx_shop_enabled (shop_id, enabled)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 订单表
-- 状态机：pending(待支付) -> to_accept(待接单) -> preparing(备餐中/盲盒未开)
--         -> revealed(已出餐/盲盒已开) -> done(已完成)
--         preparing -> cancel_pending(顾客申请取消,商家5分钟内响应) -> cancelled / 回 preparing
--         pending / to_accept -> cancelled(直接取消/拒单/超时)
CREATE TABLE IF NOT EXISTS orders (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  order_no VARCHAR(40) UNIQUE NOT NULL,         -- 订单号：时间戳+随机数
  user_id BIGINT NOT NULL,
  shop_id BIGINT NOT NULL,
  tier_id BIGINT NOT NULL,
  tier_dish_count INT NOT NULL DEFAULT 1,      -- 下单时的每盒道数快照，避免商家改档位影响已有订单
  taboos VARCHAR(500) DEFAULT '[]',             -- JSON 数组字符串：用户勾选的忌口
  total_price DECIMAL(10,2) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'pending',
  dishes TEXT,                                  -- JSON：支付时生成的出餐菜品快照 [{id,name,image}]
  pickup_code VARCHAR(6) DEFAULT '',            -- 6 位数字取餐码，支付时生成
  has_reviewed TINYINT NOT NULL DEFAULT 0,
  -- 取消/退款相关
  cancel_side VARCHAR(20) DEFAULT '',           -- 取消发起方 customer/merchant/system/admin
  liability VARCHAR(20) DEFAULT '',             -- 责任判定 customer/merchant/system/quality
  refund_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,  -- 实际退款金额
  compensation DECIMAL(10,2) NOT NULL DEFAULT 0.00,   -- 补偿（如商家原因赔付5元券，仅记录）
  cancel_reason VARCHAR(255) DEFAULT '',
  cancel_request_at DATETIME NULL,              -- 顾客申请取消时间（备餐中，5分钟超时自动同意）
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  paid_at DATETIME NULL,
  cancelled_at DATETIME NULL,
  revealed_at DATETIME NULL,
  done_at DATETIME NULL,
  FOREIGN KEY (user_id) REFERENCES `user`(id),
  FOREIGN KEY (shop_id) REFERENCES shop(id),
  FOREIGN KEY (tier_id) REFERENCES box_tier(id),
  INDEX idx_pickup (shop_id, pickup_code),
  INDEX idx_status (status),
  INDEX idx_user_created (user_id, created_at),
  INDEX idx_shop_created (shop_id, created_at),
  INDEX idx_shop_paid (shop_id, paid_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 评价表
CREATE TABLE IF NOT EXISTS review (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  order_id BIGINT UNIQUE NOT NULL,
  user_id BIGINT NOT NULL,
  shop_id BIGINT NOT NULL,
  rating INT NOT NULL,                          -- 1~5
  content VARCHAR(1000) DEFAULT '',
  images VARCHAR(1500) DEFAULT '[]',            -- JSON 数组字符串
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (order_id) REFERENCES orders(id),
  FOREIGN KEY (user_id) REFERENCES `user`(id),
  FOREIGN KEY (shop_id) REFERENCES shop(id),
  INDEX idx_shop_created (shop_id, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- token 表（简单鉴权）
CREATE TABLE IF NOT EXISTS token (
  token VARCHAR(64) PRIMARY KEY,
  user_id BIGINT NOT NULL,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (user_id) REFERENCES `user`(id),
  INDEX idx_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 售后申诉表（盲盒已开后不可取消，仅可申请售后；管理员审批）
CREATE TABLE IF NOT EXISTS after_sale (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  order_id BIGINT UNIQUE NOT NULL,
  user_id BIGINT NOT NULL,
  shop_id BIGINT NOT NULL,
  reason VARCHAR(255) DEFAULT '',               -- 售后类型（质量问题/其他）
  description VARCHAR(500) DEFAULT '',
  status VARCHAR(20) NOT NULL DEFAULT 'pending', -- pending/approved/rejected
  refund_amount DECIMAL(10,2) NOT NULL DEFAULT 0.00,
  note VARCHAR(500) DEFAULT '',                 -- 管理员处理备注
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
  handled_at DATETIME NULL,
  handler_id BIGINT NULL,
  FOREIGN KEY (order_id) REFERENCES orders(id),
  FOREIGN KEY (user_id) REFERENCES `user`(id),
  FOREIGN KEY (shop_id) REFERENCES shop(id),
  INDEX idx_status_created (status, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 管理员操作日志（强制取消/售后处理等）
CREATE TABLE IF NOT EXISTS admin_log (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  admin_id BIGINT NOT NULL,
  username VARCHAR(50) DEFAULT '',
  action VARCHAR(50) NOT NULL,                  -- FORCE_CANCEL/AFTER_SALE_APPROVE/AFTER_SALE_REJECT
  order_id BIGINT NULL,
  detail VARCHAR(500) DEFAULT '',
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
