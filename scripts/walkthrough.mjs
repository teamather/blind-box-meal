// 菜品盲盒点餐系统 · 端到端验收走查（Node 版，UTF-8 安全）
// 前置：后端 8080 已启动、MySQL 已初始化。运行：node scripts/walkthrough.mjs
const BASE = 'http://localhost:8080'
const DEMO_PASSWORD = process.env.DEMO_PASSWORD || ''
if (!DEMO_PASSWORD) {
  console.error('请先设置环境变量 DEMO_PASSWORD（与 data.sql 演示账号口令一致）再运行走查脚本。')
  process.exit(1)
}

const results = []
let no = 0

function test(name, cond, detail = '') {
  no++
  const tag = cond ? 'PASS' : 'FAIL'
  results.push({ no, name, tag, detail })
  console.log(`[${tag}] #${no} ${name} ${detail}`)
}

async function api(method, path, body, token) {
  const headers = {}
  if (token) headers.Authorization = `Bearer ${token}`
  let payload
  if (body !== undefined) {
    headers['Content-Type'] = 'application/json'
    payload = JSON.stringify(body)
  }
  const res = await fetch(BASE + path, { method, headers, body: payload, signal: AbortSignal.timeout(15000) })
  const text = await res.text()
  let json = null
  try { json = JSON.parse(text) } catch { json = null }
  if (!res.ok && json === null) return { ok: false, status: res.status, msg: text.slice(0, 200), code: null, data: null }
  return { ok: res.ok, status: res.status, code: json ? json.code : null, msg: json ? json.msg : '', data: json ? json.data : null }
}

async function login(user, pass) {
  const r = await api('POST', '/api/auth/login', { username: user, password: pass })
  return r.code === 0 ? r.data.token : null
}

// 把实体(tabooTags 为 JSON 字符串)转成 DishRequest 请求体
function dishBody(d, onSale) {
  let tags = []
  if (d.tabooTags && d.tabooTags !== '[]') tags = JSON.parse(d.tabooTags)
  return { name: d.name, price: d.price, image: d.image, stock: d.stock, tabooTags: tags, onSale }
}

console.log('========== 验收清单 1：登录与浏览 ==========')
const tokenTest = await login('test', DEMO_PASSWORD)
test('顾客 test 登录成功拿到 token', !!tokenTest)
const badLogin = await api('POST', '/api/auth/login', { username: 'test', password: 'wrong' })
test('错误密码登录被拒', badLogin.code === 1)

let r = await api('GET', '/api/shops', undefined, tokenTest)
const shops = r.data
const shopList = Array.isArray(shops) ? shops : []
test('店铺列表非空且数量与接口返回一致', shopList.length > 0 && shopList.length === (Array.isArray(r.data) ? r.data.length : -1))
test('店铺列表无重复且字段完整', shopList.length > 0
  && new Set(shopList.map(s => s.id)).size === shopList.length
  && new Set(shopList.map(s => s.name)).size === shopList.length
  && shopList.every(s => s.id != null && !!s.name && Array.isArray(s.tiers)))
const shop1 = shops.find(s => s.name === '川味小厨')
test('店铺列表含档位与均价字段', !!shop1 && Array.isArray(shop1.tiers) && shop1.tiers.length >= 3 && shop1.avgRating !== undefined)

r = await api('GET', '/api/shops/1', undefined, tokenTest)
const detail1 = r.data
const tier19 = (detail1.tiers || []).find(t => String(t.title).includes('19.9'))
test('店铺详情含 19.9 双菜档位', !!tier19 && tier19.dishCount === 2)
test('店铺详情含在售菜品与忌口标签数组', Array.isArray(detail1.dishes) && detail1.dishes.length >= 8 && Array.isArray(detail1.dishes[0].tabooTags))

console.log('========== 验收清单 2：忌口排除 ==========')
const spicyFree = detail1.dishes.filter(d => !d.tabooTags.includes('辣'))
let orderSpicy = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier19.id, taboos: ['辣'] }, tokenTest)
test('勾选忌口"辣"后仍可创建 2 道菜档位订单', orderSpicy.code === 0)
const spicyOrderId = orderSpicy.data.id

