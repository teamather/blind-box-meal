/* 浏览器直取 Bing 图片搜索结果（带 Creative Commons 许可筛选），
 * 候选与元数据写入 .tmp2/imgcache/<key>.json，沿用 fetch_dish_images.py 的缓存格式，
 * 因此 --contact-sheet 核对与 --apply 入库流程可直接复用。
 *
 * 用法：node scripts/fetch_bing_images.cjs --start 0 --count 12 --per 3
 */
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const PW_PATH = 'D:/桌面/chaoxing-auto/node_modules/playwright-core';
const { chromium } = require(PW_PATH);
const EXE = 'C:/Users/1/AppData/Local/ms-playwright/chromium-1223/chrome-win64/chrome.exe';

const ROOT = path.resolve(__dirname, '..');
const DATA = path.join(ROOT, 'scripts/data/dishes.json');
const CACHE = path.join(ROOT, '.tmp2/imgcache');

const args = {};
process.argv.slice(2).forEach((a, i, all) => {
  if (a.startsWith('--')) args[a.slice(2)] = all[i + 1];
});
const START = Number(args.start || 0);
const COUNT = Number(args.count || 20);
const PER = Number(args.per || 3);
// Bing 许可筛选：L2=CC BY L3=CC BY-SA L4=CC0 L5=CC BY-ND L6=CC BY-NC 等，这里只取可商用的几档
const LICENSE_FILTER = args.license || 'L2_L3_L4';
const UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36';

function safeRef(u) {
  if (!u) return 'https://www.bing.com/';
  const cleaned = String(u).replace(/[^ -~]/g, '');   // 去掉非 ASCII，避免 header 非法字符
  return cleaned || 'https://www.bing.com/';
}

function keyOf(shopKey, name) {
  return crypto.createHash('md5').update(shopKey + '|' + name).digest('hex').slice(0, 10);
}

function rows() {
  const obj = JSON.parse(fs.readFileSync(DATA, 'utf8'));
  const out = [];
  for (const shop of obj.shops) {
    for (const d of shop.dishes) {
      out.push({
        shop_key: shop.key, shop_name: shop.name, name: d.name,
        en: d.en || d.name, price: d.price, taboos: d.taboos || [], stock: d.stock
      });
    }
  }
  return out;
}

