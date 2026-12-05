-- ============================================================
-- 由 scripts/gen_bulk_sql.py 生成：8 店 x 30 菜扩充数据（可重复执行）
-- 前置：先导入 schema.sql 与 data.sql
-- 演示数据：仅本地演示，上线前必须修改
-- 本文件中的商家演示账号口令仅用于本地/答辩演示；系统为明文比对，删除后无法登录。
-- ============================================================
SET NAMES utf8mb4;
USE blind_box_meal;

-- 新增商家账号（shop3~shop8）
INSERT IGNORE INTO `user` (id, username, password, nickname, role, status) VALUES
(11, 'shop3', '123456', '茶餐厅老板', 'merchant', 1),
(12, 'shop4', '123456', '湘菜馆老板', 'merchant', 1),
(13, 'shop5', '123456', '饺子馆老板', 'merchant', 1),
(14, 'shop6', '123456', '烧烤摊老板', 'merchant', 1),
(15, 'shop7', '123456', '早餐店老板', 'merchant', 1),
(16, 'shop8', '123456', '咖啡店老板', 'merchant', 1);

-- 新增店铺
INSERT IGNORE INTO shop (id, user_id, name, address, notice) VALUES
(11, 11, '旺角茶餐厅', '南京路 100 号', '港味十足，即叫即做，奶茶免费续杯。'),
(12, 12, '湘江人家', '麓山南路 22 号', '现点现炒，无辣不湘，米饭免费加。'),
(13, 13, '老街饺子馆', '北一条 33 号', '手工现包，皮薄馅大，饺子汤免费喝。'),
(14, 14, '老李烧烤', '夜市街 5 号', '炭火现烤，营业到凌晨三点。'),
(15, 15, '晨光包子铺', '学府路 2 号', '每天四点开工，现包现炸，卖完收摊。'),
(16, 16, '半山咖啡', '文创园 7 号', '自烘豆每日现磨，烘焙品下午三点出炉。');

-- 新增盲盒档位
INSERT IGNORE INTO box_tier (id, shop_id, title, price, dish_count, description, enabled) VALUES
(101, 11, '19.9 元一人食盲盒', 19.9, 1, '一份随机港式主食或点心', 1),
(102, 11, '29.9 元双人下午茶', 29.9, 2, '两道搭配，正餐下午茶都合适', 1),
(103, 11, '39.9 元烧味三拼盲盒', 39.9, 3, '三道港味组合，一次吃到招牌', 1),
(104, 12, '19.9 元下饭盲盒', 19.9, 1, '一道随机湘味小炒，配饭刚好', 1),
(105, 12, '35.9 元双荤盲盒', 35.9, 2, '两道现炒硬菜，香辣过瘾', 1),
(106, 12, '49.9 元三人聚餐盒', 49.9, 3, '三菜组合，含随机招牌大菜', 1),
(107, 13, '12.9 元单份盲盒', 12.9, 1, '一份随机主食，热乎管饱', 1),
(108, 13, '19.9 元双拼盲盒', 19.9, 2, '主食加小菜，一人食不将就', 1),
(109, 13, '29.9 元三人分享盒', 29.9, 3, '三样随机搭配，饺子面点都有', 1),
(110, 14, '19.9 元解馋盲盒', 19.9, 1, '一份随机烤串，先解个馋', 1),
(111, 14, '39.9 元撸串盲盒', 39.9, 2, '两份随机组合，肉串配素菜', 1),
(112, 14, '59.9 元夜宵豪华盒', 59.9, 3, '三道夜宵硬菜，海鲜随机出', 1),
(113, 15, '6.9 元早餐盲盒', 6.9, 1, '一份随机早点，热乎开启早晨', 1),
(114, 15, '9.9 元吃饱组合', 9.9, 2, '两样搭配，干稀都有', 1),
(115, 15, '13.9 元丰盛三件套', 13.9, 3, '三份随机早点，够一个人撑到中午', 1),
(116, 16, '12.9 元饮品盲盒', 12.9, 1, '一杯随机咖啡或饮品', 1),
(117, 16, '19.9 元下午茶组合', 19.9, 2, '一杯饮品加一份点心', 1),
(118, 16, '29.9 元犒劳三件套', 29.9, 3, '三份随机组合，咖啡烘焙全都要', 1);

