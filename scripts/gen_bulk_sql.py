#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把 scripts/data/dishes.json 生成可重复执行的批量导入 SQL。

约定（与 schema.sql / data.sql 配合使用）：
  * data.sql 已建好 4 个用户（1=顾客 test、2=shop1、3=shop2、4=admin）、2 家店铺、20 道基线菜品、6 个档位
  * 本文件只补“扩充数据”，显式使用高位主键 + INSERT IGNORE，重复执行不会重复插入
  * 已有两家店只补第 11~30 道菜；新六家店补账号、店铺、档位与全部 30 道菜
  * 图片路径来自 scripts/data/image_manifest.json（缺图时留空，前端显示占位图）
"""
import json
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / 'scripts' / 'data' / 'dishes.json'
MANIFEST = ROOT / 'scripts' / 'data' / 'image_manifest.json'
OUT = ROOT / 'server' / 'src' / 'main' / 'resources' / 'data_bulk.sql'

BASELINE_SHOPS = {'chuanwei': 1, 'lightfood': 2}   # data.sql 已存在的店铺 key -> shop_id
BASELINE_DISH_COUNT = 10                          # data.sql 给这两家店各插了 10 道
USER_ID_START = 11
SHOP_ID_START = 11
TIER_ID_START = 101
DISH_ID_START = 101


def q(value):
    if value is None:
        return 'NULL'
    if isinstance(value, (int, float)):
        return str(value)
    return "'" + str(value).replace('\\', '\\\\').replace("'", "''") + "'"


def main():
    demo_password = os.environ.get('DEMO_PASSWORD', '')
    if not demo_password:
        print('请先设置环境变量 DEMO_PASSWORD（与 data.sql 演示账号口令一致）再生成批量数据。')
        return 2
    if not DATA.exists():
        print(f'缺少数据文件：{DATA}')
        return 2
    obj = json.loads(DATA.read_text(encoding='utf-8'))
    vocab = set(obj.get('taboo_vocabulary', []))
    images = {}
    if MANIFEST.exists():
        m = json.loads(MANIFEST.read_text(encoding='utf-8'))
        for it in m.get('items', []):
            images[(it['shop_key'], it['name'])] = it['image']

    users, shops, tiers, dishes, img_updates = [], [], [], [], []
    uid, sid = USER_ID_START, SHOP_ID_START
    tid, did = TIER_ID_START, DISH_ID_START
    errors = []

    for shop in obj['shops']:
        key = shop['key']
        dishes_list = shop['dishes']
        if len(dishes_list) != 30:
            errors.append(f'{key}: 菜品数 {len(dishes_list)} != 30')
        names = [d['name'] for d in dishes_list]
        if len(set(names)) != len(names):
            errors.append(f'{key}: 店内菜名重复')
        for d in dishes_list:
            bad = [t for t in d.get('taboos', []) if vocab and t not in vocab]
            if bad:
                errors.append(f"{key}/{d['name']}: 非法忌口标签 {bad}")

        if key in BASELINE_SHOPS:
            shop_id = BASELINE_SHOPS[key]
            for d in dishes_list[:BASELINE_DISH_COUNT]:
                img = images.get((key, d['name']))
                if img:
                    img_updates.append(f"UPDATE dish SET image = {q(img)} WHERE shop_id = {shop_id} AND name = {q(d['name'])};")
            new_dishes = dishes_list[BASELINE_DISH_COUNT:]
        else:
            shop_id = sid
            users.append(f"({uid}, {q(shop['account'])}, {q(demo_password)}, {q(shop['nickname'])}, 'merchant', 1)")
            shops.append(f"({shop_id}, {uid}, {q(shop['name'])}, {q(shop['address'])}, {q(shop['notice'])})")
            for t in shop['tiers']:
                tiers.append(f"({tid}, {shop_id}, {q(t['title'])}, {t['price']}, {t['dish_count']}, "
                             f"{q(t.get('description',''))}, 1)")
                tid += 1
            uid += 1
            sid += 1
            new_dishes = dishes_list

        for d in new_dishes:
            img = images.get((key, d['name']), '')
            dishes.append(f"({did}, {shop_id}, {q(d['name'])}, {d['price']}, {q(img)}, {int(d['stock'])}, "
                          f"{q(json.dumps(d.get('taboos', []), ensure_ascii=False))}, 1)")
            if img:
                img_updates.append(f"UPDATE dish SET image = {q(img)} WHERE shop_id = {shop_id} AND name = {q(d['name'])};")
            did += 1

    if errors:
        print('数据校验未通过：')
        for e in errors[:20]:
            print('  -', e)
        return 3

    lines = [
        '-- ============================================================',
        '-- 由 scripts/gen_bulk_sql.py 生成：8 店 x 30 菜扩充数据（可重复执行）',
        '-- 前置：先导入 schema.sql 与 data.sql',
        '-- 演示数据：仅本地演示，上线前必须修改',
        '-- 本文件中的商家演示账号口令仅用于本地/答辩演示；系统为明文比对，删除后无法登录。',
        'SET NAMES utf8mb4;',
        'USE blind_box_meal;',
        '',
        '-- 新增商家账号（shop3~shop8）',
        'INSERT IGNORE INTO `user` (id, username, password, nickname, role, status) VALUES',
        ',\n'.join(users) + ';',
        '',
        '-- 新增店铺',
        'INSERT IGNORE INTO shop (id, user_id, name, address, notice) VALUES',
        ',\n'.join(shops) + ';',
        '',
        '-- 新增盲盒档位',
        'INSERT IGNORE INTO box_tier (id, shop_id, title, price, dish_count, description, enabled) VALUES',
        ',\n'.join(tiers) + ';',
        '',
        '-- 新增菜品（含已有两家的第 11~30 道）',
        'INSERT IGNORE INTO dish (id, shop_id, name, price, image, stock, taboo_tags, on_sale) VALUES',
        ',\n'.join(dishes) + ';',
        '',
        '-- 图片回填（清单存在时才生成，可重复执行；图片后补时重跑本文件即可）',
        (chr(10).join(img_updates) if img_updates else '-- （暂无图片清单，跳过）'),
        '',
        "-- 导入结果自检",
        "SELECT 'shops' AS item, COUNT(*) AS total FROM shop",
        "UNION ALL SELECT 'dishes', COUNT(*) FROM dish",
        "UNION ALL SELECT 'tiers', COUNT(*) FROM box_tier",
        "UNION ALL SELECT 'merchants', COUNT(*) FROM `user` WHERE role='merchant';",
        ''
    ]
    OUT.write_text('\n'.join(lines), encoding='utf-8')
    print(f'已生成 {OUT}')
    print(f'  新商家账号 {len(users)} / 新店铺 {len(shops)} / 新档位 {len(tiers)} / 新菜品 {len(dishes)}')
    print(f'  带图片的菜品 {len(img_updates)} 道')
    return 0


if __name__ == '__main__':
    sys.exit(main())
