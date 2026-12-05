"""按“首选候选”生成核对大图：每格标注 店名|菜名，并带序号便于回写选择。
用法：python scripts/make_review_sheets.py --pick 0 --per 24
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / '.tmp2' / 'imgcache'
OUT = ROOT / '.tmp2' / 'review'

def load_font(size):
    for cand in [r'C:\Windows\Fonts\msyh.ttc', r'C:\Windows\Fonts\msyhbd.ttc',
                 r'C:\Windows\Fonts\simhei.ttf', r'C:\Windows\Fonts\arialuni.ttf']:
        try:
            return ImageFont.truetype(cand, size)
        except Exception:
            continue
    return ImageFont.load_default()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--pick', type=int, default=0, help='看第几个候选（0=首选）')
    ap.add_argument('--per', type=int, default=24, help='每张表多少格')
    ap.add_argument('--tile', type=int, default=300)
    a = ap.parse_args()

    OUT.mkdir(parents=True, exist_ok=True)
    recs = []
    for f in sorted(CACHE.glob('*.json')):
        d = json.loads(f.read_text(encoding='utf-8'))
        hits = d.get('hits') or []
        if len(hits) > a.pick:
            recs.append((d['row'], hits[a.pick], len(hits)))
    print(f'可核对 {len(recs)} 道（候选序号 {a.pick}）')

    cols = 4
    rows = (len(recs) + a.per - 1) // a.per
    cap = 44
    f1 = load_font(19)
    f2 = load_font(15)
    sheet_no = 0
    for start in range(0, len(recs), a.per):
        chunk = recs[start:start + a.per]
        r_n = (len(chunk) + cols - 1) // cols
        W, H = cols * a.tile, r_n * (a.tile + cap)
        sheet = Image.new('RGB', (W, H), (250, 251, 255))
        d = ImageDraw.Draw(sheet)
        for idx, (row, hit, total) in enumerate(chunk):
            x, y = (idx % cols) * a.tile, (idx // cols) * (a.tile + cap)
            n = start + idx
            p = ROOT / hit['local']
            try:
                im = Image.open(p).convert('RGB')
                im.thumbnail((a.tile - 8, a.tile - cap - 8))
                sheet.paste(im, (x + 4, y + 4))
                size = f'{im.width}x{im.height}'
            except Exception:
                d.rectangle([x + 2, y + 2, x + a.tile - 2, y + a.tile - 2], outline=(220, 180, 180))
                size = '无法读取'
            d.rectangle([x, y + a.tile - cap, x + a.tile, y + a.tile], fill=(255, 255, 255))
            d.text((x + 6, y + a.tile - cap + 2), f'#{n:03d} {row["shop_name"]}｜{row["name"]}', fill=(18, 28, 60), font=f1)
            d.text((x + 6, y + a.tile - cap + 25), f'{size} · 共{total}候选 · {(hit.get("author") or "")[:20]}', fill=(110, 120, 150), font=f2)
        sheet_no += 1
        out = OUT / f'review-{sheet_no:02d}.png'
        sheet.save(out)
        half = sheet.resize((int(W * 0.62), int(sheet.height * 0.62)), Image.LANCZOS)
        half.save(OUT / f'review-{sheet_no:02d}-half.png')
        print('  写出', out.name, f'（{len(chunk)} 格，编号 #{start:03d}..#{start + len(chunk) - 1:03d}）')


if __name__ == '__main__':
    main()