console.log('========== 验收清单 3：支付（出餐算法/扣库存/不泄露） ==========')
const stockBefore = {}
for (const d of detail1.dishes) stockBefore[d.id] = d.stock
const payRes = await api('POST', `/api/orders/${spicyOrderId}/pay`, undefined, tokenTest)
test('模拟支付成功，状态 待接单(to_accept)', payRes.code === 0 && payRes.data.status === 'to_accept')
test('pay 响应不含菜品快照(盲盒保密)', Array.isArray(payRes.data.dishes) && payRes.data.dishes.length === 0)
r = await api('GET', '/api/orders?status=to_accept', undefined, tokenTest)
const lp = (r.data || []).find(o => o.id === spicyOrderId)
test('支付后订单列表不返回 dishes(保密约束)', lp && lp.dishes.length === 0)
r = await api('GET', `/api/orders/${spicyOrderId}`, undefined, tokenTest)
test('支付后订单详情不返回 dishes(核心保密约束)', r.data.dishes.length === 0 && r.data.pickupCode === '')

console.log('========== 验收清单 4：开盒揭晓 ==========')
const revealRes = await api('POST', `/api/orders/${spicyOrderId}/reveal`, undefined, tokenTest)
const revealedDishes = revealRes.data.dishes
test('开盒返回 2 道菜且状态 revealed', revealRes.code === 0 && revealedDishes.length === 2 && revealRes.data.status === 'revealed')
test('取餐码为 6 位数字', /^\d{6}$/.test(revealRes.data.pickupCode))
const allowedNames = new Set(spicyFree.map(d => d.name))
const tabooViolation = revealedDishes.filter(d => !allowedNames.has(d.name))
test('忌口"辣"被排除：抽中菜品均不含辣标签', tabooViolation.length === 0)
for (const d of revealedDishes) {
  r = await api('GET', '/api/shops/1', undefined, tokenTest)
  const after = r.data.dishes.find(x => x.id === d.id)
  test(`扣库存: ${d.name} 库存 -1`, stockBefore[d.id] === after.stock + 1)
}
r = await api('GET', `/api/orders/${spicyOrderId}`, undefined, tokenTest)
test('开盒后详情返回菜品与取餐码', r.data.dishes.length === 2 && r.data.pickupCode === revealRes.data.pickupCode)

console.log('========== 验收清单 5/7：商家核销与重复核销 ==========')
const tokenShop1 = await login('shop1', DEMO_PASSWORD)
let v = await api('POST', '/api/merchant/verify', { pickup_code: '000000' }, tokenShop1)
test('无效取餐码核销被拒', v.code === 1)
v = await api('POST', '/api/merchant/verify', { pickup_code: revealRes.data.pickupCode }, tokenShop1)
test('核销成功，订单变 done', v.code === 0 && v.data.status === 'done')
v = await api('POST', '/api/merchant/verify', { pickup_code: revealRes.data.pickupCode }, tokenShop1)
test('同一取餐码重复核销被拒(已核销)', v.code === 1 && v.msg.includes('已核销'))
const tokenShop2 = await login('shop2', DEMO_PASSWORD)
v = await api('POST', '/api/merchant/verify', { pickup_code: revealRes.data.pickupCode }, tokenShop2)
test('跨店核销被拒(非本店订单)', v.code === 1)

r = await api('GET', '/api/merchant/orders', undefined, tokenShop1)
const codeLeak = (r.data || []).some(o => o.pickupCode)
test('商家订单列表不暴露取餐码(仅顾客持有)', Array.isArray(r.data) && r.data.length >= 1 && !codeLeak)
const merchantDishLeak = (r.data || []).some(o => !['revealed', 'done'].includes(o.status) && Array.isArray(o.dishes) && o.dishes.length > 0)
const merchantDishCountOk = (r.data || []).every(o => o.tierDishCount >= 1)
test('商家订单列表未开启订单只给道数不暴露菜品', (r.data || []).length >= 1 && !merchantDishLeak && merchantDishCountOk)

console.log('========== 验收清单 6：评价与重复评价 ==========')
let rev = await api('POST', `/api/orders/${spicyOrderId}/review`, { rating: 5, content: '盲盒体验超棒，番茄炒蛋绝了！', images: [] }, tokenTest)
test('订单评价提交成功', rev.code === 0)
rev = await api('POST', `/api/orders/${spicyOrderId}/review`, { rating: 4, content: '再评一次' }, tokenTest)
test('重复评价被拒', rev.code === 1 && rev.msg.includes('已评价'))
r = await api('GET', '/api/shops/1', undefined, tokenTest)
const rev0 = r.data.reviews[0]
test('店铺详情展示评价(昵称/星级/内容)', r.data.reviews.length >= 1 && rev0.nickname === 'Tester' && rev0.rating === 5)
test('店铺均价更新为 5.0', Number(r.data.avgRating) === 5)

