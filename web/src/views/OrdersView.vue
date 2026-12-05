<template>
  <AppShell
    title="我的订单"
    :subtitle="`当前共 ${orders.length} 单，按状态筛选后即时刷新`"
    tag="顾客端"
    :nav="railNav"
    :tabs="statusTabs"
    :model-value="activeStatus"
    @update:model-value="onTabChange"
  >
    <template #actions>
      <button class="bb-icon-btn" type="button" title="返回首页" aria-label="返回首页" @click="router.push('/')">
        <BbIcon name="arrow-left" />
      </button>
    </template>

    <div v-if="orders.length === 0" class="bb-table-card">
      <div class="bb-empty">还没有相关订单，去开一个盲盒吧</div>
    </div>

    <div v-else class="bb-table-card order-table">
      <div class="ot-row ot-head">
        <span class="ot-col ot-shop">店铺 / 档位</span>
        <span class="ot-col ot-status">状态</span>
        <span class="ot-col ot-price">金额</span>
        <span class="ot-col ot-code">取餐码</span>
        <span class="ot-col ot-actions">操作</span>
      </div>

      <div v-for="order in orders" :key="order.id" class="ot-order">
        <div class="ot-row">
          <div class="ot-col ot-shop">
            <div class="ot-shopname">{{ order.shopName }}</div>
            <div class="ot-tier">{{ order.tierTitle }} · 每盒 {{ order.tierDishCount }} 道菜</div>
            <div class="ot-time">{{ formatTime(order.createdAt) }}</div>
          </div>

          <div class="ot-col ot-status">
            <span class="bb-chip" :class="statusChip(order.status).cls">{{ statusChip(order.status).text }}</span>
          </div>

          <div class="ot-col ot-price">
            <span class="bb-price">¥{{ order.totalPrice }}</span>
          </div>

          <div class="ot-col ot-code">
            <span v-if="order.pickupCode" class="bb-mono ot-code-num">{{ order.pickupCode }}</span>
            <span v-else class="bb-muted">—</span>
          </div>

          <div class="ot-col ot-actions">
            <el-button v-if="order.status === 'pending'" type="primary" size="small" round @click="payOrder(order)">去支付</el-button>
            <el-button v-if="order.status === 'pending'" size="small" round @click="cancelOrder(order, true)">取消订单</el-button>

            <el-button v-if="order.status === 'to_accept'" type="primary" size="small" round @click="revealOrder(order)">开盒揭晓</el-button>
            <el-button v-if="order.status === 'to_accept'" size="small" round @click="cancelOrder(order, false)">取消订单</el-button>

            <el-button v-if="order.status === 'preparing'" type="primary" size="small" round @click="revealOrder(order)">开盒揭晓</el-button>
            <el-button v-if="order.status === 'preparing'" size="small" round @click="applyCancel(order)">申请取消</el-button>

            <el-button v-if="order.status === 'revealed'" type="primary" size="small" round @click="showCode(order)">取餐码</el-button>
            <el-button v-if="order.status === 'revealed' && !order.afterSale" size="small" round type="warning" @click="openAfterSale(order)">遇到问题</el-button>

            <el-button v-if="order.status === 'done' && !order.hasReviewed" type="warning" size="small" round @click="goReview(order)">去评价</el-button>
            <el-button v-if="order.status === 'done' && !order.afterSale" size="small" round type="warning" @click="openAfterSale(order)">申请售后</el-button>
          </div>
        </div>

        <!-- 取消申请中提示 -->
        <p v-if="order.status === 'cancel_pending'" class="ot-note ot-note--amber">
          已申请取消，等待商家响应（5 分钟内未响应将自动同意并退款 90%）
        </p>

        <!-- 已取消信息 -->
        <div v-if="order.status === 'cancelled'" class="ot-detail">
          <p class="ot-detail-reason">{{ order.cancelReason || '订单已取消' }}</p>
          <p v-if="Number(order.refundAmount) > 0" class="ot-detail-refund">已退款 ¥{{ order.refundAmount }}</p>
          <p v-if="Number(order.compensation) > 0" class="ot-detail-refund">赔付券 ¥{{ order.compensation }}（记录）</p>
        </div>

        <!-- 售后状态与结果 -->
        <div v-if="order.afterSale" class="ot-detail">
          <p class="ot-note ot-note--amber">
            {{ order.afterSale === 'pending' ? '售后申请处理中，请等待平台审核' : order.afterSale === 'approved' ? '售后已处理：平台已同意退款' : '售后已处理：平台未通过该申请' }}
          </p>
          <p v-if="order.afterSale === 'approved' && Number(order.refundAmount) > 0" class="ot-detail-refund">
            已退款 ¥{{ order.refundAmount }}
          </p>
        </div>
      </div>
    </div>

    <pickup-code-dialog v-model="codeDialogVisible" :code="currentCode" />

    <!-- 申请售后弹窗 -->
    <el-dialog v-model="afterSaleVisible" title="遇到问题 / 申请售后" width="90%" align-center>
      <el-form label-position="top">
        <el-form-item label="问题类型">
          <el-select v-model="afterSaleForm.reason" placeholder="请选择" style="width: 100%;">
            <el-option label="菜品质量问题（变质/异物/份量严重不符）" value="质量问题" />
            <el-option label="与盲盒描述不符" value="描述不符" />
            <el-option label="其他问题" value="其他" />
          </el-select>
        </el-form-item>
        <el-form-item label="补充说明">
          <el-input v-model="afterSaleForm.description" type="textarea" :rows="3" maxlength="500" show-word-limit placeholder="描述遇到的问题（可选）" />
        </el-form-item>
      </el-form>
      <p class="after-sale-note">盲盒已开启的订单不可取消；质量问题将由平台客服审核后处理（部分退 / 全额退）。</p>
      <template #footer>
        <el-button @click="afterSaleVisible = false">取消</el-button>
        <el-button type="primary" :loading="submitting" @click="submitAfterSale">提交申请</el-button>
      </template>
    </el-dialog>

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
          <span class="bb-metric-label">当前筛选</span>
          <span class="bb-metric-value">{{ orders.length }}<small>单</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">待支付</span>
          <span class="bb-metric-value">{{ countByStatus('pending') }}<small>单</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">待取餐</span>
          <span class="bb-metric-value">{{ countByStatus('revealed') }}<small>单</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">待评价</span>
          <span class="bb-metric-value">{{ waitReviewCount }}<small>单</small></span>
        </div>
      </div>

      <div class="bb-focus">
        <div class="bb-focus-head">
          <span class="bb-focus-ico"><BbIcon name="filter" /></span>
          <span class="bb-focus-title">{{ activeStatusLabel }}</span>
        </div>
        <div class="bb-focus-row"><BbIcon name="list" />本视图 {{ orders.length }} 单</div>
        <div v-if="latestOrder" class="bb-focus-row">
          <BbIcon name="clock" />最近 {{ latestOrder.shopName || '盲盒订单' }}
        </div>
        <div v-if="latestOrder" class="bb-focus-row">
          <BbIcon name="tag" />{{ latestOrder.tierTitle || '盲盒档位' }} · ¥{{ latestOrder.totalPrice }}
        </div>
      </div>

      <div class="bb-promo">
        <h4>待接单前可全额退</h4>
        <p>待支付、待接单可直接取消；备餐中申请取消扣 10% 违约金并等商家 5 分钟内响应。开盒后仅支持售后申请。</p>
      </div>
    </template>
  </AppShell>
