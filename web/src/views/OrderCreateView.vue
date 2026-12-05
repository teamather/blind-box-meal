<template>
  <AppShell
    title="确认下单"
    :subtitle="shop ? `${shop.name} · ${shop.address || '到店自取'}` : '确认档位与忌口后支付'"
    tag="顾客端"
    :nav="railNav"
  >
    <template #actions>
      <button class="bb-icon-btn" type="button" title="返回" aria-label="返回" @click="router.back()">
        <BbIcon name="arrow-left" />
      </button>
    </template>

    <section class="bb-hero">
      <div class="bb-hero-greet">
        <h2 class="bb-hero-hi">{{ tier ? tier.title : '档位加载中…' }}</h2>
        <p class="bb-hero-desc">
          {{ tier?.description || '随机出餐，开盒前不预告菜品' }}
          <br />
          本盒固定 <strong>{{ tier?.dishCount || 0 }}</strong> 道菜，支付后即可开盒揭晓。
        </p>
      </div>

      <div class="bb-tile bb-tile--violet tile-price">
        <span class="tile-price-label">盲盒价</span>
        <span class="tile-price-num">¥{{ tier?.price ?? '—' }}</span>
        <span class="tile-price-sub">每盒 {{ tier?.dishCount || 0 }} 道</span>
      </div>

      <button class="bb-tile bb-tile--teal" type="button" title="我的订单" @click="router.push('/orders')">
        <span class="bb-tile-icon"><BbIcon name="list" /></span>
        <span class="bb-tile-label">我的订单</span>
        <span class="bb-tile-sub">继续支付</span>
      </button>
    </section>

    <section class="bb-card">
      <div class="bb-card-head">
        <h3 class="bb-card-title">忌口与偏好</h3>
        <span class="bb-card-hint">
          已排除 <b class="bb-strong">{{ excludedCount }}</b> 道，剩余
          <b class="bb-strong">{{ availableCount }}</b> 道可出餐
        </span>
      </div>

      <div class="taboo-group">
        <button
          v-for="tag in tabooOptions"
          :key="tag"
          type="button"
          class="taboo"
          :class="{ on: selectedTaboos.includes(tag) }"
          @click="toggleTaboo(tag)"
        >
          <span class="taboo-check"><BbIcon :name="selectedTaboos.includes(tag) ? 'check' : 'plus'" size="sm" /></span>
          {{ tag }}
        </button>
      </div>

      <p v-if="selectedTaboos.length" class="taboo-tip">
        已选忌口：
        <span v-for="t in selectedTaboos" :key="t" class="bb-chip bb-chip--pink">{{ t }}</span>
        <button class="link-btn" type="button" @click="selectedTaboos = []">清空</button>
      </p>

      <el-alert
        v-if="tier && availableCount < (tier.dishCount || 0)"
        class="shortage"
        title="可出餐菜品不足，请减少忌口或更换档位"
        type="warning"
        :closable="false"
        show-icon
      />
    </section>

    <section class="bb-card rules">
      <h3 class="bb-card-title">出餐规则</h3>
      <ul>
        <li>先按忌口过滤菜品池，再校验库存与道数，最后等概率不放回抽取。</li>
        <li>支付后到开盒前，订单不返回菜品明细与取餐码。</li>
        <li>待接单前可整单取消并全额退款；开盒后仅支持售后申请。</li>
      </ul>
    </section>

    <!-- 右侧：结算栏 -->
    <template #side>
      <div class="bb-profile">
        <span class="bb-avatar">{{ (shop?.name || '盲')[0] }}</span>
        <div class="bb-profile-meta">
          <span class="bb-profile-name">{{ shop?.name || '未选店铺' }}</span>
          <span class="bb-profile-sub">{{ shop?.notice || '本店公告待补充' }}</span>
        </div>
      </div>

      <div class="bb-metricbar">
        <div class="bb-metric">
          <span class="bb-metric-label">档位</span>
          <span class="bb-metric-value">{{ tier?.dishCount || 0 }}<small>道菜</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">忌口</span>
          <span class="bb-metric-value">{{ selectedTaboos.length }}<small>项</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">可出餐</span>
          <span class="bb-metric-value">{{ availableCount }}<small>道</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">取餐</span>
          <span class="bb-metric-value">到店</span>
        </div>
      </div>

      <div class="bb-focus settle">
        <div class="bb-focus-head">
          <span class="bb-focus-ico"><BbIcon name="box" /></span>
          <span class="bb-focus-title">本单合计</span>
          <span class="settle-price">¥{{ tier?.price ?? '0.00' }}</span>
        </div>
        <div class="bb-focus-row"><BbIcon name="tag" />{{ tier?.title || '盲盒档位' }}</div>
        <div class="bb-focus-row"><BbIcon name="shield" />模拟支付，不产生真实扣款</div>
        <el-button
          type="primary"
          size="large"
          round
          class="settle-btn"
          :disabled="!tier || availableCount < tier.dishCount"
          @click="showPayDialog = true"
        >
          提交订单并支付
        </el-button>
      </div>

      <div class="bb-promo">
        <h4>为你省下的不只是选择</h4>
        <p>开盒后会同屏展示本盒菜品的单点参考价合计与盲盒价，差额即为你省下的金额。</p>
      </div>
    </template>

    <!-- 模拟支付弹窗 -->
    <el-dialog v-model="showPayDialog" title="模拟支付" width="360px" align-center :show-close="false">
      <div class="pay-content">
        <div class="pay-amount-card">
          <span class="pay-label">支付金额</span>
          <div class="pay-amount">¥{{ tier?.price }}</div>
          <span class="pay-note">余额：∞（演示环境，点击即支付成功）</span>
        </div>
        <p class="pay-joke">支付成功后订单进入待接单，随后可立即开盒。</p>
      </div>
      <template #footer>
        <el-button size="large" round @click="showPayDialog = false">取消</el-button>
        <el-button type="primary" size="large" round :loading="paying" @click="submitAndPay">确认支付</el-button>
      </template>
    </el-dialog>
  </AppShell>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import api from '../api'
