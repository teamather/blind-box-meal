<template>
  <AppShell
    title="盲盒点餐总览"
    :subtitle="`今天有 ${activeOrders.length} 份盲盒在流程中，开盒后凭取餐码到店核销`"
    tag="顾客端"
    :nav="railNav"
    show-bell
    :bell-dot="activeOrders.length > 0"
    bell-title="我的订单"
    @bell-click="router.push('/orders')"
  >
    <!-- Hero：问候 + 两个行动块 -->
    <section class="bb-hero">
      <div class="bb-hero-greet">
        <h2 class="bb-hero-hi">{{ greeting }}，{{ displayName }}！</h2>
        <p class="bb-hero-desc">
          待开盒 <strong>{{ waitingReveal }}</strong> 份 · 待取餐 <strong>{{ waitingPickup }}</strong> 份。
          选好档位勾掉忌口，剩下的交给运气。
        </p>
        <div v-if="shops.length" class="shop-switch">
          <span class="shop-switch-label">当前店铺</span>
          <el-select v-model="selectedShopId" size="default" style="width: 190px" @change="loadShopDetail">
            <el-option v-for="shop in shops" :key="shop.id" :label="shop.name" :value="shop.id" />
          </el-select>
        </div>
      </div>

      <button class="bb-tile bb-tile--violet" type="button" @click="scrollToTiers">
        <span class="bb-tile-icon"><BbIcon name="box" /></span>
        <span class="bb-tile-label">立即开盒</span>
        <span class="bb-tile-sub">选今日档位</span>
      </button>

      <button class="bb-tile bb-tile--teal" type="button" title="我的订单" @click="router.push('/orders')">
        <span class="bb-tile-icon"><BbIcon name="ticket" /></span>
        <span class="bb-tile-label">取餐码</span>
        <span class="bb-tile-sub">去核销</span>
      </button>
    </section>

    <!-- 概览指标 + 近 7 日趋势 -->
    <section class="bb-stats">
      <article class="bb-stat bb-stat--violet">
        <div class="bb-stat-top">
          <span class="bb-stat-label">本月开盒支出</span>
          <span class="bb-stat-icon"><BbIcon name="wallet" /></span>
        </div>
        <div class="bb-stat-value">¥ {{ monthSpend.toFixed(2) }}</div>
        <div class="bb-stat-foot">累计开盒 {{ totalBoxes }} 盒</div>
        <span class="bb-stat-tag">均单 ¥{{ avgPrice }}</span>
      </article>

      <article class="bb-stat bb-stat--blue">
        <div class="bb-stat-top">
          <span class="bb-stat-label">进行中的订单</span>
          <span class="bb-stat-icon"><BbIcon name="pulse" /></span>
        </div>
        <div class="bb-stat-value">{{ activeOrders.length }} <small>盒</small></div>
        <div class="bb-stat-foot">待支付 {{ countBy('pending') }} · 待接单 {{ countBy('to_accept') }} · 备餐 {{ countBy('preparing') }}</div>
        <span class="bb-stat-tag">待取餐 {{ countBy('revealed') }}</span>
      </article>

      <article class="bb-card chart-card">
        <div class="bb-card-head">
          <h3 class="bb-card-title">近 7 天开盒</h3>
          <span class="bb-card-hint">共 {{ weekTotal }} 盒</span>
        </div>
        <svg class="trend" viewBox="0 0 300 76" preserveAspectRatio="none" aria-hidden="true">
          <g stroke="#eaf1fc" stroke-width="1" stroke-dasharray="2 4">
            <line x1="4" y1="18" x2="296" y2="18" />
            <line x1="4" y1="38" x2="296" y2="38" />
            <line x1="4" y1="58" x2="296" y2="58" />
          </g>
          <path :d="trendArea" fill="url(#trendFill)" />
          <path :d="trendLine" fill="none" stroke="#5b72f2" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round" />
          <circle v-for="(p, i) in trendPoints" :key="i" :cx="p.x" :cy="p.y" r="1.6" fill="#b6c5fb" />
          <circle :cx="peakPoint.x" :cy="peakPoint.y" r="8.5" fill="#5b72f2" opacity=".08" />
          <circle :cx="peakPoint.x" :cy="peakPoint.y" r="4" fill="#fff" stroke="#5b72f2" stroke-width="1.6" />
          <defs>
            <linearGradient id="trendFill" x1="0" y1="0" x2="0" y2="1">
              <stop offset="0" stop-color="#7d90f8" stop-opacity=".5" />
              <stop offset="1" stop-color="#7d90f8" stop-opacity="0" />
            </linearGradient>
          </defs>
        </svg>
        <div class="trend-axis">
          <span v-for="d in weekTrend" :key="d.label">{{ d.label }}</span>
        </div>
      </article>
    </section>

    <el-empty v-if="!shops.length" description="还没有可下单的店铺，请联系商家开店" />

    <!-- 店铺信息 -->
    <section v-if="currentShop" class="bb-card shop-card">
      <div class="shop-card-head">
        <span class="shop-mark"><BbIcon name="store" size="lg" /></span>
        <div class="shop-card-main">
          <h3 class="shop-name">{{ currentShop.name }}</h3>
          <p class="shop-meta">
            <span>{{ currentShop.address || '地址待补充' }}</span>
            <span class="bb-chip bb-chip--blue">在售 {{ onSaleCount }} 道</span>
            <span class="bb-chip bb-chip--green">库存 {{ stockTotal }} 份</span>
            <span v-if="currentShop.avgRating" class="bb-chip bb-chip--amber">★ {{ Number(currentShop.avgRating).toFixed(1) }}</span>
          </p>
        </div>
      </div>
      <p v-if="currentShop.notice" class="shop-notice">{{ currentShop.notice }}</p>
    </section>

    <!-- 档位 -->
    <div ref="tierAnchor">
      <h3 class="bb-section-title">今日盲盒档位</h3>
      <TierCard
        v-for="tier in (currentShop ? currentShop.tiers : [])"
        :key="tier.id"
        :tier="tier"
        :available="availableBoxes(tier)"
        @select="goCreateOrder"
      />
      <div v-if="currentShop && !currentShop.tiers.length" class="bb-card bb-empty">
        本店暂未上架盲盒，去别家看看吧
      </div>
    </div>

    <!-- 菜品池 -->
    <template v-if="currentShop && currentShop.dishes && currentShop.dishes.length">
      <h3 class="bb-section-title">菜品池公示（随机从这里抽取）</h3>
      <div class="dish-grid">
        <DishCard v-for="dish in currentShop.dishes" :key="dish.id" :dish="dish" />
      </div>
    </template>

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
          <span class="bb-metric-label">累计开盒</span>
          <span class="bb-metric-value">{{ totalBoxes }}<small>盒</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">进行中</span>
          <span class="bb-metric-value">{{ activeOrders.length }}<small>单</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">待取餐</span>
          <span class="bb-metric-value">{{ waitingPickup }}<small>单</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">待评价</span>
          <span class="bb-metric-value">{{ waitReview }}<small>单</small></span>
        </div>
      </div>

      <div v-if="focusOrders.length" class="focus-stack">
        <div v-for="(o, i) in focusOrders" :key="o.id" class="bb-focus" :class="{ 'bb-focus--back': i > 0 }">
          <div class="bb-focus-head">
            <span class="bb-focus-ico"><BbIcon :name="o.status === 'revealed' ? 'ticket' : 'box'" /></span>
            <span class="bb-focus-title">{{ o.shopName || '盲盒订单' }}</span>
            <span class="bb-chip" :class="statusChip(o.status).cls">{{ statusChip(o.status).text }}</span>
          </div>
          <div class="bb-focus-row"><BbIcon name="tag" />{{ o.tierTitle || `${o.tierDishCount || 0} 道菜` }}</div>
          <div class="bb-focus-row"><BbIcon name="clock" />{{ formatTime(o.createdAt) }}</div>
        </div>
      </div>
      <div v-else class="bb-card bb-empty">暂无进行中的订单，挑一档开个盲盒吧</div>

      <div class="bb-promo">
        <h4>取餐码只在开盒后出现</h4>
        <p>支付完成到开盒之前，订单详情不返回菜品与取餐码；开盒后凭 6 位取餐码到店，由商家输入核销完成订单。</p>
      </div>
    </template>
  </AppShell>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import api from '../api'