-- 新增菜品（含已有两家的第 11~30 道）
INSERT IGNORE INTO dish (id, shop_id, name, price, image, stock, taboo_tags, on_sale) VALUES
(101, 1, '口水鸡', 22.0, '/uploads/dishes/chuanwei-chou-kou-ji-mouth-watering-chicken.jpg', 12, '["辣", "蒜", "花生", "香菜"]', 1),
(102, 1, '夫妻肺片', 28.0, '/uploads/dishes/chuanwei-fuqi-feipian-husband-and-wife-lung-slices.jpg', 12, '["辣", "牛肉", "葱"]', 1),
(103, 1, '辣子鸡', 26.0, '/uploads/dishes/chuanwei-chongqing-spicy-chicken.jpg', 14, '["辣"]', 1),
(104, 1, '毛血旺', 32.0, '/uploads/dishes/chuanwei-mao-xue-wang-spicy-hotpot.jpg', 10, '["辣"]', 1),
(105, 1, '水煮肉片', 22.0, '/uploads/dishes/chuanwei-shui-zhu-rou-pian-boiled-pork.jpg', 14, '["辣", "猪肉"]', 1),
(106, 1, '酸菜鱼', 42.0, '/uploads/dishes/chuanwei-suan-cai-yu-fish-in-pickled-vegetables.jpg', 10, '["辣", "海鲜"]', 1),
(107, 1, '鱼香茄子', 16.0, '/uploads/dishes/chuanwei-yu-xiang-eggplant.jpg', 22, '["辣"]', 1),
(108, 1, '干煸四季豆', 16.0, '/uploads/dishes/chuanwei-gan-bian-four-season-beans.jpg', 24, '["辣"]', 1),
(109, 1, '干锅花菜', 22.0, '/uploads/dishes/chuanwei-gan-guo-cauliflower-dry-pot.jpg', 18, '["辣"]', 1),
(110, 1, '蚂蚁上树', 16.0, '/uploads/dishes/chuanwei-ants-climbing-over-trees-vermicelli.jpg', 22, '["辣"]', 1),
(111, 1, '川味凉面', 10.0, '/uploads/dishes/chuanwei-sichuan-cold-noodles.jpg', 25, '["辣", "花生", "生冷"]', 1),
(112, 1, '担担面', 14.0, '/uploads/dishes/chuanwei-dan-dan-noodles.jpg', 22, '["辣", "花生"]', 1),
(113, 1, '甜皮鸭', 32.0, '/uploads/dishes/chuanwei-tian-pi-ya-leshan-sweet-duck.jpg', 10, '[]', 1),
(114, 1, '灯影牛肉丝', 28.0, '/uploads/dishes/chuanwei-deng-ying-niu-rou-thin-beef-shreds.jpg', 12, '["辣", "牛肉"]', 1),
(115, 1, '红糖糍粑', 12.0, '/uploads/dishes/chuanwei-hong-tang-ci-ba-brown-sugar-glutinous-rice-cake.jpg', 28, '[]', 1),
(116, 1, '冰粉', 8.0, '/uploads/dishes/chuanwei-bing-fen-ice-jelly-dessert.jpg', 30, '["生冷"]', 1),
(117, 1, '麻辣香锅', 45.0, '/uploads/dishes/chuanwei-ma-la-xiang-guo-spicy-dry-pot.jpg', 10, '["辣"]', 1),
(118, 1, '泡椒牛蛙', 36.0, '/uploads/dishes/chuanwei-pao-jiao-niu-wa-bullfrog-in-pickled-chili.jpg', 8, '["辣"]', 1),
(119, 1, '烧椒皮蛋', 14.0, '/uploads/dishes/chuanwei-shao-jiao-pi-dan-century-egg-with-roasted-chili.jpg', 20, '["辣"]', 1),
(120, 1, '拍黄瓜', 9.0, '/uploads/dishes/chuanwei-pai-huang-gua-smashed-cucumber-salad.jpg', 30, '["蒜", "生冷"]', 1),
(121, 2, '藜麦鸡肉能量碗', 32.0, '/uploads/dishes/lightfood-quinoa-chicken-power-bowl.jpg', 12, '[]', 1),
(122, 2, '烟熏三文鱼牛油果卷', 34.0, '/uploads/dishes/lightfood-smoked-salmon-avocado-roll.jpg', 8, '["海鲜", "生冷"]', 1),
(123, 2, '虾仁牛油果沙拉', 34.0, '/uploads/dishes/lightfood-prawn-avocado-salad.jpg', 8, '["海鲜"]', 1),
(124, 2, '全麦金枪鱼三明治', 24.0, '/uploads/dishes/lightfood-tuna-sandwich.jpg', 14, '["海鲜"]', 1),
(125, 2, '牛油果鸡蛋三明治', 22.0, '', 16, '[]', 1),
(126, 2, '马苏里拉番茄沙拉', 26.0, '/uploads/dishes/lightfood-caprese-salad.jpg', 14, '["生冷"]', 1),
(127, 2, '香煎鸡胸配芦笋', 30.0, '/uploads/dishes/lightfood-grilled-chicken-breast-with-asparagus.jpg', 12, '[]', 1),
(128, 2, '番茄肉酱意面', 26.0, '/uploads/dishes/lightfood-spaghetti-bolognese.jpg', 14, '["猪肉", "蒜"]', 1),
(129, 2, '奶油蘑菇意面', 24.0, '/uploads/dishes/lightfood-mushroom-cream-pasta.jpg', 14, '["蒜"]', 1),
(130, 2, '日式荞麦冷面', 24.0, '/uploads/dishes/lightfood-zaru-soba-cold-buckwheat-noodles.jpg', 14, '["生冷", "葱"]', 1),
(131, 2, '泰式青木瓜沙拉', 22.0, '/uploads/dishes/lightfood-som-tam-green-papaya-salad.jpg', 12, '["辣", "花生", "生冷", "海鲜"]', 1),
(132, 2, '羽衣甘蓝奶昔', 20.0, '/uploads/dishes/lightfood-green-smoothie-kale.jpg', 18, '["生冷"]', 1),
(133, 2, '蓝莓酸奶碗', 18.0, '/uploads/dishes/lightfood-blueberry-yogurt-bowl.jpg', 20, '["生冷"]', 1),
(134, 2, '奇亚籽布丁', 18.0, '/uploads/dishes/lightfood-chia-seed-pudding.jpg', 18, '["生冷"]', 1),
(135, 2, '南瓜浓汤', 16.0, '/uploads/dishes/lightfood-pumpkin-soup.jpg', 20, '[]', 1),
(136, 2, '时蔬豆腐春卷', 20.0, '/uploads/dishes/lightfood-fresh-spring-roll-with-tofu.jpg', 18, '["香菜", "生冷"]', 1),
(137, 2, '奥尔良烤鸡腿', 24.0, '/uploads/dishes/lightfood-orleans-grilled-chicken-leg.jpg', 12, '[]', 1),
(138, 2, '鸡肉蔬菜卷饼', 24.0, '/uploads/dishes/lightfood-chicken-tortilla-wrap.jpg', 14, '[]', 1),
(139, 2, '芒果西米露', 16.0, '/uploads/dishes/lightfood-mango-sago-dessert.jpg', 22, '["生冷"]', 1),
(140, 2, '鲜榨橙汁', 15.0, '/uploads/dishes/lightfood-fresh-squeezed-orange-juice.jpg', 30, '[]', 1),
(141, 11, '干炒牛河', 42.0, '/uploads/dishes/chaChaanTeng-beef-chow-fun.jpg', 12, '["牛肉"]', 1),
(142, 11, '滑蛋叉烧饭', 38.0, '/uploads/dishes/chaChaanTeng-char-siu-scrambled-egg-rice.jpg', 14, '["猪肉"]', 1),
(143, 11, '蜜汁叉烧', 45.0, '/uploads/dishes/chaChaanTeng-char-siu.jpg', 10, '["猪肉"]', 1),
(144, 11, '烧鸭饭', 42.0, '/uploads/dishes/chaChaanTeng-roast-duck-rice.jpg', 12, '[]', 1),
(145, 11, '脆皮烧肉', 48.0, '/uploads/dishes/chaChaanTeng-siu-yuk-crispy-pork-belly.jpg', 8, '["猪肉"]', 1),
(146, 11, '例牌烧鹅', 55.0, '/uploads/dishes/chaChaanTeng-roast-goose-siu-mei.jpg', 8, '[]', 1),
(147, 11, '白切鸡', 45.0, '/uploads/dishes/chaChaanTeng-white-cut-chicken.jpg', 10, '["蒜"]', 1),
(148, 11, '豉油鸡饭', 38.0, '/uploads/dishes/chaChaanTeng-soy-sauce-chicken-rice.jpg', 12, '[]', 1),
(149, 11, '海南鸡饭', 36.0, '/uploads/dishes/chaChaanTeng-hainanese-chicken-rice.jpg', 14, '["蒜"]', 1),
(150, 11, '虾饺皇', 24.0, '/uploads/dishes/chaChaanTeng-har-gow-shrimp-dumpling.jpg', 16, '["海鲜"]', 1),
(151, 11, '干蒸烧卖', 20.0, '/uploads/dishes/chaChaanTeng-siu-mai-pork-dumpling.jpg', 18, '["猪肉"]', 1),
(152, 11, '豉汁蒸凤爪', 26.0, '/uploads/dishes/chaChaanTeng-steamed-chicken-feet-with-black-bean-sauce.jpg', 15, '["蒜"]', 1),
(153, 11, '酥皮蛋挞', 12.0, '/uploads/dishes/chaChaanTeng-portuguese-egg-tart.jpg', 30, '[]', 1),
(154, 11, '奶黄流沙包', 16.0, '/uploads/dishes/chaChaanTeng-custard-lava-bun.jpg', 22, '[]', 1),
(155, 11, '叉烧包', 16.0, '/uploads/dishes/chaChaanTeng-char-siu-bao.jpg', 22, '["猪肉"]', 1),
(156, 11, '斋肠粉', 16.0, '/uploads/dishes/chaChaanTeng-cheung-fun-plain-rice-noodle-roll.jpg', 20, '[]', 1),
(157, 11, '鲜虾肠粉', 24.0, '/uploads/dishes/chaChaanTeng-shrimp-cheung-fun-rice-noodle-roll.jpg', 15, '["海鲜"]', 1),
(158, 11, '菠萝油', 14.0, '/uploads/dishes/chaChaanTeng-pineapple-bun-with-butter.jpg', 26, '[]', 1),
(159, 11, '西多士', 20.0, '/uploads/dishes/chaChaanTeng-hong-kong-style-french-toast.jpg', 20, '["花生"]', 1),
(160, 11, '猪扒包', 26.0, '/uploads/dishes/chaChaanTeng-pork-chop-bun.jpg', 16, '["猪肉"]', 1),
(161, 11, '冻柠茶', 12.0, '/uploads/dishes/chaChaanTeng-iced-lemon-tea-hong-kong-style.jpg', 35, '["生冷"]', 1),
(162, 11, '丝袜奶茶', 18.0, '/uploads/dishes/chaChaanTeng-silk-stocking-milk-tea.jpg', 30, '[]', 1),
(163, 11, '港式鸳鸯', 18.0, '/uploads/dishes/chaChaanTeng-yuenyeung-coffee-milk-tea.jpg', 24, '[]', 1),
(164, 11, '杨枝甘露', 26.0, '/uploads/dishes/chaChaanTeng-mango-pomelo-sago.jpg', 15, '["生冷"]', 1),
(165, 11, '红豆冰', 16.0, '/uploads/dishes/chaChaanTeng-red-bean-ice-dessert.jpg', 20, '["生冷"]', 1),
(166, 11, '艇仔粥', 22.0, '/uploads/dishes/chaChaanTeng-toi-zai-jau-boat-congee.jpg', 15, '["海鲜", "花生", "香菜", "葱"]', 1),
(167, 11, '皮蛋瘦肉粥', 20.0, '/uploads/dishes/chaChaanTeng-century-egg-pork-congee.jpg', 20, '["猪肉"]', 1),
(168, 11, '鲜虾云吞面', 30.0, '/uploads/dishes/chaChaanTeng-shrimp-wonton-noodle-soup.jpg', 14, '["海鲜", "葱"]', 1),
(169, 11, '咖喱鱼蛋', 18.0, '/uploads/dishes/chaChaanTeng-curry-fish-balls.jpg', 25, '["海鲜"]', 1),
(170, 11, '避风塘炒蟹', 88.0, '/uploads/dishes/chaChaanTeng-typhoon-shelter-crab.jpg', 6, '["海鲜", "蒜", "辣"]', 1),
(171, 12, '辣椒炒肉', 42.0, '/uploads/dishes/xiangcai-chilli-stir-fried-pork-hunan.jpg', 12, '["辣", "猪肉"]', 1),
(172, 12, '小炒黄牛肉', 52.0, '/uploads/dishes/xiangcai-stir-fried-beef-with-chilli.jpg', 10, '["辣", "牛肉"]', 1),
(173, 12, '剁椒鱼头', 68.0, '/uploads/dishes/xiangcai-chopped-chilli-fish-head.jpg', 6, '["辣", "海鲜"]', 1),
(174, 12, '蒜苗炒腊肉', 46.0, '/uploads/dishes/xiangcai-stir-fried-cured-pork-with-garlic-sprouts.jpg', 8, '["辣", "猪肉", "蒜"]', 1),
(175, 12, '毛氏红烧肉', 44.0, '/uploads/dishes/xiangcai-braised-pork-belly-hunan-style.jpg', 10, '["辣"]', 1),
(176, 12, '腊味合蒸', 48.0, '/uploads/dishes/xiangcai-la-wei-he-zheng-steamed-cured-meats.jpg', 8, '["猪肉"]', 1),
(177, 12, '湘西外婆菜', 28.0, '/uploads/dishes/xiangcai-xiangxi-grandma-preserved-vegetables.jpg', 20, '["辣"]', 1),
(178, 12, '擂辣椒皮蛋', 22.0, '/uploads/dishes/xiangcai-lei-la-jiao-pi-dan-mashed-chilli-century-egg.jpg', 15, '["辣"]', 1),
(179, 12, '长沙臭豆腐', 16.0, '/uploads/dishes/xiangcai-changsha-stinky-tofu.jpg', 25, '["辣"]', 1),
(180, 12, '紫苏煮鱼', 38.0, '/uploads/dishes/xiangcai-zisu-zhu-yu-fish-in-perilla-broth.jpg', 10, '["辣", "海鲜"]', 1),
(181, 12, '小炒藕尖', 26.0, '/uploads/dishes/xiangcai-stir-fried-lotus-root-tips.jpg', 18, '["辣"]', 1),
(182, 12, '酸萝卜牛百叶', 34.0, '/uploads/dishes/xiangcai-pickled-radish-with-beef-tripe.jpg', 10, '["辣", "牛肉"]', 1),
(183, 12, '干锅鹿茸菇', 38.0, '/uploads/dishes/xiangcai-gan-guo-lurong-gu-dry-pot-mushroom.jpg', 12, '["辣"]', 1),
(184, 12, '东安鸡', 46.0, '/uploads/dishes/xiangcai-dong-an-chicken.jpg', 10, '["辣"]', 1),
(185, 12, '口味虾', 88.0, '/uploads/dishes/xiangcai-hunan-spicy-crayfish.jpg', 6, '["辣", "海鲜", "蒜", "香菜"]', 1),
(186, 12, '糖油粑粑', 12.0, '/uploads/dishes/xiangcai-tang-you-ba-ba-hunan-sticky-rice-cake.jpg', 28, '[]', 1),
(187, 12, '猪油拌粉', 12.0, '/uploads/dishes/xiangcai-zhu-you-ban-fen-rice-noodles-with-lard.jpg', 28, '["辣"]', 1),
(188, 12, '擂钵茄子', 20.0, '/uploads/dishes/xiangcai-mashed-aubergine-with-chilli.jpg', 20, '["辣", "蒜"]', 1),
(189, 12, '筒子骨煨藕汤', 40.0, '/uploads/dishes/xiangcai-pork-bone-lotus-root-soup.jpg', 10, '[]', 1),
(190, 12, '香菜拌牛肉', 36.0, '/uploads/dishes/xiangcai-xiang-cai-ban-niu-rou-coriander-beef-salad.jpg', 10, '["香菜", "牛肉", "辣"]', 1),
(191, 12, '韭菜炒鸡蛋', 22.0, '/uploads/dishes/xiangcai-stir-fried-chives-with-egg.jpg', 22, '[]', 1),
(192, 12, '攸县香干', 26.0, '', 20, '["辣"]', 1),
(193, 12, '农家一碗香', 32.0, '/uploads/dishes/xiangcai-nong-jia-yi-wan-xiang-hunan-farm-stir-fry.jpg', 15, '["辣"]', 1),
(194, 12, '永州血粑鸭', 48.0, '/uploads/dishes/xiangcai-yongzhou-xue-pa-ya-duck-with-blood-rice-cake.jpg', 8, '["辣"]', 1),
(195, 12, '香辣鸡爪', 28.0, '/uploads/dishes/xiangcai-spicy-braised-chicken-feet.jpg', 20, '["辣"]', 1),
(196, 12, '酸菜炒粉皮', 22.0, '/uploads/dishes/xiangcai-pickled-vegetables-stir-fried-with-noodle-sheets.jpg', 20, '["辣"]', 1),
(197, 12, '醋炒鸡蛋', 20.0, '/uploads/dishes/xiangcai-stir-fried-egg-with-vinegar.jpg', 20, '[]', 1),
(198, 12, '湖南米豆腐', 18.0, '/uploads/dishes/xiangcai-hunan-rice-tofu.jpg', 22, '["辣"]', 1),
(199, 12, '紫苏煎黄瓜', 22.0, '/uploads/dishes/xiangcai-pan-fried-cucumber-with-perilla.jpg', 20, '["辣"]', 1),
(200, 12, '豆豉辣椒蒸排骨', 42.0, '/uploads/dishes/xiangcai-steamed-pork-ribs-with-black-bean-and-chilli.jpg', 10, '["辣", "猪肉"]', 1),
(201, 13, '猪肉白菜水饺', 22.0, '/uploads/dishes/jiaozi-pork-and-cabbage-dumplings.jpg', 20, '["猪肉", "葱"]', 1),
(202, 13, '三鲜水饺', 26.0, '/uploads/dishes/jiaozi-san-xian-shuiguo-mixed-dumplings.jpg', 16, '["海鲜", "猪肉"]', 1),
(203, 13, '韭菜鸡蛋水饺', 20.0, '/uploads/dishes/jiaozi-chive-and-egg-dumplings.jpg', 22, '[]', 1),
(204, 13, '洋葱牛肉水饺', 26.0, '/uploads/dishes/jiaozi-beef-and-onion-dumplings.jpg', 14, '["牛肉"]', 1),
(205, 13, '荠菜猪肉水饺', 24.0, '/uploads/dishes/jiaozi-ji-cai-pork-dumplings-shepherd-purse.jpg', 16, '["猪肉"]', 1),
(206, 13, '酸菜猪肉水饺', 22.0, '/uploads/dishes/jiaozi-pickled-cabbage-pork-dumplings.jpg', 16, '["猪肉"]', 1),
(207, 13, '酸汤水饺', 24.0, '/uploads/dishes/jiaozi-suan-tang-shui-jiao-dumplings-in-sour-soup.jpg', 18, '["辣"]', 1),
(208, 13, '香菇素水饺', 20.0, '/uploads/dishes/jiaozi-mushroom-vegetarian-dumplings.jpg', 20, '[]', 1),
(209, 13, '羊肉水饺', 28.0, '/uploads/dishes/jiaozi-mutton-dumplings.jpg', 12, '["葱"]', 1),
(210, 13, '韭菜猪肉锅贴', 18.0, '/uploads/dishes/jiaozi-pan-fried-pork-and-chive-dumplings.jpg', 20, '["猪肉"]', 1),
(211, 13, '鲜虾锅贴', 22.0, '/uploads/dishes/jiaozi-pan-fried-shrimp-dumplings.jpg', 15, '["海鲜"]', 1),
(212, 13, '虾仁蒸饺', 20.0, '/uploads/dishes/jiaozi-steamed-shrimp-dumplings.jpg', 16, '["海鲜"]', 1),
(213, 13, '兰州牛肉面', 28.0, '/uploads/dishes/jiaozi-lanzhou-beef-noodle-soup.jpg', 15, '["牛肉", "蒜"]', 1),
(214, 13, '西红柿鸡蛋面', 16.0, '/uploads/dishes/jiaozi-tomato-egg-noodle-soup.jpg', 25, '[]', 1),
(215, 13, '炸酱面', 20.0, '/uploads/dishes/jiaozi-zhajiangmian-noodles-with-bean-paste.jpg', 18, '["猪肉", "葱"]', 1),
(216, 13, '葱油拌面', 16.0, '/uploads/dishes/jiaozi-scallion-oil-noodles.jpg', 22, '["葱"]', 1),
(217, 13, '雪菜肉丝面', 18.0, '/uploads/dishes/jiaozi-xue-cai-rou-si-noodle-soup.jpg', 20, '["猪肉"]', 1),
(218, 13, '香菇鸡丝面', 18.0, '/uploads/dishes/jiaozi-mushroom-shredded-chicken-noodles.jpg', 20, '[]', 1),
(219, 13, '热干面', 16.0, '/uploads/dishes/jiaozi-wuhan-hot-dry-noodles.jpg', 20, '["葱"]', 1),
(220, 13, '番茄鸡蛋刀削面', 20.0, '', 18, '[]', 1),
(221, 13, '鲜肉小馄饨', 16.0, '/uploads/dishes/jiaozi-pork-wonton-soup.jpg', 20, '["猪肉", "葱", "香菜"]', 1),
(222, 13, '老鸭粉丝汤', 26.0, '/uploads/dishes/jiaozi-duck-vermicelli-soup.jpg', 14, '["葱"]', 1),
(223, 13, '小米南瓜粥', 10.0, '/uploads/dishes/jiaozi-millet-pumpkin-porridge.jpg', 30, '[]', 1),
(224, 13, '八宝粥', 10.0, '/uploads/dishes/jiaozi-ba-bao-zhou-eight-treasure-congee.jpg', 28, '[]', 1),
(225, 13, '凉拌木耳', 14.0, '/uploads/dishes/jiaozi-liang-ban-mu-er-cold-wood-ear-salad.jpg', 24, '["蒜", "葱", "生冷"]', 1),
(226, 13, '老醋花生', 14.0, '/uploads/dishes/jiaozi-lao-cu-hua-sheng-peanuts-in-black-vinegar.jpg', 26, '["花生", "葱"]', 1),
(227, 13, '酸辣汤', 14.0, '/uploads/dishes/jiaozi-hot-and-sour-soup.jpg', 22, '["辣", "猪肉"]', 1),
(228, 13, '京酱肉丝', 28.0, '/uploads/dishes/jiaozi-jing-jiang-rou-si-shredded-pork-in-bean-sauce.jpg', 12, '["猪肉", "葱"]', 1),
(229, 13, '韭菜盒子', 14.0, '/uploads/dishes/jiaozi-chive-pockets-flatbread.jpg', 22, '[]', 1),
(230, 13, '糖醋排骨', 32.0, '/uploads/dishes/jiaozi-sweet-and-sour-pork-ribs.jpg', 10, '["猪肉"]', 1),
(231, 14, '羊肉串（5 串）', 30.0, '/uploads/dishes/shaokao-lamb-skewers.jpg', 12, '["辣", "葱"]', 1),
(232, 14, '孜然牛肉串（5 串）', 32.0, '/uploads/dishes/shaokao-cumin-beef-skewers.jpg', 12, '["牛肉", "辣"]', 1),
(233, 14, '蜜汁鸡翅中', 24.0, '/uploads/dishes/shaokao-honey-grilled-chicken-wings.jpg', 15, '[]', 1),
(234, 14, '烤五花肉', 28.0, '/uploads/dishes/shaokao-grilled-pork-belly-skewers.jpg', 14, '["猪肉", "辣"]', 1),
(235, 14, '蒜蓉烤生蚝', 36.0, '/uploads/dishes/shaokao-grilled-oysters-with-garlic.jpg', 8, '["海鲜", "蒜", "葱"]', 1),
(236, 14, '烤鱿鱼须', 30.0, '/uploads/dishes/shaokao-grilled-squid-tentacles.jpg', 10, '["海鲜", "辣"]', 1),
(237, 14, '炭烤大虾', 32.0, '/uploads/dishes/shaokao-charcoal-grilled-prawns.jpg', 10, '["海鲜"]', 1),
(238, 14, '蒜蓉烤扇贝', 30.0, '/uploads/dishes/shaokao-grilled-scallops-with-garlic-vermicelli.jpg', 8, '["海鲜", "蒜"]', 1),
(239, 14, '蒜蓉烤茄子', 18.0, '/uploads/dishes/shaokao-grilled-eggplant-with-garlic.jpg', 20, '["蒜", "葱", "辣"]', 1),
(240, 14, '烤韭菜', 14.0, '/uploads/dishes/shaokao-grilled-chives.jpg', 22, '["蒜", "辣"]', 1),
(241, 14, '锡纸金针菇', 16.0, '/uploads/dishes/shaokao-foil-grilled-enoki-mushroom-with-garlic.jpg', 24, '["蒜", "辣"]', 1),
(242, 14, '烤土豆片', 12.0, '/uploads/dishes/shaokao-grilled-potato-slices.jpg', 28, '["辣"]', 1),
(243, 14, '烤玉米', 12.0, '/uploads/dishes/shaokao-grilled-corn-on-the-cob.jpg', 25, '[]', 1),
(244, 14, '烤馒头片', 10.0, '/uploads/dishes/shaokao-grilled-steamed-bread-slices.jpg', 26, '[]', 1),
(245, 14, '掌中宝', 22.0, '/uploads/dishes/shaokao-zhang-zhong-bao-grilled-chicken-cartilage.jpg', 15, '["辣"]', 1),
(246, 14, '万州烤鱼', 68.0, '/uploads/dishes/shaokao-wanzhou-grilled-fish.jpg', 6, '["辣", "花生", "葱", "香菜", "海鲜"]', 1),
(247, 14, '十三香小龙虾', 58.0, '/uploads/dishes/shaokao-spicy-crayfish-shisanxiang.jpg', 8, '["辣", "蒜", "海鲜"]', 1),
(248, 14, '盐水毛豆', 12.0, '/uploads/dishes/shaokao-salted-boiled-edamame.jpg', 30, '[]', 1),
(249, 14, '烤猪蹄', 42.0, '/uploads/dishes/shaokao-grilled-pig-trotter.jpg', 8, '["辣", "猪肉"]', 1),
(250, 14, '烤面筋', 10.0, '/uploads/dishes/shaokao-grilled-wheat-gluten-skewers.jpg', 30, '["辣"]', 1),
(251, 14, '烤牛舌', 30.0, '/uploads/dishes/shaokao-grilled-beef-tongue.jpg', 12, '["牛肉", "辣"]', 1),
(252, 14, '炒螺蛳', 32.0, '/uploads/dishes/shaokao-stir-fried-river-snails.jpg', 10, '["辣", "海鲜", "蒜"]', 1),
(253, 14, '锡纸花甲粉', 28.0, '/uploads/dishes/shaokao-foil-vermicelli-with-clams.jpg', 12, '["海鲜", "蒜", "辣"]', 1),
(254, 14, '烤馕', 10.0, '/uploads/dishes/shaokao-xinjiang-grilled-naan-bread.jpg', 28, '[]', 1),
(255, 14, '蛋炒饭', 14.0, '/uploads/dishes/shaokao-egg-fried-rice.jpg', 26, '["葱"]', 1),
(256, 14, '炒方便面', 16.0, '/uploads/dishes/shaokao-stir-fried-instant-noodles.jpg', 22, '["葱"]', 1),
(257, 14, '凉拌海带丝', 12.0, '/uploads/dishes/shaokao-cold-kelp-noodle-salad.jpg', 25, '["辣", "蒜", "生冷"]', 1),
(258, 14, '烤热狗肠', 10.0, '', 26, '["猪肉"]', 1),
(259, 14, '酸梅汤', 8.0, '/uploads/dishes/shaokao-suan-mei-tang-sour-plum-drink.jpg', 30, '["生冷"]', 1),
(260, 14, '烤鸡心', 18.0, '/uploads/dishes/shaokao-grilled-chicken-heart-skewers.jpg', 15, '["辣"]', 1),
(261, 15, '鲜肉大包', 3.0, '/uploads/dishes/zaocan-steamed-pork-bun.jpg', 30, '["猪肉", "葱"]', 1),
(262, 15, '香菇菜包', 2.5, '/uploads/dishes/zaocan-steamed-vegetable-bun-with-mushroom.jpg', 35, '[]', 1),
(263, 15, '豆沙包', 2.5, '/uploads/dishes/zaocan-steamed-red-bean-paste-bun.jpg', 32, '[]', 1),
(264, 15, '奶黄包', 2.5, '/uploads/dishes/zaocan-steamed-custard-bun.jpg', 30, '[]', 1),
(265, 15, '梅干菜肉包', 3.5, '/uploads/dishes/zaocan-mei-gan-cai-rou-bao-pork-bun-with-dried-mustard-.jpg', 28, '["猪肉"]', 1),
(266, 15, '小笼包', 6.0, '/uploads/dishes/zaocan-xiaolongbao-soup-dumplings.jpg', 26, '["猪肉"]', 1),
(267, 15, '蟹粉小笼', 10.0, '/uploads/dishes/zaocan-crab-roe-xiaolongbao.jpg', 16, '["海鲜"]', 1),
(268, 15, '玉米蒸饺', 5.0, '/uploads/dishes/zaocan-corn-shui-jiao-steamed-dumplings.jpg', 28, '[]', 1),
(269, 15, '韭菜鸡蛋蒸饺', 5.0, '/uploads/dishes/zaocan-steamed-chive-and-egg-dumplings.jpg', 26, '[]', 1),
(270, 15, '甜豆浆', 2.5, '/uploads/dishes/zaocan-sweet-soy-milk.jpg', 40, '[]', 1),
(271, 15, '咸豆浆', 3.0, '/uploads/dishes/zaocan-salty-soy-milk-shanghai-style.jpg', 35, '["葱", "香菜"]', 1),
(272, 15, '油条', 2.5, '/uploads/dishes/zaocan-youtiao-fried-dough-stick.jpg', 38, '[]', 1),
(273, 15, '麻团', 2.5, '/uploads/dishes/zaocan-sesame-ball-fried-glutinous-rice.jpg', 35, '[]', 1),
(274, 15, '茶叶蛋', 2.0, '/uploads/dishes/zaocan-tea-egg.jpg', 40, '[]', 1),
(275, 15, '豆腐脑', 3.5, '/uploads/dishes/zaocan-douhua-nao-tofu-pudding.jpg', 32, '["葱"]', 1),
(276, 15, '小米粥', 3.0, '/uploads/dishes/zaocan-millet-porridge.jpg', 38, '[]', 1),
(277, 15, '南瓜粥', 3.5, '/uploads/dishes/zaocan-pumpkin-porridge.jpg', 35, '[]', 1),
(278, 15, '青菜粥', 3.0, '/uploads/dishes/zaocan-vegetable-rice-porridge.jpg', 35, '[]', 1),
(279, 15, '胡辣汤', 6.0, '/uploads/dishes/zaocan-hulatang-spicy-soup.jpg', 28, '["辣"]', 1),
(280, 15, '虾皮馄饨', 6.0, '/uploads/dishes/zaocan-dried-shrimp-wonton.jpg', 25, '["海鲜", "葱"]', 1),
(281, 15, '煎饼果子', 8.0, '/uploads/dishes/zaocan-jianbing-guozi.jpg', 24, '["葱"]', 1),
(282, 15, '鸡蛋灌饼', 7.0, '/uploads/dishes/zaocan-ji-dan-guan-bing-egg-filled-pancake.jpg', 24, '["葱"]', 1),
(283, 15, '手抓饼', 6.5, '/uploads/dishes/zaocan-shou-zhua-bing-scallion-pancake.jpg', 26, '["葱"]', 1),
(284, 15, '肉夹馍', 9.0, '/uploads/dishes/zaocan-roujiamo.jpg', 22, '["猪肉", "香菜", "葱"]', 1),
(285, 15, '梅干菜烧饼', 4.0, '/uploads/dishes/zaocan-shaobing-flatbread-with-preserved-vegetables.jpg', 30, '["猪肉"]', 1),
(286, 15, '粢饭团', 6.0, '/uploads/dishes/zaocan-ci-fan-tuan-sticky-rice-roll.jpg', 26, '[]', 1),
(287, 15, '荷叶糯米鸡', 6.5, '/uploads/dishes/zaocan-sticky-rice-chicken-in-lotus-leaf.jpg', 24, '["猪肉"]', 1),
(288, 15, '葱花鸡蛋饼', 5.0, '/uploads/dishes/zaocan-scallion-egg-pancake.jpg', 28, '["葱"]', 1),
(289, 15, '牛奶燕麦粥', 4.0, '/uploads/dishes/zaocan-milk-oat-porridge.jpg', 30, '[]', 1),
(290, 15, '白煮蛋', 1.5, '/uploads/dishes/zaocan-boiled-egg.jpg', 40, '[]', 1),
(291, 16, '美式咖啡', 15.0, '/uploads/dishes/coffee-americano.jpg', 35, '[]', 1),
(292, 16, '冰美式', 17.0, '/uploads/dishes/coffee-iced-americano.jpg', 30, '["生冷"]', 1),
(293, 16, '拿铁咖啡', 20.0, '/uploads/dishes/coffee-caffe-latte.jpg', 30, '[]', 1),
(294, 16, '澳白咖啡', 24.0, '/uploads/dishes/coffee-flat-white.jpg', 20, '[]', 1),
(295, 16, '卡布奇诺', 22.0, '/uploads/dishes/coffee-cappuccino.jpg', 22, '[]', 1),
(296, 16, '摩卡咖啡', 24.0, '/uploads/dishes/coffee-caffe-mocha.jpg', 18, '[]', 1),
(297, 16, '生椰拿铁', 22.0, '/uploads/dishes/coffee-coconut-latte.jpg', 25, '[]', 1),
(298, 16, '燕麦拿铁', 24.0, '/uploads/dishes/coffee-oat-latte.jpg', 20, '[]', 1),
(299, 16, '冷萃咖啡', 28.0, '/uploads/dishes/coffee-cold-brew-coffee.jpg', 15, '["生冷"]', 1),
(300, 16, '手冲单品咖啡', 32.0, '/uploads/dishes/coffee-pour-over-coffee.jpg', 12, '[]', 1),
(301, 16, '焦糖玛奇朵', 26.0, '/uploads/dishes/coffee-caramel-macchiato.jpg', 18, '[]', 1),
(302, 16, '抹茶拿铁', 22.0, '/uploads/dishes/coffee-matcha-latte.jpg', 20, '[]', 1),
(303, 16, '热巧克力', 18.0, '/uploads/dishes/coffee-hot-chocolate.jpg', 24, '[]', 1),
(304, 16, '芒果冰沙', 20.0, '/uploads/dishes/coffee-mango-smoothie.jpg', 18, '["生冷"]', 1),
(305, 16, '黄油可颂', 16.0, '/uploads/dishes/coffee-butter-croissant.jpg', 20, '[]', 1),
(306, 16, '杏仁可颂', 20.0, '/uploads/dishes/coffee-almond-croissant.jpg', 15, '[]', 1),
(307, 16, '肉桂卷', 20.0, '', 18, '[]', 1),
(308, 16, '牛肉芝士贝果', 22.0, '/uploads/dishes/coffee-beef-and-cheese-bagel.jpg', 14, '["牛肉"]', 1),
(309, 16, '烟熏三文鱼贝果', 28.0, '/uploads/dishes/coffee-smoked-salmon-bagel.jpg', 12, '["海鲜"]', 1),
(310, 16, '火腿芝士三明治', 24.0, '/uploads/dishes/coffee-ham-and-cheese-sandwich.jpg', 15, '["猪肉"]', 1),
(311, 16, '香蕉核桃蛋糕', 16.0, '/uploads/dishes/coffee-banana-walnut-cake.jpg', 20, '[]', 1),
(312, 16, '提拉米苏', 28.0, '/uploads/dishes/coffee-tiramisu.jpg', 12, '[]', 1),
(313, 16, '巴斯克芝士蛋糕', 30.0, '/uploads/dishes/coffee-basque-cheesecake.jpg', 12, '[]', 1),
(314, 16, '黑森林蛋糕', 26.0, '', 12, '[]', 1),
(315, 16, '布朗尼', 18.0, '/uploads/dishes/coffee-chocolate-brownie.jpg', 20, '[]', 1),
(316, 16, '英式司康', 14.0, '/uploads/dishes/coffee-scone.jpg', 24, '[]', 1),
(317, 16, '蓝莓玛芬', 15.0, '/uploads/dishes/coffee-blueberry-muffin.jpg', 22, '[]', 1),
(318, 16, '奶油泡芙', 16.0, '/uploads/dishes/coffee-cream-puff.jpg', 20, '[]', 1),
(319, 16, '芒果慕斯蛋糕', 26.0, '', 12, '["生冷"]', 1),
(320, 16, '柠檬塔', 22.0, '/uploads/dishes/coffee-lemon-tart.jpg', 14, '[]', 1);