import AppShell from '../components/AppShell.vue'
import BbIcon from '../components/BbIcon.vue'

const route = useRoute()
const router = useRouter()

const tierId = Number(route.query.tier_id)
const shopId = Number(route.query.shop_id)

const tier = ref(null)
const shop = ref(null)
const tabooOptions = ['辣', '香菜', '葱', '蒜', '花生', '海鲜', '牛肉', '猪肉', '生冷']
const selectedTaboos = ref([])
const showPayDialog = ref(false)
const paying = ref(false)

const railNav = [
  { to: '/', label: '首页', icon: 'grid' },
  { to: '/orders', label: '我的订单', icon: 'list' },
  { to: '/reveal', label: '开盒揭晓', icon: 'box' }
]

// 可出餐池：上架且有库存（与后端出餐算法的口径一致）
const deliverable = computed(() => {
  if (!shop.value) return []
  return shop.value.dishes.filter(d => (d.stock ?? 0) > 0)
})

const availableCount = computed(() => {
  return deliverable.value.filter(d => {
    const tags = d.tabooTags || []
    return !selectedTaboos.value.some(t => tags.includes(t))
  }).length
})

const excludedCount = computed(() => {
  return deliverable.value.length - availableCount.value
})

onMounted(async () => {
  if (!tierId || !shopId) {
    ElMessage.error('参数错误')
    router.push('/')
    return
  }
  try {
    const shopDetail = await api.get(`/shops/${shopId}`)
    const t = shopDetail.tiers.find(item => item.id === tierId)
    if (!t) throw new Error('档位不存在或已下架')
    tier.value = t
    shop.value = shopDetail
  } catch (e) {
    ElMessage.error(e.message || '档位加载失败')
    router.replace('/')
  }
})

function toggleTaboo(tag) {
  const i = selectedTaboos.value.indexOf(tag)
  if (i >= 0) {
    selectedTaboos.value.splice(i, 1)
  } else if (selectedTaboos.value.length < 10) {
    selectedTaboos.value.push(tag)
  } else {
    ElMessage.warning('最多选择 10 项忌口')
  }
}

