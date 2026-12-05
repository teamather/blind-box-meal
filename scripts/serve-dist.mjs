// 零依赖静态产物服务器：服务 web/dist，并把 /api 与 /uploads 反代到后端。
// 用途：离线部署包里不装 node_modules 也能跑前端（vite preview 需要 node_modules）。
// 运行：node scripts/serve-dist.mjs --dist web/dist --port 5173 --api http://127.0.0.1:8080
import http from 'node:http'
import { createReadStream, existsSync, statSync } from 'node:fs'
import { extname, join, resolve, sep } from 'node:path'
import { request as httpRequest } from 'node:http'

const argv = process.argv.slice(2)
function arg(name, dflt) {
  const i = argv.indexOf('--' + name)
  return i >= 0 && argv[i + 1] && !argv[i + 1].startsWith('--') ? argv[i + 1] : dflt
}

const DIST = resolve(arg('dist', join('web', 'dist')))
const PORT = Number(arg('port', '5173'))
const API = arg('api', 'http://127.0.0.1:8080')
const HOST = '127.0.0.1'

if (!existsSync(join(DIST, 'index.html'))) {
  console.error('[失败] 在 ' + DIST + ' 找不到 index.html。请先构建前端：cd web && npm run build')
  process.exit(1)
}

const TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.webp': 'image/webp',
  '.ico': 'image/x-icon',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.ttf': 'font/ttf',
  '.map': 'application/json; charset=utf-8'
}

const PROXY_PREFIX = ['/api', '/uploads']

function proxy(req, res, url) {
  const target = new URL(API + url)
  const chunks = []
  req.on('data', (c) => chunks.push(c))
  req.on('end', () => {
    const body = chunks.length ? Buffer.concat(chunks) : null
    const headers = {}
    for (const [k, v] of Object.entries(req.headers)) {
      if (k === 'host' || k === 'connection' || k === 'content-length') continue
      headers[k] = v
    }
    headers.host = target.host
    const up = httpRequest(
      { method: req.method, hostname: target.hostname, port: target.port, path: target.pathname + target.search, headers },
      (ur) => {
        res.writeHead(ur.statusCode || 502, ur.headers)
        ur.pipe(res)
      }
    )
    up.on('error', (e) => {
      res.writeHead(502, { 'content-type': 'application/json; charset=utf-8' })
      res.end(JSON.stringify({ code: 502, message: '后端不可达：' + e.message + '（' + API + '）' }))
    })
    if (body) up.write(body)
    up.end()
  })
}

function serveFile(res, filePath, spaFallback) {
  let st = null
  try {
    st = statSync(filePath)
  } catch (e) {
    st = null
  }
  if (st && st.isDirectory()) {
    filePath = join(filePath, 'index.html')
    try {
      st = statSync(filePath)
    } catch (e) {
      st = null
    }
  }
  if (!st) {
    if (spaFallback) {
      return serveFile(res, join(DIST, 'index.html'), false)
    }
    res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' })
    return res.end('404 Not Found: ' + filePath)
  }
  const ext = extname(filePath).toLowerCase()
  const type = TYPES[ext] || 'application/octet-stream'
  const cache = ext === '.html' || !ext ? 'no-cache' : 'public, max-age=31536000, immutable'
  res.writeHead(200, { 'content-type': type, 'content-length': st.size, 'cache-control': cache })
  createReadStream(filePath).pipe(res)
}

const server = http.createServer((req, res) => {
  let url
  try {
    url = decodeURIComponent((req.url || '/').split('?')[0])
  } catch (e) {
    res.writeHead(400)
    return res.end('bad request')
  }
  if (PROXY_PREFIX.some((p) => url === p || url.startsWith(p + '/'))) {
    return proxy(req, res, url)
  }
  const rel = url === '/' ? 'index.html' : url.replace(/^\/+/, '')
  const filePath = resolve(join(DIST, rel))
  if (filePath !== DIST && !filePath.startsWith(DIST + sep)) {
    res.writeHead(403, { 'content-type': 'text/plain; charset=utf-8' })
    return res.end('403 越出站点根目录')
  }
  const looksLikeFile = /\.[A-Za-z0-9]{1,6}$/.test(filePath)
  // 带扩展名却不存在 -> 真 404；无扩展名（前端路由）-> 回退 index.html，交给 Vue Router
  serveFile(res, filePath, !looksLikeFile)
})

server.listen(PORT, HOST, () => {
  console.log('[serve-dist] 静态产物目录：' + DIST)
  console.log('[serve-dist] 监听 http://' + HOST + ':' + PORT + '，/api 与 /uploads 反代到 ' + API)
})
