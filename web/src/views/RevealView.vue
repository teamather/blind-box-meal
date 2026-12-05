<template>
  <AppShell
    title="开盒揭晓"
    :subtitle="subtitleText"
    tag="顾客端"
    :nav="railNav"
  >
    <template #actions>
      <button class="bb-icon-btn" type="button" title="我的订单" aria-label="我的订单" @click="router.push('/orders')">
        <BbIcon name="arrow-left" />
      </button>
    </template>

    <!-- 加载中 -->
    <section v-if="state === 'loading'" class="bb-card">
      <el-skeleton :rows="4" animated />
    </section>

    <!-- 多个待开盒订单：列出让用户自己选 -->
    <section v-else-if="state === 'list'" class="bb-card">
      <div class="bb-card-head">
        <h3 class="bb-card-title">待开盒订单</h3>
        <span class="bb-card-hint">共 {{ pendingOrders.length }} 盒待揭晓，选一个开</span>
      </div>
      <div class="pick-list">
        <button
          v-for="(item, i) in pendingOrders"
          :key="item.id"
          type="button"
          class="pick-item"
          :style="{ animationDelay: i * 0.06 + 's' }"
          @click="selectOrder(item)"
        >
          <span class="pick-ico"><BbIcon name="gift" size="lg" /></span>
          <span class="pick-main">
            <span class="pick-title">{{ item.shopName || '盲盒订单' }}</span>
            <span class="pick-sub">
              {{ item.tierTitle || '盲盒档位' }} · 共 {{ item.tierDishCount }} 道 · {{ formatTime(item.paidAt) }}
            </span>
          </span>
          <span class="pick-side">
            <span class="bb-price">¥{{ item.totalPrice }}</span>
            <span class="pick-chip">{{ item.status === 'preparing' ? '备餐中' : '待接单' }}</span>
          </span>
          <BbIcon name="chevron-right" class="pick-arrow" />
        </button>
      </div>
    </section>

    <!-- 待开盒：长按蓄力 → 炸开 -->
    <section v-else-if="state === 'box'" class="box-stage">
      <RevealBox
        :pending="pendingReveal"
        @complete="onBoxBreak"
        @charge-start="charging = true"
        @cancel="charging = false"
      />
      <p class="box-hint" :class="{ 'is-dim': charging }">
        <strong>按住礼盒不放</strong>，蓄满就会炸开<span class="kbd-hint"> · 键盘可用空格键</span>
      </p>
      <p class="box-sub" :class="{ 'is-dim': charging }">支付已完成，砸开后即可看到随机菜品与取餐码</p>
    </section>

    <!-- 揭晓结果 -->
    <section v-else-if="state === 'result'" class="result-stage">
      <div class="reveal-hero">
        <div class="reveal-hero-top">
          <span class="reveal-hero-label">恭喜开出</span>
          <div class="reveal-hero-count">{{ dishes.length }} <small>道菜</small></div>
        </div>
        <p v-if="savedMoney >= 0" class="reveal-hero-sub">
          盲盒价 ¥{{ totalPrice }} · 单点合计 ¥{{ singleTotal }} · 为你省下 ¥{{ savedMoney }}
        </p>
        <p v-else class="reveal-hero-sub">本次盲盒共 {{ dishes.length }} 道菜</p>
      </div>

      <div class="bb-card result-card">
        <div class="bb-card-head">
          <h3 class="bb-card-title">本盒菜品明细</h3>
          <span class="bb-card-hint">单点参考价合计 ¥{{ singleTotal }}</span>
        </div>
        <div class="dishes-list">
          <div
            v-for="(dish, index) in dishes"
            :key="dish.id"
            class="reveal-dish-card"
            :style="{ animationDelay: 0.12 + index * 0.075 + 's' }"
          >
            <div class="reveal-dish-img bb-img-placeholder">[图片]</div>
            <div class="reveal-dish-info">
              <div class="reveal-dish-name">{{ dish.name }}</div>
              <div class="reveal-dish-price">单点 <span class="bb-price">¥{{ dish.price }}</span></div>
            </div>
          </div>
        </div>
        <div class="reveal-sum">
          <span class="reveal-sum-item">单点合计<b class="bb-mono">¥{{ singleTotal }}</b></span>
          <span class="reveal-sum-item">盲盒价<b class="bb-price">¥{{ totalPrice }}</b></span>
          <span v-if="savedMoney >= 0" class="reveal-sum-item reveal-save">省下<b>¥{{ savedMoney }}</b></span>
        </div>
      </div>

      <div class="pickup-card">
        <div class="pickup-card-head">
          <BbIcon name="ticket" />
          <span>取餐码 · 到店核销</span>
        </div>
        <div class="pickup-code" :aria-label="`取餐码 ${pickupCode}`">
          <span v-for="(ch, i) in displayCode.split('')" :key="i" class="pickup-digit">{{ ch }}</span>
        </div>
        <p class="pickup-tip">请到店出示取餐码，由商家输入后完成核销</p>
      </div>

      <el-button type="primary" size="large" round class="result-btn" @click="router.push('/orders')">查看我的订单</el-button>
    </section>

    <!-- 异常状态提示 -->
    <section v-else class="bb-card">
      <el-empty :description="notice">
        <el-button type="primary" round @click="router.push('/orders')">去我的订单</el-button>
      </el-empty>
    </section>

    <!-- 右侧信息栏 -->
    <template #side>
      <div class="bb-profile">
        <span class="bb-avatar">{{ displayName.slice(0, 1) }}</span>
        <div class="bb-profile-meta">
          <span class="bb-profile-name">{{ displayName }}</span>
          <span class="bb-profile-sub">顾客 · 到店自取</span>
        </div>
      </div>

      <div class="bb-metricbar">
        <div class="bb-metric">
          <span class="bb-metric-label">盒内道数</span>
          <span class="bb-metric-value">{{ dishes.length }}<small>道</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">盲盒价</span>
          <span class="bb-metric-value">¥{{ totalPrice }}</span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">单点合计</span>
          <span class="bb-metric-value">¥{{ singleTotal }}</span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">省下</span>
          <span class="bb-metric-value">{{ savedMoney >= 0 ? `¥${savedMoney}` : '—' }}</span>
        </div>
      </div>

      <div class="bb-focus">
        <div class="bb-focus-head">
          <span class="bb-focus-ico"><BbIcon name="box" /></span>
          <span class="bb-focus-title">当前开盒订单</span>
          <span class="bb-chip" :class="stateChip.cls">{{ stateChip.text }}</span>
        </div>
        <div class="bb-focus-row"><BbIcon name="key" />订单 #{{ orderId || '—' }}</div>
        <div class="bb-focus-row"><BbIcon name="clock" />{{ stateHint }}</div>
      </div>

      <div class="bb-promo">
        <h4>取餐码只在开盒后出现</h4>
        <p>支付完成到开盒之前不返回菜品与取餐码；开盒后凭 6 位取餐码到店，由商家输入核销完成订单。</p>
      </div>
    </template>
  </AppShell>