async function submitAndPay() {
  if (!tier.value || paying.value) return
  paying.value = true
  let createdOrder = null
  try {
    createdOrder = await api.post('/orders', {
      shop_id: shopId,
      tier_id: tierId,
      taboos: selectedTaboos.value,
      expected_price: tier.value.price,
      expected_dish_count: tier.value.dishCount
    })
    const paid = await api.post(`/orders/${createdOrder.id}/pay`, null, { silent: true })
    ElMessage.success('支付成功，去开盒！')
    router.push(`/reveal?order_id=${paid.id}`)
  } catch (e) {
    if (createdOrder) {
      // 订单已创建但支付未完成：引导去订单列表继续支付，避免用户重复下单
      const reason = e?.response?.data?.msg || (e?.response ? e.message : '网络异常')
      ElMessage.warning(`订单已创建，但支付未完成（${reason}），请到「我的订单」继续支付`)
      router.push('/orders')
    } else {
      console.error(e)
    }
  } finally {
    paying.value = false
    showPayDialog.value = false
  }
}
</script>

<style scoped>
.tile-price {
  align-items: center;
  justify-content: center;
  gap: 2px;
  cursor: default;
}

.tile-price-label {
  font-size: 11px;
  opacity: .82;
}

.tile-price-num {
  font-size: 26px;
  line-height: 32px;
  font-weight: 600;
  letter-spacing: -.6px;
  font-variant-numeric: tabular-nums;
}

.tile-price-sub {
  font-size: 10.5px;
  opacity: .78;
}

.taboo-group {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.taboo {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  padding: 7px 13px 7px 8px;
  border: 1px solid var(--bb-line);
  border-radius: var(--bb-r-pill);
  background: #fbfcff;
  color: #4c577a;
  font-size: 12.5px;
  cursor: pointer;
  transition: all .16s ease;
}

.taboo:hover {
  border-color: #cfd8f5;
  background: #fff;
}

.taboo-check {
  width: 20px;
  height: 20px;
  display: grid;
  place-items: center;
  border-radius: 50%;
  background: #eef2fb;
  color: #8e9ab6;
}

.taboo-check :deep(svg) {
  width: 12px;
  height: 12px;
}

.taboo.on {
  border-color: #cfc3fb;
  background: #f2eeff;
  color: #5b4fe7;
  font-weight: 600;
}

.taboo.on .taboo-check {
  background: #7b58f2;
  color: #fff;
}

.taboo-tip {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 6px;
  margin: 14px 0 0;
  font-size: 12px;
  color: var(--bb-muted);
}

.link-btn {
  border: 0;
  background: none;
  color: var(--bb-blue);
  font-size: 12px;
  cursor: pointer;
  text-decoration: underline;
  padding: 0;
}

.shortage {
  margin-top: 14px;
}

.rules {
  margin-top: 14px;
}

.rules ul {
  margin: 10px 0 0;
  padding-left: 18px;
  color: #5b6581;
  font-size: 12.5px;
  line-height: 1.85;
}

.settle-head {
  display: flex;
}

.settle .bb-focus-head {
  align-items: center;
}

.settle-price {
  margin-left: auto;
  padding-top: 6px;
  color: var(--bb-indigo);
  font-size: 20px;
  font-weight: 600;
  letter-spacing: -.4px;
  font-variant-numeric: tabular-nums;
}

.settle-btn {
  width: 100%;
  margin-top: 14px;
}

.pay-content {
  text-align: center;
  padding: 4px 0 8px;
}

.pay-amount-card {
  padding: 18px 16px;
  border-radius: var(--bb-r-card);
  color: #fff;
  background:
    radial-gradient(140px 100px at 20% 10%, rgba(255, 255, 255, .22), rgba(255, 255, 255, 0) 70%),
    linear-gradient(140deg, #8b61f5 0%, #5b4fe7 55%, #4a32ed 100%);
  box-shadow: var(--bb-shadow-violet);
}

.pay-label {
  font-size: 11.5px;
  opacity: .85;
}

.pay-amount {
  margin-top: 4px;
  font-size: 34px;
  line-height: 42px;
  font-weight: 600;
  letter-spacing: -.6px;
  font-variant-numeric: tabular-nums;
}

.pay-note {
  font-size: 11px;
  opacity: .78;
}

.pay-joke {
  margin: 14px 0 0;
  font-size: 12px;
  color: var(--bb-muted);
}
</style>
