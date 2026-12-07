<template>
  <div class="merchant-page">
    <section class="bb-stats">
      <article class="bb-stat bb-stat--violet">
        <div class="bb-stat-top">
          <span class="bb-stat-label">今日订单数</span>
          <span class="bb-stat-icon"><BbIcon name="list" /></span>
        </div>
        <div class="bb-stat-value">{{ stats.todayOrderCount || 0 }} <small>单</small></div>
        <div class="bb-stat-foot">累计成交 {{ stats.totalOrderCount || 0 }} 单</div>
        <span class="bb-stat-tag">今日</span>
      </article>

      <article class="bb-stat bb-stat--blue">
        <div class="bb-stat-top">
          <span class="bb-stat-label">今日营业额</span>
          <span class="bb-stat-icon"><BbIcon name="wallet" /></span>
        </div>
        <div class="bb-stat-value">¥ {{ todayRevenueText }}</div>
        <div class="bb-stat-foot">按今日已支付订单合计</div>
        <span class="bb-stat-tag">营收</span>
      </article>

      <article class="bb-stat bb-stat--teal">
        <div class="bb-stat-top">
          <span class="bb-stat-label">待接单</span>
          <span class="bb-stat-icon"><BbIcon name="bell" /></span>
        </div>
        <div class="bb-stat-value">{{ pendingCount }} <small>单</small></div>
        <div class="bb-stat-foot">当前列表内待处理，接单后进入备餐</div>
        <span class="bb-stat-tag">尽快处理</span>
      </article>

      <article class="bb-stat bb-stat--ink">
        <div class="bb-stat-top">
          <span class="bb-stat-label">今日接单率</span>
          <span class="bb-stat-icon"><BbIcon name="pulse" /></span>
        </div>
        <div class="bb-stat-value">{{ stats.acceptRate ?? 100 }} <small>%</small></div>
        <div class="bb-stat-foot">接单 ÷（接单 + 拒单/取消）</div>
        <span class="bb-stat-tag">口碑</span>
      </article>

      <article class="bb-stat bb-stat--violet">
        <div class="bb-stat-top">
          <span class="bb-stat-label">今日主动取消</span>
          <span class="bb-stat-icon"><BbIcon name="ban" /></span>
        </div>
        <div class="bb-stat-value">{{ stats.merchantCancelToday || 0 }} <small>/ {{ stats.merchantCancelLimit || 3 }} 次</small></div>
        <div class="bb-stat-foot">拒单与备餐取消都计入上限</div>
        <span class="bb-stat-tag">风控</span>
      </article>
    </section>

    <section class="bb-card verify-card">
      <div class="bb-card-head">
        <h3 class="bb-card-title">核销取餐</h3>
        <span class="bb-card-hint">顾客出示 6 位取餐码，输入后回车即可核销</span>
      </div>
      <div class="verify-form">
        <el-input
          v-model="verifyCode"
          placeholder="顾客出示的 6 位取餐码"
          maxlength="6"
          size="large"
          class="verify-input"
          @keyup.enter="handleVerify"
        />
        <el-button type="primary" size="large" round :loading="verifying" @click="handleVerify">核销取餐</el-button>
      </div>
      <p class="verify-tip">取餐码由顾客在「我的订单」中出示，商家凭码核销；商家端不展示取餐码。</p>
    </section>

    <section class="bb-table-card order-table-card">
      <div class="filter-bar">
        <el-select v-model="filterStatus" placeholder="全部状态" clearable class="filter-select" @change="loadOrders">
          <el-option label="待支付" value="pending" />
          <el-option label="待接单" value="to_accept" />
          <el-option label="备餐中" value="preparing" />
          <el-option label="取消申请中" value="cancel_pending" />
          <el-option label="待取餐" value="revealed" />
          <el-option label="已完成" value="done" />
          <el-option label="已取消" value="cancelled" />
        </el-select>
        <el-input v-model="keyword" placeholder="搜索订单号 / 顾客 / 档位" clearable class="filter-search">
          <template #prefix><BbIcon name="search" size="sm" /></template>
        </el-input>
        <span v-if="stats.merchantCancelToday >= stats.merchantCancelLimit" class="cancel-alert">
          <BbIcon name="warning" size="sm" />
          今日主动取消已达上限（{{ stats.merchantCancelToday }}/{{ stats.merchantCancelLimit }}），不能再拒单/主动取消
        </span>
      </div>

      <el-table :data="filteredOrders" v-loading="loading">
        <template #empty>
          <el-empty description="还没有相关订单" :image-size="80" />
        </template>
        <el-table-column type="expand" width="40">
          <template #default="{ row }">
            <div class="order-detail-expand">
              <p><strong>忌口：</strong>{{ row.taboos && row.taboos.length ? row.taboos.join('、') : '无' }}</p>
              <p v-if="row.cancelReason"><strong>取消信息：</strong>{{ row.cancelReason }}
                <span v-if="Number(row.refundAmount) > 0">（已退款 ¥{{ row.refundAmount }}）</span>
                <span v-if="Number(row.compensation) > 0">（赔付券 ¥{{ row.compensation }}）</span>
              </p>
              <p><strong>出餐明细：</strong></p>
              <div class="expand-dishes">
                <template v-if="row.dishes && row.dishes.length">
                  <div v-for="dish in row.dishes" :key="dish.id" class="expand-dish">
                    <div class="expand-dish-img bb-img-placeholder">[图片]</div>
                    <span>{{ dish.name }}</span>
                    <span class="bb-price">¥{{ dish.price }}</span>
                  </div>
                </template>
                <div v-else class="expand-dish">
                  <span>盲盒未开启，共 {{ row.tierDishCount || 0 }} 道菜（菜品保密）</span>
                </div>
              </div>
            </div>
          </template>
        </el-table-column>
        <el-table-column prop="orderNo" label="订单号" min-width="190">
          <template #default="{ row }"><span class="bb-mono order-no">{{ row.orderNo }}</span></template>
        </el-table-column>
        <el-table-column prop="customer" label="顾客" width="110" />
        <el-table-column prop="tier" label="档位" min-width="130" />
        <el-table-column prop="totalPrice" label="金额" width="90">
          <template #default="{ row }"><span class="bb-price">¥{{ row.totalPrice }}</span></template>
        </el-table-column>
        <el-table-column prop="status" label="状态" width="110">
          <template #default="{ row }">
            <span class="bb-chip" :class="statusChip(row.status)">{{ statusText(row.status) }}</span>
          </template>
        </el-table-column>
        <el-table-column prop="createdAt" label="下单时间" min-width="132">
          <template #default="{ row }">{{ formatTime(row.createdAt) }}</template>
        </el-table-column>
        <el-table-column label="操作" width="208">
          <template #default="{ row }">
            <template v-if="row.status === 'to_accept'">
              <el-button type="primary" size="small" round @click="acceptOrder(row)">接单</el-button>
              <el-button type="danger" size="small" plain round @click="rejectOrder(row)">拒单</el-button>
            </template>
            <template v-else-if="row.status === 'preparing'">
              <el-button type="danger" size="small" plain round @click="merchantCancel(row)">取消订单</el-button>
            </template>
            <template v-else-if="row.status === 'cancel_pending'">
              <el-button type="success" size="small" round @click="respondCancel(row, true)">同意取消</el-button>
              <el-button type="warning" size="small" plain round @click="respondCancel(row, false)">拒绝</el-button>
            </template>
            <span v-else class="no-action">—</span>
          </template>
        </el-table-column>
      </el-table>
    </section>

    <Teleport to="#bb-side" defer>
      <div class="bb-metricbar">
        <div class="bb-metric">
          <span class="bb-metric-label">待接单</span>
          <span class="bb-metric-value">{{ pendingCount }}<small>单</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">剩余取消额度</span>
          <span class="bb-metric-value">{{ cancelQuotaLeft }}<small>次</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">今日订单</span>
          <span class="bb-metric-value">{{ stats.todayOrderCount || 0 }}<small>单</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">接单率</span>
          <span class="bb-metric-value">{{ stats.acceptRate ?? 100 }}<small>%</small></span>
        </div>
      </div>

      <div v-if="focusOrder" class="bb-focus">
        <div class="bb-focus-head">
          <span class="bb-focus-ico"><BbIcon name="ticket" /></span>
          <span class="bb-focus-title">{{ focusOrder.orderNo }}</span>
          <span class="bb-chip" :class="statusChip(focusOrder.status)">{{ statusText(focusOrder.status) }}</span>
        </div>
        <div class="bb-focus-row"><BbIcon name="user" />{{ focusOrder.customer || '顾客' }}</div>
        <div class="bb-focus-row"><BbIcon name="tag" />{{ focusOrder.tier || '盲盒档位' }}</div>
        <div class="bb-focus-row"><BbIcon name="clock" />{{ formatTime(focusOrder.createdAt) }}</div>
        <div v-if="focusOrder.status === 'to_accept'" class="focus-actions">
          <el-button type="primary" size="small" round @click="acceptOrder(focusOrder)">接单</el-button>
          <el-button size="small" round @click="rejectOrder(focusOrder)">拒单</el-button>
        </div>
        <div v-else-if="focusOrder.status === 'cancel_pending'" class="focus-actions">
          <el-button type="success" size="small" round @click="respondCancel(focusOrder, true)">同意取消</el-button>
          <el-button size="small" round @click="respondCancel(focusOrder, false)">拒绝</el-button>
        </div>
      </div>
      <div v-else class="bb-card bb-empty">暂无待接单或取消申请中的订单</div>

      <div class="bb-promo">
        <h4>风控规则</h4>
        <p>拒单为商家责任，全额退款；备餐中主动取消全额退款并赔付顾客 5 元券；顾客申请取消获同意后按顾客原因处理，退 90%（扣 10% 违约金）。商家每日拒单/主动取消上限 {{ stats.merchantCancelLimit || 3 }} 次。</p>
      </div>
    </Teleport>

    <el-dialog v-model="verifyResultVisible" title="核销成功" width="480px">
      <div v-if="verifyResult" class="verify-result">
        <div class="result-kv">
          <span class="bb-muted">订单号</span>
          <span class="bb-mono bb-strong">{{ verifyResult.orderNo }}</span>
        </div>
        <div class="result-kv">
          <span class="bb-muted">金额</span>
          <span class="bb-price">¥{{ verifyResult.totalPrice }}</span>
        </div>
        <p class="result-label">出餐明细</p>
        <div class="verify-dishes">
          <div v-for="dish in verifyResult.dishes" :key="dish.id" class="verify-dish">
            <div class="verify-dish-img bb-img-placeholder">[图片]</div>
            <div>
              <div class="bb-strong">{{ dish.name }}</div>
              <div class="verify-dish-price">¥{{ dish.price }}</div>
            </div>
          </div>
        </div>
      </div>
      <template #footer>
        <el-button type="primary" round @click="verifyResultVisible = false">确认</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import api from '../../api'