</template>

<script setup>
import { ref, onMounted, computed, nextTick, onBeforeUnmount } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import api from '../api'
import { useUserStore } from '../store/user'
import AppShell from '../components/AppShell.vue'
import BbIcon from '../components/BbIcon.vue'
import RevealBox from '../components/RevealBox.vue'
import * as sfx from '../lib/sfx'
import * as haptics from '../lib/haptics'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const orderId = ref(Number(route.query.order_id) || 0)

// loading / list / box / result / notice
const state = ref('loading')
const pendingOrders = ref([])
const notice = ref('')
const pendingReveal = ref(false)
const charging = ref(false)
const dishes = ref([])
const pickupCode = ref('')
const displayCode = ref('')
const totalPrice = ref(0)

const singleTotal = computed(() => dishes.value.reduce((sum, d) => sum + Number(d.price || 0), 0))
const savedMoney = computed(() => (singleTotal.value - Number(totalPrice.value || 0)).toFixed(2))

const railNav = [
  { to: '/', label: '首页', icon: 'grid' },
  { to: '/orders', label: '我的订单', icon: 'list' },
  { to: '/reveal', label: '开盒揭晓', icon: 'box' }
]

const displayName = computed(() => userStore.user?.nickname || userStore.user?.username || '食客')

const STATE_META = {
  loading: { text: '加载中', cls: 'bb-chip--gray', hint: '正在获取订单状态' },
  list: { text: '待选择', cls: 'bb-chip--violet', hint: '有多盒待开，选一个揭晓' },
  box: { text: '待开盒', cls: 'bb-chip--violet', hint: '长按礼盒蓄满即可炸开' },
  result: { text: '已揭晓', cls: 'bb-chip--green', hint: '凭取餐码到店核销' },
  notice: { text: '需处理', cls: 'bb-chip--amber', hint: '该订单暂不可开盒' }
}
const stateChip = computed(() => STATE_META[state.value] || STATE_META.loading)
const stateHint = computed(() => stateChip.value.hint)
const subtitleText = computed(() => {
  if (state.value === 'result') return '本盒已揭晓，凭 6 位取餐码到店核销取餐'
  if (state.value === 'box') return '按住礼盒蓄满，砸开即见菜品'
  if (state.value === 'list') return `你有 ${pendingOrders.value.length} 盒已支付待开，选一盒揭晓`
  if (state.value === 'notice') return notice.value || '订单状态异常'
  return '正在获取订单状态'
})