import { useUserStore } from '../store/user'
import AppShell from '../components/AppShell.vue'
import BbIcon from '../components/BbIcon.vue'
import TierCard from '../components/TierCard.vue'
import DishCard from '../components/DishCard.vue'
import { availableBoxes as calcAvailableBoxes } from '../utils/availability'

const router = useRouter()
const userStore = useUserStore()

const shops = ref([])
const selectedShopId = ref(null)
const currentShop = ref(null)
const orders = ref([])
const tierAnchor = ref(null)

const railNav = [
  { to: '/', label: '首页', icon: 'grid' },
  { to: '/orders', label: '我的订单', icon: 'list' },
  { to: '/reveal', label: '开盒揭晓', icon: 'box' }
]

const displayName = computed(() => userStore.user?.nickname || userStore.user?.username || '食客')

const greeting = computed(() => {
  const h = new Date().getHours()
  if (h < 6) return '夜宵时间'
  if (h < 11) return '早上好'
  if (h < 14) return '中午好'
  if (h < 18) return '下午好'
  return '晚上好'
})

const ACTIVE_STATUS = ['pending', 'to_accept', 'preparing', 'cancel_pending', 'revealed']
const activeOrders = computed(() => orders.value.filter(o => ACTIVE_STATUS.includes(o.status)))
const focusOrders = computed(() => activeOrders.value.slice(0, 2))
const waitingReveal = computed(() => orders.value.filter(o => ['to_accept', 'preparing'].includes(o.status)).length)
const waitingPickup = computed(() => countBy('revealed'))
const waitReview = computed(() => orders.value.filter(o => o.status === 'done' && !o.hasReviewed).length)

