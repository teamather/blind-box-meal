/* 浏览器直取百度图片结果接口（acjson），候选与来源写入 .tmp2/imgcache，
 * 复用 fetch_dish_images.py 的 --contact-sheet 核对与 --apply 入库流程。
 *
 * 注意：抓取结果是第三方图片，授权未清；本脚本会记录 fromURL 来源页与 hostName，
 *      便于生成清单与后续替换。
 *
 * 用法：node scripts/fetch_baidu_images.cjs --start 0 --count 40 --per 2
 */
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const { chromium } = require('D:/桌面/chaoxing-auto/node_modules/playwright-core');
const EXE = 'C:/Users/1/AppData/Local/ms-playwright/chromium-1223/chrome-win64/chrome.exe';
const ROOT = path.resolve(__dirname, '..');
const DATA = path.join(ROOT, 'scripts/data/dishes.json');
const CACHE = path.join(ROOT, '.tmp2/imgcache');

const args = {};
process.argv.slice(2).forEach((a, i, all) => { if (a.startsWith('--')) args[a.slice(2)] = all[i + 1]; });
const START = Number(args.start || 0);
const COUNT = Number(args.count || 40);
const PER = Number(args.per || 2);
const UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36';

const keyOf = (sk, name) => crypto.createHash('md5').update(sk + '|' + name).digest('hex').slice(0, 10);

function rows() {
  const obj = JSON.parse(fs.readFileSync(DATA, 'utf8'));
  const out = [];
  for (const shop of obj.shops) {
    for (const d of shop.dishes) {
      out.push({ shop_key: shop.key, shop_name: shop.name, name: d.name, en: d.en || d.name,
                 price: d.price, taboos: d.taboos || [], stock: d.stock });
    }
  }
  return out;
}

(async () => {
  const all = rows();
  let todo = all.slice(START, START + COUNT);
  if (args.sample) {
    const n = Number(args.sample), step = Math.floor(all.length / n);
    todo = Array.from({ length: n }, (_, i) => all[(i * step) % all.length]);
  }
  fs.mkdirSync(CACHE, { recursive: true });

  const browser = await chromium.launch({ headless: true, executablePath: EXE });
  const ctx = await browser.newContext({ userAgent: UA, locale: 'zh-CN' });
  const page = await ctx.newPage();
  await page.goto('https://image.baidu.com/', { waitUntil: 'domcontentloaded', timeout: 30000 });
  await page.waitForTimeout(1500);   // 先拿 cookie

  let got = 0, none = 0, err = 0;
  for (let i = 0; i < todo.length; i++) {
    const row = todo[i];
    const k = keyOf(row.shop_key, row.name);
    const cacheFile = path.join(CACHE, k + '.json');
    if (fs.existsSync(cacheFile) && !args.force) {
      let prev = null;
      try { prev = JSON.parse(fs.readFileSync(cacheFile, 'utf8')); } catch (e) { }
      if (prev && prev.hits && prev.hits.length) { got++; continue; }
      fs.unlinkSync(cacheFile);
    }

    const picked = [];
    try {
      const api = 'https://image.baidu.com/search/acjson?tn=resultjson_com&ipn=rj&ct=201326592&fp=result&word=' +
        encodeURIComponent(row.name) + '&queryWord=' + encodeURIComponent(row.name) +
        '&cl=2&lm=-1&ie=utf-8&oe=utf-8&pn=0&rn=30';
      const res = await ctx.request.get(api, { timeout: 20000, headers: { Referer: 'https://image.baidu.com/', Accept: 'application/json' } });
      const text = await res.text();
      let data = [];
      try { data = JSON.parse(text).data || []; }
      catch (e) { data = JSON.parse(text.replace(/'/g, '\\u0027').replace(/,\s*\}/g, '}').replace(/,\s*\]/g, ']')).data || []; }

      for (const it of data) {
        if (picked.length >= PER) break;
        if (!it || typeof it !== 'object') continue;
        const url = it.middleURL || it.thumbURL;
        if (!url || !/^https?:/.test(url)) continue;
        const w = Number(it.width || it.objWidth || 0), h = Number(it.height || it.objHeight || 0);
        if (w && h && (Math.min(w, h) < 260 || w / h > 2.2 || h / w > 2.2)) continue;  // 过滤横幅/图标
        const idx = picked.length;
        const local = path.join(CACHE, k + '-' + idx + '.jpg');
        try {
          const r = await ctx.request.get(url, { timeout: 20000, headers: { Referer: 'https://image.baidu.com/' } });
          if (!r.ok()) continue;
          const buf = await r.body();
          if (buf.length < 15000) continue;
          fs.writeFileSync(local, buf);
          picked.push({
            title: it.fromURLTitle || it.fromTitle || row.name,
            thumb: url,
            page: it.fromURL || it.fromUrlHost || '',
            license: '百度图片搜索结果（第三方图，授权未清）来源站:' + (it.hostName || it.fromUrlHost || '未知'),
            author: it.hostName || it.fromUrlHost || '未知',
            local: path.relative(ROOT, local).replace(/\\/g, '/')
          });
        } catch (e) { }
      }
    } catch (e) {
      err++;
      console.log('  接口失败 ' + row.name + ' : ' + String(e.message || e).slice(0, 60));
    }

    fs.writeFileSync(cacheFile, JSON.stringify({ row, hits: picked }, null, 1), 'utf8');
    if (picked.length) got++; else none++;
    console.log('  [' + (i + 1) + '/' + todo.length + '] ' + row.name + ' <- ' + picked.length + ' 张');
    await new Promise(r => setTimeout(r, Number(args.delay || 300)));
  }

  await browser.close();
  console.log('完成：有候选 ' + got + '，无候选 ' + none + '，接口失败 ' + err);
})();