</template>

<script setup>
import { ref, onMounted, reactive, computed } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage, ElMessageBox } from 'element-plus'
import api from '../api'
import { useUserStore } from '../store/user'
import AppShell from '../components/AppShell.vue'
import BbIcon from '../components/BbIcon.vue'
import PickupCodeDialog from '../components/PickupCodeDialog.vue'

const router = useRouter()
const userStore = useUserStore()
const activeStatus = ref('')
const orders = ref([])
const codeDialogVisible = ref(false)
const currentCode = ref('')
const afterSaleVisible = ref(false)
const submitting = ref(false)
const afterSaleOrderId = ref(null)
const afterSaleForm = reactive({ reason: '', description: '' })

const statusMap = {
  pending: { text: '待支付', type: 'warning' },
  to_accept: { text: '待接单', type: 'primary' },
  preparing: { text: '备餐中', type: 'primary' },
  cancel_pending: { text: '取消申请中', type: 'warning' },
  revealed: { text: '待取餐', type: 'success' },
  done: { text: '已完成', type: 'info' },
  cancelled: { text: '已取消', type: 'info' }
}

function statusText(status) {
  return statusMap[status]?.text || status
}


function formatTime(time) {
  if (!time) return ''
  return new Date(time).toLocaleString()
}

const railNav = [
  { to: '/', label: '首页', icon: 'grid' },
  { to: '/orders', label: '我的订单', icon: 'list' },
  { to: '/reveal', label: '开盒揭晓', icon: 'box' }
]