const paidOrders = computed(() => orders.value.filter(o => o.status !== 'pending' && o.status !== 'cancelled'))
const totalBoxes = computed(() => paidOrders.value.length)
const monthOrders = computed(() => paidOrders.value.filter(o => String(o.createdAt || '').slice(0, 7) === keyMonth()))
const monthSpend = computed(() => monthOrders.value.reduce((sum, o) => sum + Number(o.totalPrice || 0), 0))
const avgPrice = computed(() => (monthOrders.value.length ? (monthSpend.value / monthOrders.value.length).toFixed(1) : '0.0'))

const onSaleCount = computed(() => (currentShop.value?.dishes || []).filter(d => d.onSale !== 0).length)
const stockTotal = computed(() => (currentShop.value?.dishes || []).reduce((s, d) => s + Number(d.stock || 0), 0))

/* 近 7 天下单趋势 */
const weekTrend = computed(() => {
  const days = []
  const now = new Date()
  for (let i = 6; i >= 0; i--) {
    const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() - i)
    const key = dayKeyOf(d)
    days.push({
      label: `${d.getMonth() + 1}/${d.getDate()}`,
      count: orders.value.filter(o => String(o.createdAt || '').slice(0, 10) === key).length
    })
  }
  return days
})
const weekTotal = computed(() => weekTrend.value.reduce((s, d) => s + d.count, 0))
const trendPoints = computed(() => {
  const max = Math.max(1, ...weekTrend.value.map(d => d.count))
  return weekTrend.value.map((d, i) => ({
    x: 8 + i * (284 / 6),
    y: 62 - (d.count / max) * 42
  }))
})
const trendLine = computed(() => trendPoints.value.map((p, i) => `${i ? 'L' : 'M'}${p.x.toFixed(1)} ${p.y.toFixed(1)}`).join(' '))
const trendArea = computed(() => `${trendLine.value} L292 76 L8 76 Z`)
const peakPoint = computed(() => {
  const pts = trendPoints.value
  if (!pts.length) return { x: 8, y: 62 }
  let best = 0
  pts.forEach((p, i) => { if (p.y < pts[best].y) best = i })
  return pts[best]
})