onMounted(async () => {
  if (!orderId.value) {
    await loadPendingOrders()
    return
  }
  await loadOrderState()
})

onBeforeUnmount(() => {
  cancelAnimationFrame(rollTimer)
})

/** 无 order_id 进入时：拉全部订单，筛出「已支付、盲盒未开」的订单 */
async function loadPendingOrders() {
  state.value = 'loading'
  try {
    const list = await api.get('/orders')
    const candidates = (list || []).filter((o) => o.status === 'to_accept' || o.status === 'preparing')
    if (candidates.length === 0) {
      notice.value = '暂无待开盒的订单，先去下一单盲盒吧'
      state.value = 'notice'
      return
    }
    if (candidates.length === 1) {
      await enterOrder(candidates[0])
      return
    }
    pendingOrders.value = candidates
    state.value = 'list'
  } catch (e) {
    console.error(e)
    notice.value = '订单加载失败，请稍后重试'
    state.value = 'notice'
  }
}

function selectOrder(item) {
  enterOrder(item)
}

/** 进入某一单的开盒页：地址栏同步 order_id，刷新后仍定位到这一单 */
async function enterOrder(item) {
  orderId.value = item.id
  router.replace({ path: '/reveal', query: { order_id: String(item.id) } })
  state.value = 'loading'
  await loadOrderState()
}

function formatTime(value) {
  return value ? new Date(value).toLocaleString() : '—'
}

function applyOrder(order) {
  totalPrice.value = order.totalPrice || 0
  if (order.status === 'to_accept' || order.status === 'preparing') {
    // 已支付、盲盒未开（待接单/备餐中）：展示礼盒，等待长按蓄力
    state.value = 'box'
  } else if (order.status === 'revealed' || order.status === 'done') {
    // 已开盒/已完成：直接展示结果（重复进入页面不要求再开一次）
    dishes.value = order.dishes || []
    pickupCode.value = order.pickupCode || ''
    enterResultState()
  } else if (order.status === 'pending') {
    notice.value = '订单还未支付，请先完成支付再开盒'
    state.value = 'notice'
  } else if (order.status === 'cancel_pending') {
    notice.value = '已提交取消申请，等待商家响应（5 分钟内未响应将自动取消）'
    state.value = 'notice'
  } else {
    notice.value = '该订单已取消或不存在'
    state.value = 'notice'
  }
}

async function loadOrderState() {
  try {
    const order = await api.get(`/orders/${orderId.value}`)
    applyOrder(order)
  } catch (e) {
    notice.value = '订单加载失败，请稍后重试'
    state.value = 'notice'
  }
}