const statusTabs = [
  { label: '全部', value: '' },
  { label: '待支付', value: 'pending' },
  { label: '待接单', value: 'to_accept' },
  { label: '备餐中', value: 'preparing' },
  { label: '待取餐', value: 'revealed' },
  { label: '已完成', value: 'done' },
  { label: '已取消', value: 'cancelled' }
]

const CHIP_MAP = {
  pending: 'bb-chip--amber',
  to_accept: 'bb-chip--blue',
  preparing: 'bb-chip--blue',
  cancel_pending: 'bb-chip--pink',
  revealed: 'bb-chip--green',
  done: 'bb-chip--gray',
  cancelled: 'bb-chip--gray'
}

function statusChip(status) {
  return { text: statusText(status), cls: CHIP_MAP[status] || 'bb-chip--gray' }
}

const displayName = computed(() => userStore.user?.nickname || userStore.user?.username || '食客')
const activeStatusLabel = computed(() => statusTabs.find((t) => t.value === activeStatus.value)?.label || '全部')
const waitReviewCount = computed(() => orders.value.filter((o) => o.status === 'done' && !o.hasReviewed).length)
const latestOrder = computed(() => orders.value[0] || null)

function countByStatus(status) {
  return orders.value.filter((o) => o.status === status).length
}

function onTabChange(value) {
  activeStatus.value = value
  loadOrders()
}

onMounted(() => {
  loadOrders()
})

async function loadOrders() {
  try {
    orders.value = await api.get('/orders', { params: { status: activeStatus.value } })
  } catch (e) {
    console.error(e)
  }
}

async function payOrder(order) {
  try {
    await ElMessageBox.confirm(`确认支付 ¥${order.totalPrice}？`, '模拟支付')
    await api.post(`/orders/${order.id}/pay`)
    ElMessage.success('支付成功，等待商家接单')
    router.push(`/reveal?order_id=${order.id}`)
  } catch (e) {
    if (e !== 'cancel') console.error(e)
  }
}

/**
 * 直接取消：待支付（无退款）/ 待接单（全额退款）。
 * @param {boolean} unpaid true 待支付
 */
async function cancelOrder(order, unpaid) {
  const tip = unpaid ? '确认取消该待支付订单？' : '取消后订单将全额原路退回，确认取消？'
  try {
    await ElMessageBox.confirm(tip, '取消订单', { type: 'warning' })
    await api.post(`/orders/${order.id}/cancel`)
    ElMessage.success('订单已取消')
    loadOrders()
  } catch (e) {
    if (e !== 'cancel') console.error(e)
  }
}

