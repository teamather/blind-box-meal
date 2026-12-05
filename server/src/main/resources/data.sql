-- ============================================================
-- 演示数据：仅本地演示，上线前必须修改
-- 本文件中的演示账号口令仅用于本地/答辩演示；系统为明文比对，删除后无法登录。
-- 生产环境请改为强口令并改造为加盐哈希，或删除演示账号后重新初始化。
-- ============================================================
USE blind_box_meal;

-- 演示顾客
INSERT INTO `user` (id, username, password, nickname, role) VALUES
(1, 'test', '123456', 'Tester', 'customer');

-- 演示商家账号
INSERT INTO `user` (id, username, password, nickname, role) VALUES
(2, 'shop1', '123456', '川味小厨老板', 'merchant'),
(3, 'shop2', '123456', '轻食沙拉老板', 'merchant');

-- 演示管理员账号（可创建并管理各类角色）
INSERT INTO `user` (id, username, password, nickname, role) VALUES
(4, 'admin', '123456', '系统管理员', 'admin');

-- 商家店铺
INSERT INTO shop (id, user_id, name, address, notice) VALUES
(1, 2, '川味小厨', '美食街 8 号', '今日推荐：麻辣香锅盲盒，辣得过瘾！'),
(2, 3, '轻食沙拉', '健康路 12 号', '低卡轻食，新鲜现做，吃出好身材。');

-- 川味小厨菜品（图片为本地占位图 /uploads/seed/*.svg，可离线展示）
INSERT INTO dish (shop_id, name, price, image, stock, taboo_tags) VALUES
(1, '宫保鸡丁', 18.00, '/uploads/seed/d1.svg', 20, '["辣","花生"]'),
(1, '麻婆豆腐', 14.00, '/uploads/seed/d2.svg', 25, '["辣"]'),
(1, '水煮牛肉', 28.00, '/uploads/seed/d3.svg', 15, '["辣","牛肉"]'),
(1, '鱼香肉丝', 20.00, '/uploads/seed/d4.svg', 18, '["辣"]'),
(1, '回锅肉', 22.00, '/uploads/seed/d5.svg', 12, '["辣","猪肉"]'),
(1, '蒜泥白肉', 19.00, '/uploads/seed/d6.svg', 10, '["蒜","猪肉"]'),
(1, '番茄炒蛋', 12.00, '/uploads/seed/d7.svg', 30, '[]'),
(1, '清炒时蔬', 10.00, '/uploads/seed/d8.svg', 30, '[]'),
(1, '酸辣土豆丝', 12.00, '/uploads/seed/d9.svg', 20, '["辣"]'),
(1, '紫菜蛋花汤', 8.00, '/uploads/seed/d10.svg', 40, '["海鲜"]');

-- 轻食沙拉菜品
INSERT INTO dish (shop_id, name, price, image, stock, taboo_tags) VALUES
(2, '鸡胸牛油果沙拉', 28.00, '/uploads/seed/d11.svg', 15, '[]'),
(2, '金枪鱼藜麦碗', 32.00, '/uploads/seed/d12.svg', 12, '["海鲜"]'),
(2, '牛肉蔬菜卷', 26.00, '/uploads/seed/d13.svg', 14, '["牛肉"]'),
(2, '鲜虾芒果沙拉', 30.00, '/uploads/seed/d14.svg', 10, '["海鲜"]'),
(2, '素三鲜沙拉', 18.00, '/uploads/seed/d15.svg', 20, '[]'),
(2, '全麦鸡胸肉三明治', 22.00, '/uploads/seed/d16.svg', 18, '[]'),
(2, '水果酸奶杯', 16.00, '/uploads/seed/d17.svg', 25, '["生冷"]'),
(2, '冷萃燕麦杯', 15.00, '/uploads/seed/d18.svg', 22, '["生冷"]'),
(2, '香煎三文鱼配西兰花', 35.00, '/uploads/seed/d19.svg', 8, '["海鲜"]'),
(2, '低脂鸡肉意面', 24.00, '/uploads/seed/d20.svg', 16, '[]');

-- 川味小厨盲盒档位
INSERT INTO box_tier (shop_id, title, price, dish_count, description) VALUES
(1, '9.9 元单菜盲盒', 9.90, 1, '一道随机热菜，解决选择困难'),
(1, '19.9 元双菜盲盒', 19.90, 2, '两道菜搭配，吃饱又吃好'),
(1, '29.9 元三菜盲盒', 29.90, 3, '三道菜超值组合，聚餐也够用');

-- 轻食沙拉盲盒档位
INSERT INTO box_tier (shop_id, title, price, dish_count, description) VALUES
(2, '9.9 元轻食盲盒', 9.90, 1, '一份随机轻食，健康无负担'),
(2, '19.9 元活力双拼', 19.90, 2, '两份轻食组合，营养均衡'),
(2, '29.9 元减脂全餐', 29.90, 3, '三份轻食组合，低卡高饱腹');