import BbIcon from '../../components/BbIcon.vue'

const loading = ref(false)
const orders = ref([])
const filterStatus = ref('')
const keyword = ref('')

const filteredOrders = computed(() => {
  const kw = keyword.value.trim().toLowerCase()
  if (!kw) return orders.value
  return orders.value.filter(o =>
    [o.orderNo, o.customer, o.tier].some(v => String(v || '').toLowerCase().includes(kw))
  )
})
const verifyCode = ref('')
const verifying = ref(false)
const verifyResultVisible = ref(false)
const verifyResult = ref(null)
const stats = ref({ merchantCancelToday: 0, merchantCancelLimit: 3 })

const pendingCount = computed(() => orders.value.filter(o => o.status === 'to_accept').length)
const focusOrder = computed(() =>
  orders.value.find(o => o.status === 'cancel_pending') || orders.value.find(o => o.status === 'to_accept') || null
)
const cancelQuotaLeft = computed(() =>
  Math.max(0, (stats.value.merchantCancelLimit || 0) - (stats.value.merchantCancelToday || 0))
)
const todayRevenueText = computed(() => Number(stats.value.todayRevenue || 0).toFixed(2))

const statusMap = {
  pending: { text: '待支付', type: 'warning' },
  to_accept: { text: '待接单', type: 'primary' },
  preparing: { text: '备餐中', type: 'primary' },
  cancel_pending: { text: '取消申请中', type: 'warning' },
  revealed: { text: '待取餐', type: 'success' },
  done: { text: '已完成', type: 'info' },
  cancelled: { text: '已取消', type: 'info' }
}