-- 图片回填（清单存在时才生成，可重复执行；图片后补时重跑本文件即可）
UPDATE dish SET image = '/uploads/dishes/chuanwei-kung-pao-chicken.jpg' WHERE shop_id = 1 AND name = '宫保鸡丁';
UPDATE dish SET image = '/uploads/dishes/chuanwei-mapo-tofu.jpg' WHERE shop_id = 1 AND name = '麻婆豆腐';
UPDATE dish SET image = '/uploads/dishes/chuanwei-sichuan-boiled-beef.jpg' WHERE shop_id = 1 AND name = '水煮牛肉';
UPDATE dish SET image = '/uploads/dishes/chuanwei-yu-xiang-shredded-pork.jpg' WHERE shop_id = 1 AND name = '鱼香肉丝';
UPDATE dish SET image = '/uploads/dishes/chuanwei-twice-cooked-pork.jpg' WHERE shop_id = 1 AND name = '回锅肉';
UPDATE dish SET image = '/uploads/dishes/chuanwei-boiled-pork-slices-in-garlic-sauce.jpg' WHERE shop_id = 1 AND name = '蒜泥白肉';
UPDATE dish SET image = '/uploads/dishes/chuanwei-stir-fried-tomato-and-egg.jpg' WHERE shop_id = 1 AND name = '番茄炒蛋';
UPDATE dish SET image = '/uploads/dishes/chuanwei-stir-fried-green-vegetables.jpg' WHERE shop_id = 1 AND name = '清炒时蔬';
UPDATE dish SET image = '/uploads/dishes/chuanwei-hot-and-sour-shredded-potato.jpg' WHERE shop_id = 1 AND name = '酸辣土豆丝';
UPDATE dish SET image = '/uploads/dishes/chuanwei-seaweed-egg-drop-soup.jpg' WHERE shop_id = 1 AND name = '紫菜蛋花汤';
UPDATE dish SET image = '/uploads/dishes/chuanwei-chou-kou-ji-mouth-watering-chicken.jpg' WHERE shop_id = 1 AND name = '口水鸡';
UPDATE dish SET image = '/uploads/dishes/chuanwei-fuqi-feipian-husband-and-wife-lung-slices.jpg' WHERE shop_id = 1 AND name = '夫妻肺片';
UPDATE dish SET image = '/uploads/dishes/chuanwei-chongqing-spicy-chicken.jpg' WHERE shop_id = 1 AND name = '辣子鸡';
UPDATE dish SET image = '/uploads/dishes/chuanwei-mao-xue-wang-spicy-hotpot.jpg' WHERE shop_id = 1 AND name = '毛血旺';
UPDATE dish SET image = '/uploads/dishes/chuanwei-shui-zhu-rou-pian-boiled-pork.jpg' WHERE shop_id = 1 AND name = '水煮肉片';
UPDATE dish SET image = '/uploads/dishes/chuanwei-suan-cai-yu-fish-in-pickled-vegetables.jpg' WHERE shop_id = 1 AND name = '酸菜鱼';
UPDATE dish SET image = '/uploads/dishes/chuanwei-yu-xiang-eggplant.jpg' WHERE shop_id = 1 AND name = '鱼香茄子';
UPDATE dish SET image = '/uploads/dishes/chuanwei-gan-bian-four-season-beans.jpg' WHERE shop_id = 1 AND name = '干煸四季豆';
UPDATE dish SET image = '/uploads/dishes/chuanwei-gan-guo-cauliflower-dry-pot.jpg' WHERE shop_id = 1 AND name = '干锅花菜';
UPDATE dish SET image = '/uploads/dishes/chuanwei-ants-climbing-over-trees-vermicelli.jpg' WHERE shop_id = 1 AND name = '蚂蚁上树';
UPDATE dish SET image = '/uploads/dishes/chuanwei-sichuan-cold-noodles.jpg' WHERE shop_id = 1 AND name = '川味凉面';
UPDATE dish SET image = '/uploads/dishes/chuanwei-dan-dan-noodles.jpg' WHERE shop_id = 1 AND name = '担担面';
UPDATE dish SET image = '/uploads/dishes/chuanwei-tian-pi-ya-leshan-sweet-duck.jpg' WHERE shop_id = 1 AND name = '甜皮鸭';
UPDATE dish SET image = '/uploads/dishes/chuanwei-deng-ying-niu-rou-thin-beef-shreds.jpg' WHERE shop_id = 1 AND name = '灯影牛肉丝';
UPDATE dish SET image = '/uploads/dishes/chuanwei-hong-tang-ci-ba-brown-sugar-glutinous-rice-cake.jpg' WHERE shop_id = 1 AND name = '红糖糍粑';
UPDATE dish SET image = '/uploads/dishes/chuanwei-bing-fen-ice-jelly-dessert.jpg' WHERE shop_id = 1 AND name = '冰粉';
UPDATE dish SET image = '/uploads/dishes/chuanwei-ma-la-xiang-guo-spicy-dry-pot.jpg' WHERE shop_id = 1 AND name = '麻辣香锅';
UPDATE dish SET image = '/uploads/dishes/chuanwei-pao-jiao-niu-wa-bullfrog-in-pickled-chili.jpg' WHERE shop_id = 1 AND name = '泡椒牛蛙';
UPDATE dish SET image = '/uploads/dishes/chuanwei-shao-jiao-pi-dan-century-egg-with-roasted-chili.jpg' WHERE shop_id = 1 AND name = '烧椒皮蛋';
UPDATE dish SET image = '/uploads/dishes/chuanwei-pai-huang-gua-smashed-cucumber-salad.jpg' WHERE shop_id = 1 AND name = '拍黄瓜';
UPDATE dish SET image = '/uploads/dishes/lightfood-grilled-chicken-avocado-salad.jpg' WHERE shop_id = 2 AND name = '鸡胸牛油果沙拉';
UPDATE dish SET image = '/uploads/dishes/lightfood-tuna-quinoa-bowl.jpg' WHERE shop_id = 2 AND name = '金枪鱼藜麦碗';
UPDATE dish SET image = '/uploads/dishes/lightfood-beef-vegetable-wrap.jpg' WHERE shop_id = 2 AND name = '牛肉蔬菜卷';
UPDATE dish SET image = '/uploads/dishes/lightfood-prawn-mango-salad.jpg' WHERE shop_id = 2 AND name = '鲜虾芒果沙拉';
UPDATE dish SET image = '/uploads/dishes/lightfood-mixed-vegetable-salad.jpg' WHERE shop_id = 2 AND name = '素三鲜沙拉';
UPDATE dish SET image = '/uploads/dishes/lightfood-whole-wheat-chicken-sandwich.jpg' WHERE shop_id = 2 AND name = '全麦鸡胸肉三明治';
UPDATE dish SET image = '/uploads/dishes/lightfood-fruit-yogurt-cup.jpg' WHERE shop_id = 2 AND name = '水果酸奶杯';
UPDATE dish SET image = '/uploads/dishes/lightfood-overnight-oats-cup.jpg' WHERE shop_id = 2 AND name = '冷萃燕麦杯';
UPDATE dish SET image = '/uploads/dishes/lightfood-pan-fried-salmon-with-broccoli.jpg' WHERE shop_id = 2 AND name = '香煎三文鱼配西兰花';
UPDATE dish SET image = '/uploads/dishes/lightfood-quinoa-chicken-power-bowl.jpg' WHERE shop_id = 2 AND name = '藜麦鸡肉能量碗';
UPDATE dish SET image = '/uploads/dishes/lightfood-smoked-salmon-avocado-roll.jpg' WHERE shop_id = 2 AND name = '烟熏三文鱼牛油果卷';
UPDATE dish SET image = '/uploads/dishes/lightfood-prawn-avocado-salad.jpg' WHERE shop_id = 2 AND name = '虾仁牛油果沙拉';
UPDATE dish SET image = '/uploads/dishes/lightfood-tuna-sandwich.jpg' WHERE shop_id = 2 AND name = '全麦金枪鱼三明治';
UPDATE dish SET image = '/uploads/dishes/lightfood-caprese-salad.jpg' WHERE shop_id = 2 AND name = '马苏里拉番茄沙拉';
UPDATE dish SET image = '/uploads/dishes/lightfood-grilled-chicken-breast-with-asparagus.jpg' WHERE shop_id = 2 AND name = '香煎鸡胸配芦笋';
UPDATE dish SET image = '/uploads/dishes/lightfood-spaghetti-bolognese.jpg' WHERE shop_id = 2 AND name = '番茄肉酱意面';
UPDATE dish SET image = '/uploads/dishes/lightfood-mushroom-cream-pasta.jpg' WHERE shop_id = 2 AND name = '奶油蘑菇意面';
UPDATE dish SET image = '/uploads/dishes/lightfood-zaru-soba-cold-buckwheat-noodles.jpg' WHERE shop_id = 2 AND name = '日式荞麦冷面';
UPDATE dish SET image = '/uploads/dishes/lightfood-som-tam-green-papaya-salad.jpg' WHERE shop_id = 2 AND name = '泰式青木瓜沙拉';
UPDATE dish SET image = '/uploads/dishes/lightfood-green-smoothie-kale.jpg' WHERE shop_id = 2 AND name = '羽衣甘蓝奶昔';
UPDATE dish SET image = '/uploads/dishes/lightfood-blueberry-yogurt-bowl.jpg' WHERE shop_id = 2 AND name = '蓝莓酸奶碗';
UPDATE dish SET image = '/uploads/dishes/lightfood-chia-seed-pudding.jpg' WHERE shop_id = 2 AND name = '奇亚籽布丁';
UPDATE dish SET image = '/uploads/dishes/lightfood-pumpkin-soup.jpg' WHERE shop_id = 2 AND name = '南瓜浓汤';
UPDATE dish SET image = '/uploads/dishes/lightfood-fresh-spring-roll-with-tofu.jpg' WHERE shop_id = 2 AND name = '时蔬豆腐春卷';
UPDATE dish SET image = '/uploads/dishes/lightfood-orleans-grilled-chicken-leg.jpg' WHERE shop_id = 2 AND name = '奥尔良烤鸡腿';
UPDATE dish SET image = '/uploads/dishes/lightfood-chicken-tortilla-wrap.jpg' WHERE shop_id = 2 AND name = '鸡肉蔬菜卷饼';
UPDATE dish SET image = '/uploads/dishes/lightfood-mango-sago-dessert.jpg' WHERE shop_id = 2 AND name = '芒果西米露';
UPDATE dish SET image = '/uploads/dishes/lightfood-fresh-squeezed-orange-juice.jpg' WHERE shop_id = 2 AND name = '鲜榨橙汁';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-beef-chow-fun.jpg' WHERE shop_id = 11 AND name = '干炒牛河';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-char-siu-scrambled-egg-rice.jpg' WHERE shop_id = 11 AND name = '滑蛋叉烧饭';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-char-siu.jpg' WHERE shop_id = 11 AND name = '蜜汁叉烧';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-roast-duck-rice.jpg' WHERE shop_id = 11 AND name = '烧鸭饭';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-siu-yuk-crispy-pork-belly.jpg' WHERE shop_id = 11 AND name = '脆皮烧肉';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-roast-goose-siu-mei.jpg' WHERE shop_id = 11 AND name = '例牌烧鹅';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-white-cut-chicken.jpg' WHERE shop_id = 11 AND name = '白切鸡';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-soy-sauce-chicken-rice.jpg' WHERE shop_id = 11 AND name = '豉油鸡饭';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-hainanese-chicken-rice.jpg' WHERE shop_id = 11 AND name = '海南鸡饭';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-har-gow-shrimp-dumpling.jpg' WHERE shop_id = 11 AND name = '虾饺皇';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-siu-mai-pork-dumpling.jpg' WHERE shop_id = 11 AND name = '干蒸烧卖';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-steamed-chicken-feet-with-black-bean-sauce.jpg' WHERE shop_id = 11 AND name = '豉汁蒸凤爪';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-portuguese-egg-tart.jpg' WHERE shop_id = 11 AND name = '酥皮蛋挞';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-custard-lava-bun.jpg' WHERE shop_id = 11 AND name = '奶黄流沙包';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-char-siu-bao.jpg' WHERE shop_id = 11 AND name = '叉烧包';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-cheung-fun-plain-rice-noodle-roll.jpg' WHERE shop_id = 11 AND name = '斋肠粉';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-shrimp-cheung-fun-rice-noodle-roll.jpg' WHERE shop_id = 11 AND name = '鲜虾肠粉';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-pineapple-bun-with-butter.jpg' WHERE shop_id = 11 AND name = '菠萝油';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-hong-kong-style-french-toast.jpg' WHERE shop_id = 11 AND name = '西多士';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-pork-chop-bun.jpg' WHERE shop_id = 11 AND name = '猪扒包';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-iced-lemon-tea-hong-kong-style.jpg' WHERE shop_id = 11 AND name = '冻柠茶';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-silk-stocking-milk-tea.jpg' WHERE shop_id = 11 AND name = '丝袜奶茶';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-yuenyeung-coffee-milk-tea.jpg' WHERE shop_id = 11 AND name = '港式鸳鸯';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-mango-pomelo-sago.jpg' WHERE shop_id = 11 AND name = '杨枝甘露';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-red-bean-ice-dessert.jpg' WHERE shop_id = 11 AND name = '红豆冰';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-toi-zai-jau-boat-congee.jpg' WHERE shop_id = 11 AND name = '艇仔粥';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-century-egg-pork-congee.jpg' WHERE shop_id = 11 AND name = '皮蛋瘦肉粥';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-shrimp-wonton-noodle-soup.jpg' WHERE shop_id = 11 AND name = '鲜虾云吞面';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-curry-fish-balls.jpg' WHERE shop_id = 11 AND name = '咖喱鱼蛋';
UPDATE dish SET image = '/uploads/dishes/chaChaanTeng-typhoon-shelter-crab.jpg' WHERE shop_id = 11 AND name = '避风塘炒蟹';
UPDATE dish SET image = '/uploads/dishes/xiangcai-chilli-stir-fried-pork-hunan.jpg' WHERE shop_id = 12 AND name = '辣椒炒肉';
UPDATE dish SET image = '/uploads/dishes/xiangcai-stir-fried-beef-with-chilli.jpg' WHERE shop_id = 12 AND name = '小炒黄牛肉';
UPDATE dish SET image = '/uploads/dishes/xiangcai-chopped-chilli-fish-head.jpg' WHERE shop_id = 12 AND name = '剁椒鱼头';
UPDATE dish SET image = '/uploads/dishes/xiangcai-stir-fried-cured-pork-with-garlic-sprouts.jpg' WHERE shop_id = 12 AND name = '蒜苗炒腊肉';
UPDATE dish SET image = '/uploads/dishes/xiangcai-braised-pork-belly-hunan-style.jpg' WHERE shop_id = 12 AND name = '毛氏红烧肉';
UPDATE dish SET image = '/uploads/dishes/xiangcai-la-wei-he-zheng-steamed-cured-meats.jpg' WHERE shop_id = 12 AND name = '腊味合蒸';
UPDATE dish SET image = '/uploads/dishes/xiangcai-xiangxi-grandma-preserved-vegetables.jpg' WHERE shop_id = 12 AND name = '湘西外婆菜';
UPDATE dish SET image = '/uploads/dishes/xiangcai-lei-la-jiao-pi-dan-mashed-chilli-century-egg.jpg' WHERE shop_id = 12 AND name = '擂辣椒皮蛋';
UPDATE dish SET image = '/uploads/dishes/xiangcai-changsha-stinky-tofu.jpg' WHERE shop_id = 12 AND name = '长沙臭豆腐';
UPDATE dish SET image = '/uploads/dishes/xiangcai-zisu-zhu-yu-fish-in-perilla-broth.jpg' WHERE shop_id = 12 AND name = '紫苏煮鱼';
UPDATE dish SET image = '/uploads/dishes/xiangcai-stir-fried-lotus-root-tips.jpg' WHERE shop_id = 12 AND name = '小炒藕尖';
UPDATE dish SET image = '/uploads/dishes/xiangcai-pickled-radish-with-beef-tripe.jpg' WHERE shop_id = 12 AND name = '酸萝卜牛百叶';
UPDATE dish SET image = '/uploads/dishes/xiangcai-gan-guo-lurong-gu-dry-pot-mushroom.jpg' WHERE shop_id = 12 AND name = '干锅鹿茸菇';
UPDATE dish SET image = '/uploads/dishes/xiangcai-dong-an-chicken.jpg' WHERE shop_id = 12 AND name = '东安鸡';
UPDATE dish SET image = '/uploads/dishes/xiangcai-hunan-spicy-crayfish.jpg' WHERE shop_id = 12 AND name = '口味虾';
UPDATE dish SET image = '/uploads/dishes/xiangcai-tang-you-ba-ba-hunan-sticky-rice-cake.jpg' WHERE shop_id = 12 AND name = '糖油粑粑';
UPDATE dish SET image = '/uploads/dishes/xiangcai-zhu-you-ban-fen-rice-noodles-with-lard.jpg' WHERE shop_id = 12 AND name = '猪油拌粉';
UPDATE dish SET image = '/uploads/dishes/xiangcai-mashed-aubergine-with-chilli.jpg' WHERE shop_id = 12 AND name = '擂钵茄子';
UPDATE dish SET image = '/uploads/dishes/xiangcai-pork-bone-lotus-root-soup.jpg' WHERE shop_id = 12 AND name = '筒子骨煨藕汤';
UPDATE dish SET image = '/uploads/dishes/xiangcai-xiang-cai-ban-niu-rou-coriander-beef-salad.jpg' WHERE shop_id = 12 AND name = '香菜拌牛肉';
UPDATE dish SET image = '/uploads/dishes/xiangcai-stir-fried-chives-with-egg.jpg' WHERE shop_id = 12 AND name = '韭菜炒鸡蛋';
UPDATE dish SET image = '/uploads/dishes/xiangcai-nong-jia-yi-wan-xiang-hunan-farm-stir-fry.jpg' WHERE shop_id = 12 AND name = '农家一碗香';
UPDATE dish SET image = '/uploads/dishes/xiangcai-yongzhou-xue-pa-ya-duck-with-blood-rice-cake.jpg' WHERE shop_id = 12 AND name = '永州血粑鸭';
UPDATE dish SET image = '/uploads/dishes/xiangcai-spicy-braised-chicken-feet.jpg' WHERE shop_id = 12 AND name = '香辣鸡爪';
UPDATE dish SET image = '/uploads/dishes/xiangcai-pickled-vegetables-stir-fried-with-noodle-sheets.jpg' WHERE shop_id = 12 AND name = '酸菜炒粉皮';
UPDATE dish SET image = '/uploads/dishes/xiangcai-stir-fried-egg-with-vinegar.jpg' WHERE shop_id = 12 AND name = '醋炒鸡蛋';
UPDATE dish SET image = '/uploads/dishes/xiangcai-hunan-rice-tofu.jpg' WHERE shop_id = 12 AND name = '湖南米豆腐';
UPDATE dish SET image = '/uploads/dishes/xiangcai-pan-fried-cucumber-with-perilla.jpg' WHERE shop_id = 12 AND name = '紫苏煎黄瓜';
UPDATE dish SET image = '/uploads/dishes/xiangcai-steamed-pork-ribs-with-black-bean-and-chilli.jpg' WHERE shop_id = 12 AND name = '豆豉辣椒蒸排骨';
UPDATE dish SET image = '/uploads/dishes/jiaozi-pork-and-cabbage-dumplings.jpg' WHERE shop_id = 13 AND name = '猪肉白菜水饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-san-xian-shuiguo-mixed-dumplings.jpg' WHERE shop_id = 13 AND name = '三鲜水饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-chive-and-egg-dumplings.jpg' WHERE shop_id = 13 AND name = '韭菜鸡蛋水饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-beef-and-onion-dumplings.jpg' WHERE shop_id = 13 AND name = '洋葱牛肉水饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-ji-cai-pork-dumplings-shepherd-purse.jpg' WHERE shop_id = 13 AND name = '荠菜猪肉水饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-pickled-cabbage-pork-dumplings.jpg' WHERE shop_id = 13 AND name = '酸菜猪肉水饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-suan-tang-shui-jiao-dumplings-in-sour-soup.jpg' WHERE shop_id = 13 AND name = '酸汤水饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-mushroom-vegetarian-dumplings.jpg' WHERE shop_id = 13 AND name = '香菇素水饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-mutton-dumplings.jpg' WHERE shop_id = 13 AND name = '羊肉水饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-pan-fried-pork-and-chive-dumplings.jpg' WHERE shop_id = 13 AND name = '韭菜猪肉锅贴';
UPDATE dish SET image = '/uploads/dishes/jiaozi-pan-fried-shrimp-dumplings.jpg' WHERE shop_id = 13 AND name = '鲜虾锅贴';
UPDATE dish SET image = '/uploads/dishes/jiaozi-steamed-shrimp-dumplings.jpg' WHERE shop_id = 13 AND name = '虾仁蒸饺';
UPDATE dish SET image = '/uploads/dishes/jiaozi-lanzhou-beef-noodle-soup.jpg' WHERE shop_id = 13 AND name = '兰州牛肉面';
UPDATE dish SET image = '/uploads/dishes/jiaozi-tomato-egg-noodle-soup.jpg' WHERE shop_id = 13 AND name = '西红柿鸡蛋面';
UPDATE dish SET image = '/uploads/dishes/jiaozi-zhajiangmian-noodles-with-bean-paste.jpg' WHERE shop_id = 13 AND name = '炸酱面';
UPDATE dish SET image = '/uploads/dishes/jiaozi-scallion-oil-noodles.jpg' WHERE shop_id = 13 AND name = '葱油拌面';
UPDATE dish SET image = '/uploads/dishes/jiaozi-xue-cai-rou-si-noodle-soup.jpg' WHERE shop_id = 13 AND name = '雪菜肉丝面';
UPDATE dish SET image = '/uploads/dishes/jiaozi-mushroom-shredded-chicken-noodles.jpg' WHERE shop_id = 13 AND name = '香菇鸡丝面';
UPDATE dish SET image = '/uploads/dishes/jiaozi-wuhan-hot-dry-noodles.jpg' WHERE shop_id = 13 AND name = '热干面';
UPDATE dish SET image = '/uploads/dishes/jiaozi-pork-wonton-soup.jpg' WHERE shop_id = 13 AND name = '鲜肉小馄饨';
UPDATE dish SET image = '/uploads/dishes/jiaozi-duck-vermicelli-soup.jpg' WHERE shop_id = 13 AND name = '老鸭粉丝汤';
UPDATE dish SET image = '/uploads/dishes/jiaozi-millet-pumpkin-porridge.jpg' WHERE shop_id = 13 AND name = '小米南瓜粥';
UPDATE dish SET image = '/uploads/dishes/jiaozi-ba-bao-zhou-eight-treasure-congee.jpg' WHERE shop_id = 13 AND name = '八宝粥';
UPDATE dish SET image = '/uploads/dishes/jiaozi-liang-ban-mu-er-cold-wood-ear-salad.jpg' WHERE shop_id = 13 AND name = '凉拌木耳';
UPDATE dish SET image = '/uploads/dishes/jiaozi-lao-cu-hua-sheng-peanuts-in-black-vinegar.jpg' WHERE shop_id = 13 AND name = '老醋花生';
UPDATE dish SET image = '/uploads/dishes/jiaozi-hot-and-sour-soup.jpg' WHERE shop_id = 13 AND name = '酸辣汤';
UPDATE dish SET image = '/uploads/dishes/jiaozi-jing-jiang-rou-si-shredded-pork-in-bean-sauce.jpg' WHERE shop_id = 13 AND name = '京酱肉丝';
UPDATE dish SET image = '/uploads/dishes/jiaozi-chive-pockets-flatbread.jpg' WHERE shop_id = 13 AND name = '韭菜盒子';
UPDATE dish SET image = '/uploads/dishes/jiaozi-sweet-and-sour-pork-ribs.jpg' WHERE shop_id = 13 AND name = '糖醋排骨';
UPDATE dish SET image = '/uploads/dishes/shaokao-lamb-skewers.jpg' WHERE shop_id = 14 AND name = '羊肉串（5 串）';
UPDATE dish SET image = '/uploads/dishes/shaokao-cumin-beef-skewers.jpg' WHERE shop_id = 14 AND name = '孜然牛肉串（5 串）';
UPDATE dish SET image = '/uploads/dishes/shaokao-honey-grilled-chicken-wings.jpg' WHERE shop_id = 14 AND name = '蜜汁鸡翅中';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-pork-belly-skewers.jpg' WHERE shop_id = 14 AND name = '烤五花肉';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-oysters-with-garlic.jpg' WHERE shop_id = 14 AND name = '蒜蓉烤生蚝';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-squid-tentacles.jpg' WHERE shop_id = 14 AND name = '烤鱿鱼须';
UPDATE dish SET image = '/uploads/dishes/shaokao-charcoal-grilled-prawns.jpg' WHERE shop_id = 14 AND name = '炭烤大虾';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-scallops-with-garlic-vermicelli.jpg' WHERE shop_id = 14 AND name = '蒜蓉烤扇贝';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-eggplant-with-garlic.jpg' WHERE shop_id = 14 AND name = '蒜蓉烤茄子';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-chives.jpg' WHERE shop_id = 14 AND name = '烤韭菜';
UPDATE dish SET image = '/uploads/dishes/shaokao-foil-grilled-enoki-mushroom-with-garlic.jpg' WHERE shop_id = 14 AND name = '锡纸金针菇';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-potato-slices.jpg' WHERE shop_id = 14 AND name = '烤土豆片';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-corn-on-the-cob.jpg' WHERE shop_id = 14 AND name = '烤玉米';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-steamed-bread-slices.jpg' WHERE shop_id = 14 AND name = '烤馒头片';
UPDATE dish SET image = '/uploads/dishes/shaokao-zhang-zhong-bao-grilled-chicken-cartilage.jpg' WHERE shop_id = 14 AND name = '掌中宝';
UPDATE dish SET image = '/uploads/dishes/shaokao-wanzhou-grilled-fish.jpg' WHERE shop_id = 14 AND name = '万州烤鱼';
UPDATE dish SET image = '/uploads/dishes/shaokao-spicy-crayfish-shisanxiang.jpg' WHERE shop_id = 14 AND name = '十三香小龙虾';
UPDATE dish SET image = '/uploads/dishes/shaokao-salted-boiled-edamame.jpg' WHERE shop_id = 14 AND name = '盐水毛豆';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-pig-trotter.jpg' WHERE shop_id = 14 AND name = '烤猪蹄';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-wheat-gluten-skewers.jpg' WHERE shop_id = 14 AND name = '烤面筋';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-beef-tongue.jpg' WHERE shop_id = 14 AND name = '烤牛舌';
UPDATE dish SET image = '/uploads/dishes/shaokao-stir-fried-river-snails.jpg' WHERE shop_id = 14 AND name = '炒螺蛳';
UPDATE dish SET image = '/uploads/dishes/shaokao-foil-vermicelli-with-clams.jpg' WHERE shop_id = 14 AND name = '锡纸花甲粉';
UPDATE dish SET image = '/uploads/dishes/shaokao-xinjiang-grilled-naan-bread.jpg' WHERE shop_id = 14 AND name = '烤馕';
UPDATE dish SET image = '/uploads/dishes/shaokao-egg-fried-rice.jpg' WHERE shop_id = 14 AND name = '蛋炒饭';
UPDATE dish SET image = '/uploads/dishes/shaokao-stir-fried-instant-noodles.jpg' WHERE shop_id = 14 AND name = '炒方便面';
UPDATE dish SET image = '/uploads/dishes/shaokao-cold-kelp-noodle-salad.jpg' WHERE shop_id = 14 AND name = '凉拌海带丝';
UPDATE dish SET image = '/uploads/dishes/shaokao-suan-mei-tang-sour-plum-drink.jpg' WHERE shop_id = 14 AND name = '酸梅汤';
UPDATE dish SET image = '/uploads/dishes/shaokao-grilled-chicken-heart-skewers.jpg' WHERE shop_id = 14 AND name = '烤鸡心';
UPDATE dish SET image = '/uploads/dishes/zaocan-steamed-pork-bun.jpg' WHERE shop_id = 15 AND name = '鲜肉大包';
UPDATE dish SET image = '/uploads/dishes/zaocan-steamed-vegetable-bun-with-mushroom.jpg' WHERE shop_id = 15 AND name = '香菇菜包';
UPDATE dish SET image = '/uploads/dishes/zaocan-steamed-red-bean-paste-bun.jpg' WHERE shop_id = 15 AND name = '豆沙包';
UPDATE dish SET image = '/uploads/dishes/zaocan-steamed-custard-bun.jpg' WHERE shop_id = 15 AND name = '奶黄包';
UPDATE dish SET image = '/uploads/dishes/zaocan-mei-gan-cai-rou-bao-pork-bun-with-dried-mustard-.jpg' WHERE shop_id = 15 AND name = '梅干菜肉包';
UPDATE dish SET image = '/uploads/dishes/zaocan-xiaolongbao-soup-dumplings.jpg' WHERE shop_id = 15 AND name = '小笼包';
UPDATE dish SET image = '/uploads/dishes/zaocan-crab-roe-xiaolongbao.jpg' WHERE shop_id = 15 AND name = '蟹粉小笼';
UPDATE dish SET image = '/uploads/dishes/zaocan-corn-shui-jiao-steamed-dumplings.jpg' WHERE shop_id = 15 AND name = '玉米蒸饺';
UPDATE dish SET image = '/uploads/dishes/zaocan-steamed-chive-and-egg-dumplings.jpg' WHERE shop_id = 15 AND name = '韭菜鸡蛋蒸饺';
UPDATE dish SET image = '/uploads/dishes/zaocan-sweet-soy-milk.jpg' WHERE shop_id = 15 AND name = '甜豆浆';
UPDATE dish SET image = '/uploads/dishes/zaocan-salty-soy-milk-shanghai-style.jpg' WHERE shop_id = 15 AND name = '咸豆浆';
UPDATE dish SET image = '/uploads/dishes/zaocan-youtiao-fried-dough-stick.jpg' WHERE shop_id = 15 AND name = '油条';
UPDATE dish SET image = '/uploads/dishes/zaocan-sesame-ball-fried-glutinous-rice.jpg' WHERE shop_id = 15 AND name = '麻团';
UPDATE dish SET image = '/uploads/dishes/zaocan-tea-egg.jpg' WHERE shop_id = 15 AND name = '茶叶蛋';
UPDATE dish SET image = '/uploads/dishes/zaocan-douhua-nao-tofu-pudding.jpg' WHERE shop_id = 15 AND name = '豆腐脑';
UPDATE dish SET image = '/uploads/dishes/zaocan-millet-porridge.jpg' WHERE shop_id = 15 AND name = '小米粥';
UPDATE dish SET image = '/uploads/dishes/zaocan-pumpkin-porridge.jpg' WHERE shop_id = 15 AND name = '南瓜粥';
UPDATE dish SET image = '/uploads/dishes/zaocan-vegetable-rice-porridge.jpg' WHERE shop_id = 15 AND name = '青菜粥';
UPDATE dish SET image = '/uploads/dishes/zaocan-hulatang-spicy-soup.jpg' WHERE shop_id = 15 AND name = '胡辣汤';
UPDATE dish SET image = '/uploads/dishes/zaocan-dried-shrimp-wonton.jpg' WHERE shop_id = 15 AND name = '虾皮馄饨';
UPDATE dish SET image = '/uploads/dishes/zaocan-jianbing-guozi.jpg' WHERE shop_id = 15 AND name = '煎饼果子';
UPDATE dish SET image = '/uploads/dishes/zaocan-ji-dan-guan-bing-egg-filled-pancake.jpg' WHERE shop_id = 15 AND name = '鸡蛋灌饼';
UPDATE dish SET image = '/uploads/dishes/zaocan-shou-zhua-bing-scallion-pancake.jpg' WHERE shop_id = 15 AND name = '手抓饼';
UPDATE dish SET image = '/uploads/dishes/zaocan-roujiamo.jpg' WHERE shop_id = 15 AND name = '肉夹馍';
UPDATE dish SET image = '/uploads/dishes/zaocan-shaobing-flatbread-with-preserved-vegetables.jpg' WHERE shop_id = 15 AND name = '梅干菜烧饼';
UPDATE dish SET image = '/uploads/dishes/zaocan-ci-fan-tuan-sticky-rice-roll.jpg' WHERE shop_id = 15 AND name = '粢饭团';
UPDATE dish SET image = '/uploads/dishes/zaocan-sticky-rice-chicken-in-lotus-leaf.jpg' WHERE shop_id = 15 AND name = '荷叶糯米鸡';
UPDATE dish SET image = '/uploads/dishes/zaocan-scallion-egg-pancake.jpg' WHERE shop_id = 15 AND name = '葱花鸡蛋饼';
UPDATE dish SET image = '/uploads/dishes/zaocan-milk-oat-porridge.jpg' WHERE shop_id = 15 AND name = '牛奶燕麦粥';
UPDATE dish SET image = '/uploads/dishes/zaocan-boiled-egg.jpg' WHERE shop_id = 15 AND name = '白煮蛋';
UPDATE dish SET image = '/uploads/dishes/coffee-americano.jpg' WHERE shop_id = 16 AND name = '美式咖啡';
UPDATE dish SET image = '/uploads/dishes/coffee-iced-americano.jpg' WHERE shop_id = 16 AND name = '冰美式';
UPDATE dish SET image = '/uploads/dishes/coffee-caffe-latte.jpg' WHERE shop_id = 16 AND name = '拿铁咖啡';
UPDATE dish SET image = '/uploads/dishes/coffee-flat-white.jpg' WHERE shop_id = 16 AND name = '澳白咖啡';
UPDATE dish SET image = '/uploads/dishes/coffee-cappuccino.jpg' WHERE shop_id = 16 AND name = '卡布奇诺';
UPDATE dish SET image = '/uploads/dishes/coffee-caffe-mocha.jpg' WHERE shop_id = 16 AND name = '摩卡咖啡';
UPDATE dish SET image = '/uploads/dishes/coffee-coconut-latte.jpg' WHERE shop_id = 16 AND name = '生椰拿铁';
UPDATE dish SET image = '/uploads/dishes/coffee-oat-latte.jpg' WHERE shop_id = 16 AND name = '燕麦拿铁';
UPDATE dish SET image = '/uploads/dishes/coffee-cold-brew-coffee.jpg' WHERE shop_id = 16 AND name = '冷萃咖啡';
UPDATE dish SET image = '/uploads/dishes/coffee-pour-over-coffee.jpg' WHERE shop_id = 16 AND name = '手冲单品咖啡';
UPDATE dish SET image = '/uploads/dishes/coffee-caramel-macchiato.jpg' WHERE shop_id = 16 AND name = '焦糖玛奇朵';
UPDATE dish SET image = '/uploads/dishes/coffee-matcha-latte.jpg' WHERE shop_id = 16 AND name = '抹茶拿铁';
UPDATE dish SET image = '/uploads/dishes/coffee-hot-chocolate.jpg' WHERE shop_id = 16 AND name = '热巧克力';
UPDATE dish SET image = '/uploads/dishes/coffee-mango-smoothie.jpg' WHERE shop_id = 16 AND name = '芒果冰沙';
UPDATE dish SET image = '/uploads/dishes/coffee-butter-croissant.jpg' WHERE shop_id = 16 AND name = '黄油可颂';
UPDATE dish SET image = '/uploads/dishes/coffee-almond-croissant.jpg' WHERE shop_id = 16 AND name = '杏仁可颂';
UPDATE dish SET image = '/uploads/dishes/coffee-beef-and-cheese-bagel.jpg' WHERE shop_id = 16 AND name = '牛肉芝士贝果';
UPDATE dish SET image = '/uploads/dishes/coffee-smoked-salmon-bagel.jpg' WHERE shop_id = 16 AND name = '烟熏三文鱼贝果';
UPDATE dish SET image = '/uploads/dishes/coffee-ham-and-cheese-sandwich.jpg' WHERE shop_id = 16 AND name = '火腿芝士三明治';
UPDATE dish SET image = '/uploads/dishes/coffee-banana-walnut-cake.jpg' WHERE shop_id = 16 AND name = '香蕉核桃蛋糕';
UPDATE dish SET image = '/uploads/dishes/coffee-tiramisu.jpg' WHERE shop_id = 16 AND name = '提拉米苏';
UPDATE dish SET image = '/uploads/dishes/coffee-basque-cheesecake.jpg' WHERE shop_id = 16 AND name = '巴斯克芝士蛋糕';
UPDATE dish SET image = '/uploads/dishes/coffee-chocolate-brownie.jpg' WHERE shop_id = 16 AND name = '布朗尼';
UPDATE dish SET image = '/uploads/dishes/coffee-scone.jpg' WHERE shop_id = 16 AND name = '英式司康';
UPDATE dish SET image = '/uploads/dishes/coffee-blueberry-muffin.jpg' WHERE shop_id = 16 AND name = '蓝莓玛芬';
UPDATE dish SET image = '/uploads/dishes/coffee-cream-puff.jpg' WHERE shop_id = 16 AND name = '奶油泡芙';
UPDATE dish SET image = '/uploads/dishes/coffee-lemon-tart.jpg' WHERE shop_id = 16 AND name = '柠檬塔';

-- 导入结果自检
SELECT 'shops' AS item, COUNT(*) AS total FROM shop
UNION ALL SELECT 'dishes', COUNT(*) FROM dish
UNION ALL SELECT 'tiers', COUNT(*) FROM box_tier
UNION ALL SELECT 'merchants', COUNT(*) FROM `user` WHERE role='merchant';