function keyMonth() {
  const d = new Date()
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`
}

function dayKeyOf(d) {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`
}

function countBy(status) {
  return orders.value.filter(o => o.status === status).length
}

function statusChip(status) {
  const map = {
    pending: { text: '待支付', cls: 'bb-chip--amber' },
    to_accept: { text: '待接单', cls: 'bb-chip--blue' },
    preparing: { text: '备餐中', cls: 'bb-chip--blue' },
    cancel_pending: { text: '取消中', cls: 'bb-chip--pink' },
    revealed: { text: '待取餐', cls: 'bb-chip--green' },
    done: { text: '已完成', cls: 'bb-chip--gray' },
    cancelled: { text: '已取消', cls: 'bb-chip--gray' }
  }
  return map[status] || { text: status, cls: 'bb-chip--gray' }
}

function formatTime(s) {
  if (!s) return '—'
  const text = String(s).replace('T', ' ')
  return text.length > 16 ? text.slice(5, 16) : text.slice(5)
}

onMounted(async () => {
  await Promise.all([loadShops(), loadOrders()])
})

async function loadShops() {
  try {
    shops.value = await api.get('/shops')
    if (shops.value.length > 0) {
      selectedShopId.value = shops.value[0].id
      await loadShopDetail()
    }
  } catch (e) {
    console.error(e)
  }
}

async function loadOrders() {
  try {
    orders.value = await api.get('/orders', { silent: true })
  } catch (e) {
    orders.value = []
  }
}

async function loadShopDetail() {
  if (!selectedShopId.value) return
  try {
    currentShop.value = await api.get(`/shops/${selectedShopId.value}`)
  } catch (e) {
    console.error(e)
  }
}

function availableBoxes(tier) {
  if (!currentShop.value) return 0
  return calcAvailableBoxes(currentShop.value.dishes, tier.dishCount)
}

function goCreateOrder(tier) {
  router.push(`/order/create?tier_id=${tier.id}&shop_id=${selectedShopId.value}`)
}

function scrollToTiers() {
  tierAnchor.value?.scrollIntoView({ behavior: 'smooth', block: 'start' })
}
</script>

<style scoped>
.shop-switch {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-top: 14px;
}

.shop-switch-label {
  font-size: 12px;
  color: var(--bb-muted);
}

.chart-card {
  display: flex;
  flex-direction: column;
}

.trend {
  width: 100%;
  height: 76px;
  overflow: visible;
}

.trend-axis {
  display: flex;
  justify-content: space-between;
  padding: 0 2px;
  margin-top: 2px;
}

.trend-axis span {
  font-size: 10px;
  color: #a2adc3;
}

.shop-card {
  margin-bottom: 4px;
}

.shop-card-head {
  display: flex;
  align-items: center;
  gap: 12px;
}

.shop-mark {
  width: 42px;
  height: 42px;
  flex: none;
  display: grid;
  place-items: center;
  border-radius: 12px;
  color: #4f67f2;
  background: #e2ecff;
}

.shop-card-main {
  min-width: 0;
}

.shop-name {
  margin: 0;
  font-size: 15px;
  line-height: 20px;
  font-weight: 600;
  color: #26325a;
}

.shop-meta {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 8px;
  margin: 6px 0 0;
  font-size: 11.5px;
  color: var(--bb-muted);
}

.shop-notice {
  margin: 12px 0 0;
  padding: 10px 12px;
  border-radius: var(--bb-r-small);
  background: #f4f7ff;
  font-size: 12px;
  line-height: 18px;
  color: #4c577a;
}

.dish-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(168px, 1fr));
  gap: 10px;
}

.focus-stack {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.focus-stack .bb-focus {
  padding-bottom: 12px;
}

.bb-focus-head .bb-chip {
  margin-left: auto;
  margin-top: 6px;
}
</style>