const chipMap = {
  pending: 'bb-chip--amber',
  to_accept: 'bb-chip--blue',
  preparing: 'bb-chip--violet',
  cancel_pending: 'bb-chip--pink',
  revealed: 'bb-chip--green',
  done: 'bb-chip--gray',
  cancelled: 'bb-chip--gray'
}

function statusText(status) {
  return statusMap[status]?.text || status
}


function statusChip(status) {
  return chipMap[status] || 'bb-chip--gray'
}

function formatTime(time) {
  if (!time) return ''
  return new Date(time).toLocaleString()
}

onMounted(() => {
  loadOrders()
  loadStats()
})

async function loadOrders() {
  loading.value = true
  try {
    orders.value = await api.get('/merchant/orders', {
      params: { status: filterStatus.value }
    })
  } catch (e) {
    console.error(e)
  } finally {
    loading.value = false
  }
}

async function loadStats() {
  try {
    stats.value = await api.get('/merchant/stats')
  } catch (e) {
    console.error(e)
  }
}

async function acceptOrder(row) {
  try {
    await api.post(`/merchant/orders/${row.id}/accept`)
    ElMessage.success('已接单，开始备餐')
    loadOrders()
  } catch (e) {
    console.error(e)
  }
}

async function rejectOrder(row) {
  try {
    await ElMessageBox.confirm('拒单将全额退款给顾客（商家责任），确认拒单？', '拒单', { type: 'warning' })
    await api.post(`/merchant/orders/${row.id}/reject`)
    ElMessage.success('已拒单并全额退款')
    loadOrders()
    loadStats()
  } catch (e) {
    if (e !== 'cancel') console.error(e)
  }
}