/** 结果页：滚字 + 收尾音 */
function enterResultState() {
  state.value = 'result'
  nextTick(() => {
    rollCode(pickupCode.value)
    sfx.confirm()
    haptics.success()
  })
}

/* ------------------------------ 取餐码滚字 ------------------------------ */

let rollTimer = 0

function reducedMotion() {
  return typeof window !== 'undefined' && window.matchMedia
    ? window.matchMedia('(prefers-reduced-motion: reduce)').matches
    : false
}

/** 老虎机式滚字：从乱码逐渐定格，逐位停住（每位间隔 110ms） */
function rollCode(finalCode) {
  cancelAnimationFrame(rollTimer)
  const target = String(finalCode || '')
  if (!target) {
    displayCode.value = ''
    return
  }
  if (reducedMotion()) {
    displayCode.value = target
    return
  }
  const chars = target.split('')
  const t0 = performance.now()
  const PER_DIGIT = 110
  const SPIN = 560
  let frame = 0

  const tick = () => {
    const el = performance.now() - t0
    frame += 1
    let out = ''
    let done = true
    for (let i = 0; i < chars.length; i += 1) {
      if (el >= SPIN + i * PER_DIGIT) {
        out += chars[i]
      } else {
        done = false
        out += String((frame * 7 + i * 3) % 10)
      }
    }
    displayCode.value = out
    if (done) {
      displayCode.value = target
      return
    }
    rollTimer = requestAnimationFrame(tick)
  }
  rollTimer = requestAnimationFrame(tick)
}

/* ------------------------------ 开盒 ------------------------------ */

/**
 * 盒子炸开的瞬间触发：立即发请求，并保证动画至少走完 900ms，
 * 让"碎片飞散"和"结果落定"不打架；接口若更慢则显示解析中。
 */
async function onBoxBreak() {
  if (pendingReveal.value) return
  pendingReveal.value = true
  const started = performance.now()
  let res = null
  let failed = null

  try {
    res = await api.post(`/orders/${orderId.value}/reveal`)
  } catch (e) {
    failed = e
  }

  const elapsed = performance.now() - started
  const MIN_MS = 900
  if (elapsed < MIN_MS) {
    await new Promise((resolve) => setTimeout(resolve, MIN_MS - elapsed))
  }
  pendingReveal.value = false

  if (res && res.status === 'cancelled') {
    // 开盒校验没通过（店铺可售菜品不足）：后端已全额退款并结束订单
    notice.value = res.message || '该订单已取消，款项将全额退回'
    state.value = 'notice'
    haptics.error()
    ElMessage.warning(notice.value)
    return
  }

  if (res) {
    dishes.value = res.dishes || []
    pickupCode.value = res.pickupCode || ''
    enterResultState()
    if (res.redrawn) {
      ElMessage.info('部分菜品已售罄，已为你换成同店在售菜品')
    }
    return
  }

  console.error(failed)
  // 请求可能已在服务端成功但响应丢失；回查一次订单状态
  try {
    const order = await api.get(`/orders/${orderId.value}`)
    applyOrder(order)
  } catch (e2) {
    console.error(e2)
    notice.value = '开盒结果获取失败，请到「我的订单」查看'
    state.value = 'notice'
  }
}
</script>

<style scoped>
.box-stage {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 16px;
  padding: 34px 16px 46px;
}

.box-hint {
  margin: 0;
  transition: opacity 0.28s ease, transform 0.28s ease;
  font-size: 13.5px;
  line-height: 20px;
  color: var(--bb-ink-2);
}

.box-hint .kbd-hint {
  color: var(--bb-muted-2);
}

@media (max-width: 640px) {
  .box-hint .kbd-hint {
    display: none;
  }
}

.box-hint strong {
  font-weight: 600;
  color: var(--bb-violet);
}

.box-sub {
  margin: -6px 0 0;
  transition: opacity 0.28s ease, transform 0.28s ease;
  max-width: 360px;
  text-align: center;
  font-size: 12px;
  line-height: 18px;
  color: var(--bb-muted);
}

/* ---------------- 结果页入场 ---------------- */

.box-hint.is-dim,
.box-sub.is-dim {
  opacity: 0;
  transform: translateY(-4px);
}