/** 申请取消（备餐中）：顾客原因，退 90% 扣 10% 违约金，等待商家 5 分钟内响应 */
async function applyCancel(order) {
  try {
    await ElMessageBox.confirm(
      '备餐中申请取消属顾客原因：将扣除 10% 违约金（退 90%）。\n商家将在 5 分钟内响应，超时未响应将自动同意。确认申请？',
      '申请取消',
      { type: 'warning' }
    )
    await api.post(`/orders/${order.id}/cancel-request`)
    ElMessage.success('已提交取消申请，等待商家处理')
    loadOrders()
  } catch (e) {
    if (e !== 'cancel') console.error(e)
  }
}

function revealOrder(order) {
  router.push(`/reveal?order_id=${order.id}`)
}

function showCode(order) {
  currentCode.value = order.pickupCode
  codeDialogVisible.value = true
}

function goReview(order) {
  router.push(`/review?order_id=${order.id}`)
}

function openAfterSale(order) {
  if (order.afterSale) {
    ElMessage.info('该订单已提交过售后申请，请等待处理')
    return
  }
  afterSaleOrderId.value = order.id
  afterSaleForm.reason = ''
  afterSaleForm.description = ''
  afterSaleVisible.value = true
}

async function submitAfterSale() {
  if (!afterSaleForm.reason) {
    ElMessage.warning('请选择问题类型')
    return
  }
  submitting.value = true
  try {
    await api.post(`/orders/${afterSaleOrderId.value}/after-sale`, afterSaleForm)
    ElMessage.success('售后申请已提交，等待平台处理')
    afterSaleVisible.value = false
    loadOrders()
  } catch (e) {
    console.error(e)
  } finally {
    submitting.value = false
  }
}
</script>

<style scoped>
.order-table {
  padding: 8px 16px 14px;
}

.ot-row {
  display: grid;
  grid-template-columns: minmax(0, 2.2fr) 108px 96px 108px minmax(0, 1.6fr);
  align-items: center;
  gap: 12px;
}

.ot-head {
  padding: 8px 0;
  border-bottom: 1px solid var(--bb-line);
  font-size: 11.5px;
  font-weight: 600;
  letter-spacing: .2px;
  color: #8491ad;
}

.ot-order {
  border-bottom: 1px solid var(--bb-line-2);
  padding: 12px 0;
}

.ot-order:last-child {
  border-bottom: 0;
}

.ot-shopname {
  font-size: 13.5px;
  font-weight: 600;
  color: #26325a;
}

.ot-tier {
  margin-top: 3px;
  font-size: 12px;
  color: #4c577a;
}

.ot-time {
  margin-top: 3px;
  font-size: 11px;
  color: var(--bb-muted-2);
}

.ot-code {
  text-align: center;
}

.ot-code-num {
  display: inline-block;
  padding: 3px 8px;
  border-radius: 8px;
  background: #eef2ff;
  color: var(--bb-indigo);
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 3px;
}

.ot-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  justify-content: flex-end;
}

.ot-note {
  margin: 10px 0 0;
  font-size: 12px;
  line-height: 17px;
}

.ot-note--amber {
  color: #b5731b;
}

.ot-detail {
  margin-top: 10px;
  padding: 10px 12px;
  border-radius: var(--bb-r-small);
  background: #f6f8fe;
}

.ot-detail-reason {
  margin: 0;
  font-size: 12px;
  color: #4c577a;
}

.ot-detail-refund {
  margin: 4px 0 0;
  font-size: 12px;
  color: #1c9a66;
  font-weight: 600;
}

.after-sale-note {
  margin: 0;
  font-size: 12px;
  color: var(--bb-muted);
}

@media (max-width: 820px) {
  .ot-row {
    grid-template-columns: minmax(0, 1fr);
    gap: 6px;
  }

  .ot-head {
    display: none;
  }

  .ot-actions {
    justify-content: flex-start;
  }
}
</style>