async function merchantCancel(row) {
  try {
    await ElMessageBox.confirm(
      '备餐中取消属商家原因：全额退款并赔付顾客 5 元券（记录）。确认取消？',
      '取消订单',
      { type: 'warning' }
    )
    await api.post(`/merchant/orders/${row.id}/cancel`)
    ElMessage.success('已取消并全额退款（赔付 5 元券）')
    loadOrders()
    loadStats()
  } catch (e) {
    if (e !== 'cancel') console.error(e)
  }
}

async function respondCancel(row, agree) {
  const tip = agree
    ? '同意后按顾客原因处理：退 90%（扣 10% 违约金），确认？'
    : '拒绝后订单继续备餐，确认拒绝该取消申请？'
  try {
    await ElMessageBox.confirm(tip, '处理取消申请', { type: 'warning' })
    await api.post(`/merchant/orders/${row.id}/cancel-request/respond`, null, { params: { agree } })
    ElMessage.success(agree ? '已同意取消' : '已拒绝取消申请')
    loadOrders()
  } catch (e) {
    if (e !== 'cancel') console.error(e)
  }
}

async function handleVerify() {
  if (!verifyCode.value || verifyCode.value.length !== 6) {
    ElMessage.warning('请输入 6 位取餐码')
    return
  }
  verifying.value = true
  try {
    const res = await api.post('/merchant/verify', { pickupCode: verifyCode.value })
    verifyResult.value = res
    verifyResultVisible.value = true
    verifyCode.value = ''
    loadOrders()
  } catch (e) {
    console.error(e)
  } finally {
    verifying.value = false
  }
}
</script>

<style scoped>
.verify-card {
  margin-bottom: 14px;
}

.verify-form {
  display: flex;
  gap: 12px;
  align-items: center;
}

.verify-input {
  width: 260px;
}

.verify-tip {
  margin: 10px 0 0;
  font-size: 12px;
  color: var(--bb-muted);
}

.order-table-card {
  margin-bottom: 4px;
}

.filter-bar {
  display: flex;
  gap: 12px;
  align-items: center;
  flex-wrap: wrap;
  padding: 12px 0 4px;
}

.filter-select {
  width: 160px;
}

.filter-search {
  width: 240px;
}

.cancel-alert {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 5px 12px;
  border-radius: var(--bb-r-small);
  background: #fbe8ee;
  color: #cf5878;
  font-size: 11.5px;
  font-weight: 600;
}

.no-action {
  color: #c3cddd;
}

.order-detail-expand {
  padding: 12px 16px;
  margin: 8px 12px;
  background: #f6f9ff;
  border-radius: var(--bb-r-small);
  font-size: 12.5px;
  color: #4c577a;
}

.order-detail-expand p {
  margin: 4px 0;
}

.expand-dishes {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  margin-top: 8px;
}

.expand-dish {
  display: flex;
  align-items: center;
  gap: 8px;
  background: #fff;
  padding: 8px;
  border-radius: var(--bb-r-small);
  border: 1px solid var(--bb-line);
}

.expand-dish-img {
  width: 60px;
  height: 60px;
  border-radius: 10px;
}

.verify-result {
  padding: 2px 0;
}

.result-kv {
  display: flex;
  align-items: baseline;
  gap: 10px;
  padding: 6px 0;
  font-size: 13px;
}

.result-label {
  margin: 10px 0 0;
  font-size: 12px;
  color: var(--bb-muted);
}

.verify-dishes {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  margin-top: 10px;
}

.verify-dish {
  display: flex;
  gap: 12px;
  background: #f6f9ff;
  border: 1px solid var(--bb-line);
  padding: 10px 12px;
  border-radius: var(--bb-r-inner);
  align-items: center;
}

.verify-dish-img {
  width: 72px;
  height: 72px;
  border-radius: 10px;
}

.verify-dish-price {
  margin-top: 4px;
  color: var(--bb-muted);
  font-size: 12px;
}

.focus-actions {
  display: flex;
  gap: 8px;
  margin-top: 12px;
}

.focus-actions .el-button + .el-button {
  margin-left: 0;
}

.order-no {
  font-size: 11.5px;
  letter-spacing: .2px;
  white-space: nowrap;
}
</style>
