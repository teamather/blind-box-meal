#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""为批量菜品抓取真实照片，并生成可核对的候选表与署名清单。

设计要点：
  * 只使用自由版权来源，逐条记录 source_url / license / author，产出 image_credits.md
  * 多来源可插拔：commons（署名清单最全）/ pixabay / unsplash / local（人工投喂，零网络依赖）
  * 抓取阶段只落“候选”，不做判断；是否真的是这道菜由人工/视觉核对后确认
  * 绝不覆盖或删除已存在的图片文件

用法示例：
  python scripts/fetch_dish_images.py --provider commons
  python scripts/fetch_dish_images.py --provider pixabay --key XXXXXXXX
  python scripts/fetch_dish_images.py --provider local --dir C:/photos/dishes
  python scripts/fetch_dish_images.py --contact-sheet      # 把候选拼成核对大图
  python scripts/fetch_dish_images.py --apply              # 把已确认的首选候选落到 uploads/dishes
"""
import argparse
import hashlib
import json
import os
import re
import sys
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / 'scripts' / 'data' / 'dishes.json'
CACHE = ROOT / '.tmp2' / 'imgcache'
CAND = ROOT / '.tmp2' / 'candidates'
OUT_DIR = ROOT / 'server' / 'uploads' / 'dishes'
MANIFEST = ROOT / 'scripts' / 'data' / 'image_manifest.json'
CREDITS = ROOT / 'scripts' / 'data' / 'image_credits.md'
UA = 'BlindBoxMeal-CourseDesign/1.0 (student project; image source attribution collected)'
MIN_W, MIN_H = 360, 240


def http_json(url, headers=None):
    req = urllib.request.Request(url, headers={'User-Agent': UA, **(headers or {})})
    with urllib.request.urlopen(req, timeout=25) as r:
        return json.loads(r.read().decode('utf-8'))


def slug(text):
    return re.sub(r'[^0-9A-Za-z]+', '-', text).strip('-').lower()[:48] or 'x'


def key_of(shop_key, dish_name):
    return hashlib.md5(f'{shop_key}|{dish_name}'.encode('utf-8')).hexdigest()[:10]


def download(url, dest):
    if dest.exists() and dest.stat().st_size > 0:
        return True
    dest.parent.mkdir(parents=True, exist_ok=True)
    req = urllib.request.Request(url, headers={'User-Agent': UA, 'Referer': 'https://commons.wikimedia.org/'})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            blob = r.read()
    except Exception as e:
        print(f'    下载失败 {url[:70]} : {e}')
        return False
    if len(blob) < 8000:
        print(f'    跳过过小文件({len(blob)}B) {url[:70]}')
        return False
    dest.write_bytes(blob)
    return True


# ---------------- providers ----------------

def search_commons(term, limit):
    q = {'action': 'query', 'generator': 'search',
         'gsrsearch': f'{term} filetype:bitmap', 'gsrnamespace': 6, 'gsrlimit': limit,
         'prop': 'imageinfo', 'iiprop': 'url|mime|size|extmetadata', 'iiurlwidth': 800}
    url = 'https://commons.wikimedia.org/w/api.php?' + urllib.parse.urlencode({**q, 'format': 'json'})
    try:
        data = http_json(url)
    except Exception as e:
        print(f'  [commons] 查询失败：{e}')
        return []
    out = []
    for p in (data.get('query', {}).get('pages') or {}).values():
        ii = (p.get('imageinfo') or [{}])[0]
        if ii.get('mime') not in ('image/jpeg', 'image/png'):
            continue
        if (ii.get('width') or 0) < MIN_W or (ii.get('height') or 0) < MIN_H:
            continue
        md = {k: (v.get('*') or '').strip() for k, v in (ii.get('extmetadata') or {}).items()}
        artist = re.sub(r'<[^>]+>', '', md.get('Artist', ''))[:120] or '未知'
        out.append({'title': p.get('title', ''), 'thumb': ii.get('thumburl') or ii.get('url'),
                    'page': ii.get('descriptionurl', ''), 'license': md.get('LicenseShortName', '未标注'),
                    'author': artist})
    return out


def search_pixabay(term, limit, key):
    url = ('https://pixabay.com/api/?' + urllib.parse.urlencode(
        {'key': key, 'q': term, 'image_type': 'photo', 'per_page': limit, 'safesearch': 'true'}))
    try:
        data = http_json(url)
    except Exception as e:
        print(f'  [pixabay] 查询失败：{e}')
        return []
    return [{'title': h.get('tags', term), 'thumb': h.get('largeImageURL') or h.get('webformatURL'),
             'page': h.get('pageURL', ''), 'license': 'Pixabay Content License',
             'author': h.get('user', '未知')} for h in data.get('hits', [])]


def search_unsplash(term, limit, access_key):
    url = ('https://api.unsplash.com/search/photos?' + urllib.parse.urlencode(
        {'query': term, 'per_page': limit}))
    try:
        data = http_json(url, headers={'Authorization': 'Client-ID ' + access_key})
    except Exception as e:
        print(f'  [unsplash] 查询失败：{e}')
        return []
    return [{'title': (r.get('alt_description') or term), 'thumb': (r.get('urls') or {}).get('regular'),
             'page': (r.get('links') or {}).get('html', ''),
             'license': 'Unsplash License',
             'author': ((r.get('user') or {}).get('name', '未知'))} for r in data.get('results', [])]


def search_local(term, limit, folder):
    hits = []
    for ext in ('jpg', 'jpeg', 'png', 'webp'):
        for p in Path(folder).rglob(f'*.{ext}'):
            if term.split()[0].lower() in p.stem.lower() or p.stem.lower() in term.lower():
                hits.append({'title': p.stem, 'thumb': p.resolve().as_uri(), 'page': str(p.resolve()),
                             'license': '本地提供（请自行确认授权）', 'author': 'local'})
    return hits[:limit]


# ---------------- main ----------------

def load_dishes():
    obj = json.loads(DATA.read_text(encoding='utf-8'))
    rows = []
    for shop in obj['shops']:
        for dish in shop['dishes']:
            rows.append({'shop_key': shop['key'], 'shop_name': shop['name'],
                         'name': dish['name'], 'en': dish.get('en') or dish['name'],
                         'price': dish['price'], 'taboos': dish.get('taboos', []),
                         'stock': dish.get('stock', 10)})
    return obj, rows


def cmd_fetch(args):
    obj, rows = load_dishes()
    todo = rows[args.offset:] if args.offset else rows
    if args.limit:
        todo = todo[:args.limit]
    print(f'待抓取 {len(todo)} 道菜，来源={args.provider}，每道候选 {args.candidates} 张')
    for i, row in enumerate(todo, 1):
        k = key_of(row['shop_key'], row['name'])
        cache = CACHE / f'{k}.json'
        if cache.exists() and not args.force:
            continue
        if args.provider == 'commons':
            hits = search_commons(row['en'], args.candidates * 2)[:args.candidates]
        elif args.provider == 'pixabay':
            hits = search_pixabay(row['en'], args.candidates, args.key)
        elif args.provider == 'unsplash':
            hits = search_unsplash(row['en'], args.candidates, args.key)
        else:
            hits = search_local(row['en'], args.candidates, args.dir)
        for n, h in enumerate(hits):
            ext = '.png' if 'png' in (h.get('thumb') or '').lower().split('?')[0] else '.jpg'
            h['local'] = str((CACHE / f'{k}-{n}{ext}').relative_to(ROOT)).replace('\\', '/')
            if h.get('thumb') and args.provider == 'local':
                h['local'] = (h['thumb'].replace('file:///', '/') if os.name != 'nt' else h['thumb']).lstrip('/')
                continue
            download(h['thumb'], ROOT / h['local'])
        cache.write_text(json.dumps({'row': row, 'hits': hits}, ensure_ascii=False, indent=1), encoding='utf-8')
        print(f'  [{i}/{len(todo)}] {row["name"]} <- {len(hits)} 候选')


def cmd_contact_sheet(args):
    from PIL import Image, ImageDraw
    files = sorted(CACHE.glob('*.json'))
    per = args.per_sheet
    sheet_idx = page = 0
    CAND.mkdir(parents=True, exist_ok=True)
    for start in range(0, len(files), per):
        chunk = files[start:start + per]
        tiles = []
        for f in chunk:
            rec = json.loads(f.read_text(encoding='utf-8'))
            row, hits = rec['row'], rec['hits']
            for n, h in enumerate(hits[:args.candidates]):
                p = ROOT / h['local'] if not os.path.isabs(h['local']) else Path(h['local'])
                tiles.append((row['shop_name'], row['name'], row['en'], n, h.get('license', ''), h.get('title', ''), p))
        if not tiles:
            continue
        cols = 4
        rows_n = (len(tiles) + cols - 1) // cols
        W, H, CAP = 320, 220, 46
        sheet = Image.new('RGB', (cols * W, rows_n * H), (250, 251, 255))
        d = ImageDraw.Draw(sheet)
        for idx, (shop, name, en, n, lic, title, path) in enumerate(tiles):
            x, y = (idx % cols) * W, (idx // cols) * H
            try:
                im = Image.open(path).convert('RGB')
                im.thumbnail((W - 8, H - CAP - 8))
                sheet.paste(im, (x + 4, y + 4))
            except Exception as e:
                d.rectangle([x + 2, y + 2, x + W - 2, y + H - 2], outline=(200, 200, 220))
                d.text((x + 8, y + 8), f'无法读取\n{e}', fill=(200, 60, 60))
            d.rectangle([x, y + H - CAP, x + W, y + H], fill=(255, 255, 255))
            d.text((x + 6, y + H - CAP + 4), f'{shop} | {name} #{n}', fill=(20, 30, 60))
            d.text((x + 6, y + H - CAP + 22), f'{en[:26]} | {lic[:18]}', fill=(110, 120, 150))
        page += 1
        out = CAND / f'sheet-{page:02d}.png'
        sheet.save(out)
        print(f'核对表 {out} （{len(tiles)} 格）')
        sheet_idx += 1
        if args.max_sheets and page >= args.max_sheets:
            print('  达到 --max-sheets 上限，剩余下次输出')
            break


def cmd_apply(args):
    obj, rows = load_dishes()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    manifest, credits, missing = [], [], []
    decisions = {}
    dp = DATA.parent / 'image_choices.json'
    if dp.exists():
        decisions = json.loads(dp.read_text(encoding='utf-8'))
    for row in rows:
        k = key_of(row['shop_key'], row['name'])
        cache = CACHE / f'{k}.json'
        if not cache.exists():
            missing.append(row['name'])
            continue
        rec = json.loads(cache.read_text(encoding='utf-8'))
        hits = rec['hits']
        pick = decisions.get(k, {}).get('pick', 0)
        if pick is None or pick >= len(hits):
            missing.append(row['name'])
            continue
        h = hits[pick]
        src = ROOT / h['local'] if not os.path.isabs(h['local']) else Path(h['local'])
        if not src.exists():
            missing.append(row['name'])
            continue
        ext = src.suffix.lower() or '.jpg'
        fname = f"{row['shop_key']}-{slug(row['en'])}{ext}"
        dest = OUT_DIR / fname
        if not dest.exists():
            dest.write_bytes(src.read_bytes())
        manifest.append({'shop_key': row['shop_key'], 'shop_name': row['shop_name'], 'name': row['name'],
                         'query': row['en'], 'image': '/uploads/dishes/' + fname,
                         'source_url': h.get('page') or h.get('thumb'), 'license': h.get('license'),
                         'author': h.get('author'), 'title': h.get('title')})
        credits.append(f"| {row['name']} | [{h.get('title','')} 作者:{h.get('author','')}]({h.get('page','')}) | {h.get('license','')} |")
    MANIFEST.write_text(json.dumps({'generated_from': args.provider, 'count': len(manifest), 'items': manifest},
                                   ensure_ascii=False, indent=1), encoding='utf-8')
    CREDITS.write_text('# 菜品图片授权清单\n\n所有图片均来自自由版权来源，逐条对应 `image_manifest.json`。\n\n'
                       '| 菜品 | 来源 | 授权 |\n|---|---|---|\n' + '\n'.join(credits) + '\n', encoding='utf-8')
    print(f'已落图 {len(manifest)} 张 -> server/uploads/dishes/；缺 {len(missing)} 道：' + ', '.join(missing[:12]))


def main():
    ap = argparse.ArgumentParser(description='菜品图片抓取与核对管线（仅自由版权来源）')
    ap.add_argument('--provider', default='commons', choices=['commons', 'pixabay', 'unsplash', 'local', 'baidu', 'bing'])
    ap.add_argument('--key', default=os.environ.get('IMG_API_KEY', ''), help='pixabay/unsplash 的 API key')
    ap.add_argument('--dir', default='', help='local 模式的图片目录')
    ap.add_argument('--candidates', type=int, default=3)
    ap.add_argument('--limit', type=int, default=0)
    ap.add_argument('--offset', type=int, default=0)
    ap.add_argument('--force', action='store_true')
    ap.add_argument('--contact-sheet', action='store_true')
    ap.add_argument('--apply', action='store_true')
    ap.add_argument('--per-sheet', type=int, default=12)
    ap.add_argument('--max-sheets', type=int, default=0)
    a = ap.parse_args()
    if not DATA.exists():
        print(f'缺少数据文件：{DATA}')
        return 2
    if a.contact_sheet:
        cmd_contact_sheet(a)
    elif a.apply:
        cmd_apply(a)
    else:
        if a.provider in ('pixabay', 'unsplash') and not a.key:
            print(f'{a.provider} 需要 --key 或环境变量 IMG_API_KEY（免费注册获取），本次未执行抓取。')
            return 3
        if a.provider == 'local' and not a.dir:
            print('local 模式需要 --dir 指定图片目录')
            return 3
        cmd_fetch(a)
    return 0


if __name__ == '__main__':
    sys.exit(main())