console.log('========== 边界：重复开盒 / 状态机拒绝 ==========')
let rep = await api('POST', `/api/orders/${spicyOrderId}/reveal`, undefined, tokenTest)
test('重复开盒被拒', rep.code === 1 && rep.msg.includes('不允许开盒'))
rep = await api('POST', `/api/orders/${spicyOrderId}/pay`, undefined, tokenTest)
test('已支付订单再次支付被拒', rep.code === 1)

console.log('========== 验收清单 8：库存不足拒绝下单 ==========')
r = await api('GET', '/api/merchant/dishes', undefined, tokenShop1)
const dishes1 = r.data
for (const d of dishes1) {
  await api('PUT', `/api/merchant/dishes/${d.id}`, dishBody(d, d.name === '番茄炒蛋' ? 1 : 0), tokenShop1)
}
r = await api('GET', '/api/shops/1', undefined, tokenTest)
test('下架后公示区仅剩 1 道在售菜', r.data.dishes.length === 1 && r.data.dishes[0].name === '番茄炒蛋')
let short = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier19.id, taboos: [] }, tokenTest)
test('仅 1 道在售时下 2 道菜档位被拒(库存不足)', short.code === 1 && short.msg.includes('库存不足'))
for (const d of dishes1) {
  await api('PUT', `/api/merchant/dishes/${d.id}`, dishBody(d, 1), tokenShop1)
}

console.log('========== 边界：档位下架、取消、权限 ==========')
const tier1 = detail1.tiers.find(t => String(t.title).includes('9.9'))
const tierBody0 = { title: tier1.title, price: tier1.price, dishCount: tier1.dishCount, description: tier1.description, enabled: 0 }
const tierBody1 = { ...tierBody0, enabled: 1 }
await api('PUT', `/api/merchant/tiers/${tier1.id}`, tierBody0, tokenShop1)
r = await api('GET', '/api/shops/1', undefined, tokenTest)
test('下架档位不再出现在顾客端', !r.data.tiers.some(t => t.id === tier1.id))
let dis = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1.id, taboos: [] }, tokenTest)
test('对下架档位下单被拒', dis.code === 1 && dis.msg.includes('下架'))
await api('PUT', `/api/merchant/tiers/${tier1.id}`, tierBody1, tokenShop1)

let tmp = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1.id, taboos: [] }, tokenTest)
test('创建 9.9 单菜订单(pending，不泄露菜品)', tmp.code === 0 && tmp.data.status === 'pending' && tmp.data.dishes.length === 0)
let c = await api('POST', `/api/orders/${tmp.data.id}/cancel`, undefined, tokenTest)
test('取消待支付订单成功', c.code === 0)
c = await api('POST', `/api/orders/${tmp.data.id}/cancel`, undefined, tokenTest)
test('重复取消被拒', c.code === 1)
c = await api('POST', `/api/orders/${tmp.data.id}/pay`, undefined, tokenTest)
test('支付已取消订单被拒', c.code === 1)

let guard = await api('GET', '/api/orders', undefined, tokenShop1)
test('商家访问顾客接口被拒', guard.code === 1 && guard.msg.includes('无权限'))
guard = await api('GET', '/api/merchant/orders', undefined, tokenTest)
test('顾客访问商家接口被拒', guard.code === 1 && guard.msg.includes('无权限'))
guard = await api('GET', '/api/orders')
test('未登录访问受保护接口返回 401', guard.status === 401)

let reg = await api('POST', '/api/auth/register', { username: 'test', password: 'x', nickname: 'x' })
test('重复用户名注册被拒', reg.code === 1)
reg = await api('POST', '/api/auth/register', { username: 'demo_user', password: DEMO_PASSWORD, nickname: '演示用户' })
test('新用户注册成功', reg.code === 0)
test('新用户可登录', !!(await login('demo_user', DEMO_PASSWORD)))