.result-stage {
  display: flex;
  flex-direction: column;
  gap: 14px;
}

.reveal-hero {
  position: relative;
  overflow: hidden;
  padding: 22px 24px;
  border-radius: var(--bb-r-card);
  color: #fff;
  background:
    radial-gradient(180px 130px at 12% 20%, rgba(255, 255, 255, 0.26), rgba(255, 255, 255, 0) 70%),
    radial-gradient(160px 130px at 92% 96%, rgba(255, 92, 200, 0.5), rgba(255, 92, 200, 0) 72%),
    linear-gradient(138deg, #7c5bf2 0%, #8b61f5 47%, #6c55ef 100%);
  box-shadow: var(--bb-shadow-violet);
  animation: bbHeroIn 0.52s cubic-bezier(0.16, 1, 0.3, 1) both;
}

/* 顶部掠过的一道高光，落定后只走一次 */
.reveal-hero::after {
  content: '';
  position: absolute;
  inset: -40% -20%;
  background: linear-gradient(105deg, rgba(255, 255, 255, 0) 42%, rgba(255, 255, 255, 0.42) 50%, rgba(255, 255, 255, 0) 58%);
  animation: bbSheen 0.9s 0.18s ease-out both;
  pointer-events: none;
}

@keyframes bbHeroIn {
  from {
    opacity: 0;
    transform: translateY(14px) scale(0.97);
  }
  to {
    opacity: 1;
    transform: translateY(0) scale(1);
  }
}

@keyframes bbSheen {
  from {
    transform: translateX(-60%);
    opacity: 0;
  }
  30% {
    opacity: 1;
  }
  to {
    transform: translateX(60%);
    opacity: 0;
  }
}

.reveal-hero-top {
  display: flex;
  align-items: baseline;
  gap: 12px;
}

.reveal-hero-label {
  font-size: 15px;
  font-weight: 500;
  color: rgba(255, 255, 255, 0.9);
}

.reveal-hero-count {
  font-size: 34px;
  line-height: 42px;
  font-weight: 600;
  letter-spacing: -0.8px;
  font-variant-numeric: tabular-nums;
}

.reveal-hero-count small {
  font-size: 14px;
  font-weight: 500;
  color: rgba(255, 255, 255, 0.78);
  margin-left: 2px;
}

.reveal-hero-sub {
  margin: 8px 0 0;
  font-size: 12.5px;
  line-height: 18px;
  color: rgba(255, 255, 255, 0.88);
}

.result-card {
  animation: bbCardIn 0.46s 0.06s cubic-bezier(0.16, 1, 0.3, 1) both;
}

@keyframes bbCardIn {
  from {
    opacity: 0;
    transform: translateY(12px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

.dishes-list {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(260px, 1fr));
  gap: 12px;
}

/* 菜品卡：从爆点方向放大落定，带一点纵向翻起 */
.reveal-dish-card {
  display: flex;
  background: #fff;
  border: 1px solid var(--bb-line-2);
  border-radius: var(--bb-r-inner);
  overflow: hidden;
  box-shadow: var(--bb-shadow-soft);
  opacity: 0;
  transform-origin: 50% 0%;
  animation: bbDishIn 0.5s cubic-bezier(0.16, 1, 0.3, 1) both;
}

@keyframes bbDishIn {
  from {
    opacity: 0;
    transform: translateY(-10px) scale(0.9) rotateX(-10deg);
  }
  62% {
    opacity: 1;
    transform: translateY(2px) scale(1.012) rotateX(0deg);
  }
  to {
    opacity: 1;
    transform: translateY(0) scale(1) rotateX(0deg);
  }
}

.reveal-dish-img {
  width: 108px;
  height: 92px;
  flex-shrink: 0;
}

.reveal-dish-info {
  padding: 14px;
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 6px;
}

.reveal-dish-name {
  font-size: 14px;
  font-weight: 600;
  color: #26325a;
}

.reveal-dish-price {
  font-size: 12px;
  color: var(--bb-muted);
}

.reveal-sum {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 20px;
  margin-top: 14px;
  padding-top: 14px;
  border-top: 1px dashed var(--bb-line);
}

.reveal-sum-item {
  display: flex;
  align-items: baseline;
  gap: 6px;
  font-size: 12px;
  color: var(--bb-muted);
}

.reveal-sum-item b {
  font-size: 16px;
  font-weight: 600;
}

.reveal-save b {
  color: #1c9a66;
}

.pickup-card {
  position: relative;
  overflow: hidden;
  padding: 20px 22px;
  border-radius: var(--bb-r-card);
  color: #fff;
  background:
    radial-gradient(150px 110px at 82% 8%, rgba(255, 255, 255, 0.24), rgba(255, 255, 255, 0) 70%),
    linear-gradient(140deg, #43ded6 0%, #24cdce 56%, #17b9c2 100%);
  box-shadow: var(--bb-shadow-teal);
  animation: bbCardIn 0.48s 0.24s cubic-bezier(0.16, 1, 0.3, 1) both;
}

.pickup-card-head {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.3px;
}

.pickup-code {
  display: flex;
  gap: 12px;
  margin-top: 12px;
  font-size: 46px;
  line-height: 54px;
  font-weight: 600;
  font-variant-numeric: tabular-nums;
}

.pickup-digit {
  display: inline-block;
  min-width: 30px;
  text-align: center;
  animation: bbDigitIn 0.34s ease-out both;
}

@keyframes bbDigitIn {
  from {
    opacity: 0;
    transform: translateY(8px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

.pickup-tip {
  margin: 8px 0 0;
  font-size: 12px;
  color: rgba(255, 255, 255, 0.82);
}

.result-btn {
  align-self: center;
  min-width: 220px;
  animation: bbCardIn 0.44s 0.34s cubic-bezier(0.16, 1, 0.3, 1) both;
}

.bb-focus-head .bb-chip {
  margin-left: auto;
  margin-top: 6px;
}

/* 多个待开盒订单的选择列表 */
.pick-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.pick-item {
  display: flex;
  align-items: center;
  gap: 14px;
  width: 100%;
  padding: 14px 16px;
  border: 1px solid var(--bb-line-2);
  border-radius: var(--bb-r-inner);
  background: #fff;
  text-align: left;
  cursor: pointer;
  box-shadow: var(--bb-shadow-soft);
  animation: bbPickIn 0.42s cubic-bezier(0.16, 1, 0.3, 1) both;
  transition: transform 0.16s ease, box-shadow 0.16s ease, border-color 0.16s ease;
}

@keyframes bbPickIn {
  from {
    opacity: 0;
    transform: translateY(10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

.pick-item:hover {
  transform: translateY(-2px);
  border-color: #d7cdfb;
  box-shadow: var(--bb-shadow-violet);
}

.pick-ico {
  width: 46px;
  height: 46px;
  flex-shrink: 0;
  display: grid;
  place-items: center;
  border-radius: 14px;
  color: #fff;
  background: linear-gradient(148deg, #9b7bf8 0%, #7b58f2 46%, #5b4fe7 100%);
}

.pick-main {
  display: flex;
  flex-direction: column;
  gap: 4px;
  flex: 1;
  min-width: 0;
}

.pick-title {
  font-size: 14px;
  font-weight: 600;
  color: #26325a;
}

.pick-sub {
  font-size: 12px;
  color: var(--bb-muted);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.pick-side {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 4px;
  flex-shrink: 0;
}

.pick-chip {
  padding: 2px 8px;
  border-radius: 999px;
  font-size: 11px;
  color: #6c55ef;
  background: rgba(124, 91, 242, 0.12);
}

.pick-arrow {
  flex-shrink: 0;
  color: #b9c1d8;
}

@media (prefers-reduced-motion: reduce) {
  .reveal-hero,
  .reveal-hero::after,
  .result-card,
  .reveal-dish-card,
  .pickup-card,
  .result-btn,
  .pick-item,
  .pickup-digit {
    animation: none !important;
    opacity: 1 !important;
    transform: none !important;
  }
}
</style>