(async () => {
  const all = rows();
  let todo = all.slice(START, START + (Number(args.sample ? 240 : COUNT)));
  if (args.sample) {                       // 跨店均匀抽样，用于试点验证
    const n = Number(args.sample), step = Math.floor(all.length / n);
    todo = Array.from({ length: n }, (_, i) => all[(i * step) % all.length]);
  } else {
    todo = all.slice(START, START + COUNT);
  }
  fs.mkdirSync(CACHE, { recursive: true });

  const browser = await chromium.launch({ headless: true, executablePath: EXE });
  const ctx = await browser.newContext({ userAgent: UA, viewport: { width: 1366, height: 900 }, locale: 'zh-CN' });
  // 屏蔽无关资源，加快搜索
  await ctx.route('**/*', r => {
    const t = r.request().resourceType();
    if (['media', 'font', 'websocket'].includes(t)) return r.abort();
    return r.continue();
  });
  const page = await ctx.newPage();

  let ok = 0, empty = 0, failed = 0;
  for (let i = 0; i < todo.length; i++) {
    const row = todo[i];
    const k = keyOf(row.shop_key, row.name);
    const cacheFile = path.join(CACHE, k + '.json');
    if (fs.existsSync(cacheFile) && !args.force) {
      let prev = null;
      try { prev = JSON.parse(fs.readFileSync(cacheFile, 'utf8')); } catch (e) { }
      if (prev && prev.hits && prev.hits.length) { ok++; continue; }   // 只有确实有候选才跳过
      fs.unlinkSync(cacheFile);                                        // 空缓存重抓
    }

    const query = encodeURIComponent(row.en + ' ' + row.name);
    const url = 'https://www.bing.com/images/search?q=' + query +
      '&qft=+filterui:photo-photo+filterui:imagesize-medium+filterui:license-' + LICENSE_FILTER +
      '&form=IRFLTR&first=1';
    let hits = [];
    try {
      await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 30000 });
      await page.waitForSelector('a.iusc', { timeout: 15000 });
      const raw = await page.$$eval('a.iusc', els => els.slice(0, 14).map(a => {
        let m = {};
        try { m = JSON.parse(a.getAttribute('m') || '{}'); } catch (e) { }
        const img = a.querySelector('img');
        const thumb = img ? (img.getAttribute('src') || '') : '';
        const site = a.getAttribute('aria-label') || (m.purl ? new URL(m.purl).hostname : '');
        return {
          murl: m.murl || '', purl: m.purl || '', t: m.t || '',
          w: m.pw ? Number(m.pw) : 0, h: m.ph ? Number(m.ph) : 0,
          thumb, site: String(site)
        };
      }));
      hits = raw.filter(h => (h.murl && /\.(jpe?g?|png|webp)(\?|$)/i.test(h.murl)) || h.thumb);
    } catch (e) {
      failed++;
      console.log('  搜索失败 ' + row.name + ' : ' + String(e.message || e).slice(0, 70));
      continue;
    }

    const picked = [];
    const seenHost = new Set();
    const queue = [];
    for (const h of hits) {
      if (queue.length >= PER * 4) break;
      if (h.murl && /\.(jpe?g|png|webp)(\?|$)/i.test(h.murl)) queue.push({ h, url: h.murl });
      const idm = h.thumb && h.thumb.match(/[?&]id=([^&]+)/);
      if (idm) {
        const u = new URL('https://tse1.cn.mm.bing.net/th');
        u.searchParams.set('id', decodeURIComponent(idm[1]));
        u.searchParams.set('w', '640'); u.searchParams.set('h', '480');
        u.searchParams.set('c', '7'); u.searchParams.set('rs', '1'); u.searchParams.set('p', '0');
        queue.push({ h, url: u.toString(), viaBing: true });
      }
    }
    for (let n = 0, done = 0; n < queue.length && done < PER; n++) {
      const { h, url, viaBing } = queue[n];
      const host = viaBing ? 'bing' : (h.site || '');
      if (seenHost.has(host + '|' + (h.murl ? new URL(h.murl).hostname : ''))) continue;
      const ext = viaBing ? '.jpg' : (/\.png/i.test(h.murl) ? '.png' : '.jpg');
      const local = path.join(CACHE, k + '-' + done + ext);
      try {
        const resp = await ctx.request.get(url, {
          timeout: 20000,
          headers: {
            Referer: safeRef(viaBing ? 'https://www.bing.com/' : h.purl),
            'Accept-Language': 'zh-CN,zh;q=0.9'
          }
        });
        if (!resp.ok()) { continue; }
        const buf = await resp.body();
        if (buf.length < 12000) { continue; }
        done++;
        seenHost.add(host + '|' + (h.murl ? new URL(h.murl).hostname : ''));
        fs.writeFileSync(local, buf);
        picked.push({
          title: h.t, thumb: h.murl, page: h.purl || h.murl,
          license: 'CC 许可筛选(Bing 许可过滤 ' + LICENSE_FILTER + ') · 站点:' + (h.site || '未知'),
          author: h.site || '未知', local: path.relative(ROOT, local).replace(/\\/g, '/')
        });
      } catch (e) {
        console.log('    下载异常 ' + String(e.message || e).slice(0, 60));
      }
    }

    fs.writeFileSync(cacheFile, JSON.stringify({ row, hits: picked }, null, 1), 'utf8');
    if (picked.length) ok++; else empty++;
    console.log('  [' + (i + START + 1) + '/' + all.length + '] ' + row.name + ' <- ' + picked.length + ' 张候选');
    await page.waitForTimeout(400);
  }

  await browser.close();
  console.log('完成：有候选 ' + ok + '，无候选 ' + empty + '，搜索失败 ' + failed);
})();