console.log('========== 验收清单 9：营业统计一致性 ==========')
r = await api('GET', '/api/merchant/stats', undefined, tokenShop1)
const stats = r.data
test('统计含今日订单数/营业额/累计/均分', stats.todayOrderCount !== undefined && stats.todayRevenue !== undefined && stats.totalOrderCount !== undefined && stats.avgRating !== undefined)
test('今日订单数与核销操作一致(>=1)', stats.todayOrderCount >= 1)
test('评价均分 = 5.0', Number(stats.avgRating) === 5)
const tierSum = stats.tierStats.reduce((s, t) => s + t.count, 0)
test('档位销量统计与累计订单一致', tierSum === stats.totalOrderCount)

console.log('========== 图片上传与静态资源 ==========')
const fd = new FormData()
fd.append('file', new Blob([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])], { type: 'image/png' }), 'a.png')
const upRes = await fetch(BASE + '/api/upload', { method: 'POST', headers: { Authorization: `Bearer ${tokenShop1}` }, body: fd, signal: AbortSignal.timeout(15000) })
const upJson = await upRes.json()
test('图片上传返回 url', upJson.code === 0 && /\/uploads\//.test(upJson.data.url))
const imgFetch = await fetch(BASE + upJson.data.url, { signal: AbortSignal.timeout(15000) })
test('上传图片可静态访问(200)', imgFetch.status === 200)
const seedFetch = await fetch(BASE + '/uploads/seed/d1.svg', { signal: AbortSignal.timeout(15000) })
test('内置菜品占位图可访问(200)', seedFetch.status === 200)

console.log('========== 管理员：创建并管理各类角色 ==========')
const tokenAdmin = await login('admin', DEMO_PASSWORD)
test('管理员 admin 登录成功', !!tokenAdmin)
let ar = await api('GET', '/api/admin/users', undefined, tokenAdmin)
test('管理员可列出全部用户(>=4)', Array.isArray(ar.data) && ar.data.length >= 4)
test('用户列表不含密码字段', ar.data[0] && ar.data[0].password === undefined)

let g = await api('GET', '/api/admin/users', undefined, tokenTest)
test('顾客访问管理员接口被拒', g.code === 1 && g.msg.includes('无权限'))
g = await api('GET', '/api/admin/users', undefined, tokenShop1)
test('商家访问管理员接口被拒', g.code === 1 && g.msg.includes('无权限'))

let cu = await api('POST', '/api/admin/users', { username: 'newcust', password: DEMO_PASSWORD, nickname: '新顾客', role: 'customer' }, tokenAdmin)
test('管理员创建顾客成功', cu.code === 0 && cu.data.role === 'customer')
cu = await api('POST', '/api/admin/users', { username: 'newcust', password: DEMO_PASSWORD, role: 'customer' }, tokenAdmin)
test('创建重复用户名被拒', cu.code === 1)

cu = await api('POST', '/api/admin/users', { username: 'newshop', password: DEMO_PASSWORD, nickname: '新商家', role: 'merchant', shopName: '老街烧烤', shopAddress: '烧烤街 3 号' }, tokenAdmin)
test('管理员创建商家成功且自动建店铺', cu.code === 0 && cu.data.shop === '老街烧烤')
const nsId = cu.data.id
cu = await api('POST', '/api/admin/users', { username: 'noshop', password: DEMO_PASSWORD, role: 'merchant' }, tokenAdmin)
test('创建商家缺店铺名被拒', cu.code === 1 && cu.msg.includes('店铺'))
const tokenNewShop = await login('newshop', DEMO_PASSWORD)
const nsDishes = await api('GET', '/api/merchant/dishes', undefined, tokenNewShop)
test('新商家登录后可用商家接口(店铺已绑定)', !!tokenNewShop && nsDishes.code === 0 && Array.isArray(nsDishes.data))

cu = await api('POST', '/api/admin/users', { username: 'admin2', password: DEMO_PASSWORD, nickname: '管理员二号', role: 'admin' }, tokenAdmin)
test('管理员可创建管理员账号', cu.code === 0)
const admin2Id = cu.data.id

const adminRow = ar.data.find(u => u.username === 'admin')
g = await api('PUT', `/api/admin/users/${adminRow.id}`, { nickname: adminRow.nickname, role: 'admin', status: 0 }, tokenAdmin)
test('管理员不能禁用自己', g.code === 1 && g.msg.includes('自己'))
g = await api('PUT', `/api/admin/users/${adminRow.id}`, { nickname: adminRow.nickname, role: 'customer' }, tokenAdmin)
test('管理员不能修改自己的角色', g.code === 1 && g.msg.includes('自己'))
g = await api('DELETE', `/api/admin/users/${adminRow.id}`, undefined, tokenAdmin)
test('管理员不能删除自己', g.code === 1 && g.msg.includes('自己'))

g = await api('DELETE', `/api/admin/users/${nsId}`, undefined, tokenAdmin)
test('删除绑定店铺的商家被拒(建议禁用)', g.code === 1 && (g.msg.includes('店铺') || g.msg.includes('禁用')))
const testRow = ar.data.find(u => u.username === 'test')
g = await api('DELETE', `/api/admin/users/${testRow.id}`, undefined, tokenAdmin)
test('删除有订单/评价的顾客被拒(建议禁用)', g.code === 1)

cu = await api('POST', '/api/admin/users', { username: 'banned', password: DEMO_PASSWORD, role: 'customer' }, tokenAdmin)
const bannedId = cu.data.id
const tokenBanned = await login('banned', DEMO_PASSWORD)
g = await api('PUT', `/api/admin/users/${bannedId}`, { nickname: '', role: 'customer', status: 0 }, tokenAdmin)
test('管理员可禁用账号', g.code === 0 && g.data.status === 0)
const bannedLogin = await api('POST', '/api/auth/login', { username: 'banned', password: DEMO_PASSWORD })
test('被禁用账号登录被拒', bannedLogin.code === 1 && bannedLogin.msg.includes('禁用'))
const bannedProfile = await api('GET', '/api/auth/profile', undefined, tokenBanned)
test('被禁用账号旧 token 失效(401)', bannedProfile.status === 401)
g = await api('PUT', `/api/admin/users/${bannedId}`, { nickname: '', role: 'customer', status: 1 }, tokenAdmin)
test('管理员可重新启用账号', g.code === 0 && g.data.status === 1)

g = await api('PUT', `/api/admin/users/${nsId}`, { nickname: '新商家', role: 'merchant', shopName: '老街烧烤总店' }, tokenAdmin)
test('编辑商家可同步店铺名称', g.code === 0 && g.data.shop === '老街烧烤总店')
g = await api('PUT', `/api/admin/users/${nsId}`, { nickname: '新商家', role: 'customer' }, tokenAdmin)
test('绑定店铺的商家不能直接改角色', g.code === 1)

g = await api('DELETE', `/api/admin/users/${bannedId}`, undefined, tokenAdmin)
test('删除无业务数据账号成功', g.code === 0)
g = await api('PUT', `/api/admin/users/${admin2Id}`, { nickname: '管理员二号', role: 'admin', status: 0 }, tokenAdmin)
test('禁用其它管理员(仍有可用管理员)允许', g.code === 0)
g = await api('DELETE', `/api/admin/users/${admin2Id}`, undefined, tokenAdmin)
test('删除已禁用管理员成功', g.code === 0)

console.log('========== 订单取消模块：新状态机与取消/退款/售后 ==========')
// 用独立顾客 demo_user 做取消风控测试，避免影响主账号
const tokenU = await login('demo_user', DEMO_PASSWORD)
const tokenS = tokenShop1
const tier1b = (await api('GET', '/api/shops/1', undefined, tokenU)).data.tiers.find(t => String(t.title).includes('9.9'))

// S0：待支付直接取消（无退款）
async function od2Total(order) { return (await api('GET', `/api/orders/${order.data.id}`, undefined, tokenU)).data.totalPrice }
let o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
let oc = await api('POST', `/api/orders/${o.data.id}/cancel`, undefined, tokenU)
let od = await api('GET', `/api/orders/${o.data.id}`, undefined, tokenU)
test('待支付订单直接取消（无退款）', o.code === 0 && oc.code === 0 && od.data.status === 'cancelled' && Number(od.data.refundAmount) === 0 && od.data.cancelSide === 'customer')

// S1：待接单顾客直接取消 → 全额退款
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
oc = await api('POST', `/api/orders/${o.data.id}/cancel`, undefined, tokenU)
od = await api('GET', `/api/orders/${o.data.id}`, undefined, tokenU)
test('待接单顾客取消 → 全额退款', oc.code === 0 && od.data.status === 'cancelled' && Number(od.data.refundAmount) === Number(od.data.totalPrice))
oc = await api('POST', `/api/orders/${o.data.id}/cancel`, undefined, tokenU)
test('已取消订单重复取消被拒', oc.code === 1)

// S2：商家拒单（待接单）→ 商家责任全额退
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
oc = await api('POST', `/api/merchant/orders/${o.data.id}/reject`, undefined, tokenS)
od = await api('GET', `/api/orders/${o.data.id}`, undefined, tokenU)
test('商家拒单 → 商家责任全额退', oc.code === 0 && od.data.cancelSide === 'merchant' && od.data.liability === 'merchant' && Number(od.data.refundAmount) === Number(od.data.totalPrice))

// S3：售后链路（盲盒开后不可取消，仅售后；管理员审批）
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
await api('POST', `/api/merchant/orders/${o.data.id}/accept`, undefined, tokenS)
let rv = await api('POST', `/api/orders/${o.data.id}/reveal`, undefined, tokenU)
test('备餐中顾客可开盒（盲盒开启）', rv.code === 0 && rv.data.status === 'revealed')
oc = await api('POST', `/api/orders/${o.data.id}/cancel`, undefined, tokenU)
test('盲盒已开启后不可取消（仅售后）', oc.code === 1 && oc.msg.includes('售后'))
const vfy = await api('POST', '/api/merchant/verify', { pickup_code: rv.data.pickupCode }, tokenS)
test('商家核销 → 已完成', vfy.code === 0 && vfy.data.status === 'done')
let as = await api('POST', `/api/orders/${o.data.id}/after-sale`, { reason: '质量问题', description: '菜品有异物' }, tokenU)
test('已完成订单可申请售后', as.code === 0)
as = await api('POST', `/api/orders/${o.data.id}/after-sale`, { reason: '质量问题' }, tokenU)
test('重复申请售后被拒', as.code === 1)
let asList = await api('GET', '/api/admin/after-sales', undefined, tokenAdmin)
const asRow = asList.data.find(a => a.orderId === o.data.id)
test('管理员可见售后申请', !!asRow && asRow.status === 'pending')
const handled = await api('POST', `/api/admin/after-sales/${asRow.id}/handle`, { approve: true, refundAmount: Number(await od2Total(o)) }, tokenAdmin)
test('管理员审批售后退款(全额)', handled.code === 0)
asList = await api('GET', '/api/admin/after-sales', undefined, tokenAdmin)
test('售后状态更新为 approved', asList.data.find(a => a.orderId === o.data.id)?.status === 'approved')
od = await api('GET', `/api/orders/${o.data.id}`, undefined, tokenU)
test('售后退款写入订单(refundAmount=实付)', Number(od.data.refundAmount) === Number(od.data.totalPrice))
const logs = (await api('GET', '/api/admin/logs', undefined, tokenAdmin)).data
test('操作日志记录售后处理', logs.some(l => l.action === 'AFTER_SALE_APPROVE' && l.orderId === o.data.id))

// S4：管理员强制取消（盲盒未开，判定商家责任）
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
let fc = await api('POST', `/api/admin/orders/${o.data.id}/force-cancel`, { liability: 'merchant', reason: '商家爆单无法履约' }, tokenAdmin)
od = await api('GET', `/api/orders/${o.data.id}`, undefined, tokenU)
test('管理员强制取消(商家责任) → 全额退+5元券', fc.code === 0 && od.data.cancelSide === 'admin' && od.data.liability === 'merchant' && Number(od.data.compensation) === 5)
fc = await api('POST', `/api/orders/${o.data.id}/cancel`, undefined, tokenU)
test('已强制取消订单顾客不可再取消', fc.code === 1)

// S5：盲盒开启后管理员也不可强制取消（走售后）
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
await api('POST', `/api/merchant/orders/${o.data.id}/accept`, undefined, tokenS)
await api('POST', `/api/orders/${o.data.id}/reveal`, undefined, tokenU)
fc = await api('POST', `/api/admin/orders/${o.data.id}/force-cancel`, { liability: 'system', reason: '' }, tokenAdmin)
test('盲盒开启后管理员强制取消被拒(引导售后)', fc.code === 1)

// S6：备餐中商家主动取消 → 商家责任全额退 + 5元券（商家主动取消计数+1）
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
await api('POST', `/api/merchant/orders/${o.data.id}/accept`, undefined, tokenS)
oc = await api('POST', `/api/merchant/orders/${o.data.id}/cancel`, undefined, tokenS)
od = await api('GET', `/api/orders/${o.data.id}`, undefined, tokenU)
test('备餐中商家主动取消 → 全额退+5元券', oc.code === 0 && od.data.cancelSide === 'merchant' && Number(od.data.compensation) === 5 && Number(od.data.refundAmount) === Number(od.data.totalPrice))

// S8：申请取消被商家拒绝 → 回到备餐中，仍可开盒
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
await api('POST', `/api/merchant/orders/${o.data.id}/accept`, undefined, tokenS)
await api('POST', `/api/orders/${o.data.id}/cancel-request`, undefined, tokenU)
oc = await api('POST', `/api/merchant/orders/${o.data.id}/cancel-request/respond?agree=false`, undefined, tokenS)
od = await api('GET', `/api/orders/${o.data.id}`, undefined, tokenU)
test('商家拒绝取消申请 → 订单回备餐中', oc.code === 0 && od.data.status === 'preparing')
rv = await api('POST', `/api/orders/${o.data.id}/reveal`, undefined, tokenU)
test('拒绝后仍可开盒', rv.code === 0 && rv.data.status === 'revealed')

// S9/S10：商家每日主动取消风控（拒单+主动取消累计≥3 后拒绝）
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
oc = await api('POST', `/api/merchant/orders/${o.data.id}/reject`, undefined, tokenS)
test('商家第3次主动操作(拒单)仍允许', oc.code === 0)
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
oc = await api('POST', `/api/merchant/orders/${o.data.id}/reject`, undefined, tokenS)
test('商家主动取消超限(第4次)被风控拦截', oc.code === 1 && oc.msg.includes('风控'))
await api('POST', `/api/admin/orders/${o.data.id}/force-cancel`, { liability: 'system', reason: '风控测试清理' }, tokenAdmin) // 清理遗留订单（不计入顾客/商家取消计数）

// S7：备餐中顾客申请取消 → 商家同意 → 顾客责任退90%（顾客第 3 次取消）
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
await api('POST', `/api/orders/${o.data.id}/pay`, undefined, tokenU)
await api('POST', `/api/merchant/orders/${o.data.id}/accept`, undefined, tokenS)
oc = await api('POST', `/api/orders/${o.data.id}/cancel-request`, undefined, tokenU)
od = await api('GET', `/api/orders/${o.data.id}`, undefined, tokenU)
test('备餐中申请取消 → 取消申请中(cancel_pending)', oc.code === 0 && od.data.status === 'cancel_pending')
oc = await api('POST', `/api/orders/${o.data.id}/cancel-request`, undefined, tokenU)
test('重复申请取消被拒', oc.code === 1)
oc = await api('POST', `/api/merchant/orders/${o.data.id}/cancel-request/respond?agree=true`, undefined, tokenS)
od = await api('GET', `/api/orders/${o.data.id}`, undefined, tokenU)
const expect90 = Math.round(Number(od.data.totalPrice) * 0.9 * 100) / 100
test('商家同意 → 顾客责任退90%(扣10%违约金)', oc.code === 0 && od.data.liability === 'customer' && Number(od.data.refundAmount) === expect90)

// S11：顾客当日取消 ≥3 后禁止下单
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenU)
test('顾客第3次取消后下单被风控拦截', o.code === 1 && o.msg.includes('当日不能再下单'))

// 补充：系统权限隔离——顾客不能调商家取消接口
o = await api('POST', '/api/orders', { shop_id: 1, tier_id: tier1b.id, taboos: [] }, tokenTest)
oc = await api('POST', `/api/merchant/orders/${o.data.id}/reject`, undefined, tokenTest)
test('顾客调用商家拒单接口被拒(权限隔离)', oc.code === 1 && oc.msg.includes('无权限'))

console.log('')
console.log('================ 汇总 =================')
const fails = results.filter(x => x.tag === 'FAIL')
console.log(`共 ${results.length} 项：PASS ${results.length - fails.length} / FAIL ${fails.length}`)
if (fails.length) console.table(fails.map(f => ({ no: f.no, name: f.name })))
process.exit(fails.length ? 1 : 0)
