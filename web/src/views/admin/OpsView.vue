<template>
  <div class="bb-tabs" role="tablist">
    <button type="button" class="bb-tab" :class="{ active: activeTab === 'orders' }" @click="activeTab = 'orders'">
      全部订单<span class="tab-count">{{ orders.length }}</span>
    </button>
    <button type="button" class="bb-tab" :class="{ active: activeTab === 'afterSales' }" @click="activeTab = 'afterSales'">
      售后审批<span class="tab-count">{{ pendingAfterSales.length }}</span>
    </button>
    <button type="button" class="bb-tab" :class="{ active: activeTab === 'logs' }" @click="activeTab = 'logs'">
      操作日志<span class="tab-count">{{ logs.length }}</span>
    </button>
  </div>

  <template v-if="activeTab === 'orders'">
    <section class="bb-stats">
      <article class="bb-stat bb-stat--blue">
        <div class="bb-stat-top">
          <span class="bb-stat-label">订单总量</span>
          <span class="bb-stat-icon"><BbIcon name="ticket" /></span>
        </div>
        <div class="bb-stat-value">{{ orders.length }} <small>单</small></div>
        <div class="bb-stat-foot">待支付 {{ countStatus('pending') }} · 已取消 {{ countStatus('cancelled') }}</div>
        <span class="bb-stat-tag">全平台</span>
      </article>

      <article class="bb-stat bb-stat--violet">
        <div class="bb-stat-top">
          <span class="bb-stat-label">流程进行中</span>
          <span class="bb-stat-icon"><BbIcon name="pulse" /></span>
        </div>
        <div class="bb-stat-value">{{ activeOrderCount }} <small>单</small></div>
        <div class="bb-stat-foot">盲盒未开阶段可强制取消</div>
        <span class="bb-stat-tag">可处置</span>
      </article>

      <article class="bb-stat bb-stat--teal">
        <div class="bb-stat-top">
          <span class="bb-stat-label">完成流水</span>
          <span class="bb-stat-icon"><BbIcon name="wallet" /></span>
        </div>
        <div class="bb-stat-value">¥ {{ revenueTotal.toFixed(2) }}</div>
        <div class="bb-stat-foot">已完成 {{ countStatus('done') }} · 待取餐 {{ countStatus('revealed') }}</div>
      </article>
    </section>

    <div class="bb-table-card">
      <div class="table-head">
        <h3 class="bb-card-title">全平台订单</h3>
        <span class="bb-card-hint">强制取消将按责任判定退款并写入日志</span>
      </div>
      <div class="filter-bar">
        <el-select v-model="orderFilter" placeholder="全部状态" clearable style="width: 170px;" @change="loadOrders">
          <el-option label="待支付" value="pending" />
          <el-option label="待接单" value="to_accept" />
          <el-option label="备餐中" value="preparing" />
          <el-option label="取消申请中" value="cancel_pending" />
          <el-option label="待取餐" value="revealed" />
          <el-option label="已完成" value="done" />
          <el-option label="已取消" value="cancelled" />
        </el-select>
      </div>
      <el-table :data="orders" v-loading="loadingOrders" stripe>
        <el-table-column prop="id" label="ID" width="60" class-name="bb-mono" />
        <el-table-column prop="orderNo" label="订单号" min-width="155" class-name="bb-mono" />
        <el-table-column prop="customer" label="顾客" width="100" />
        <el-table-column prop="shopName" label="店铺" min-width="110" />
        <el-table-column prop="tier" label="档位" min-width="130" />
        <el-table-column prop="totalPrice" label="金额" width="90">
          <template #default="{ row }"><span class="bb-price">¥{{ row.totalPrice }}</span></template>
        </el-table-column>
        <el-table-column label="状态" width="110">
          <template #default="{ row }">
            <span class="bb-chip" :class="statusChip(row.status)">{{ statusText(row.status) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="取消/退款" min-width="180">
          <template #default="{ row }">
            <span v-if="row.cancelReason" class="cell-text">{{ row.cancelReason }}</span>
            <span v-else class="cell-muted">—</span>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="120">
          <template #default="{ row }">
            <el-button
              v-if="isCancellable(row.status)"
              link
              type="danger"
              @click="openForceCancel(row)"
            >强制取消</el-button>
            <span v-else class="cell-muted">—</span>
          </template>
        </el-table-column>
      </el-table>
    </div>
  </template>

  <template v-if="activeTab === 'afterSales'">
    <div class="bb-table-card">
      <div class="table-head">
        <h3 class="bb-card-title">售后审批</h3>
        <span class="bb-card-hint">待处理 {{ pendingAfterSales.length }} 笔，退款金额不得超过订单实付</span>
      </div>
      <el-table :data="afterSales" v-loading="loadingAfterSales" stripe>
        <el-table-column prop="id" label="ID" width="60" class-name="bb-mono" />
        <el-table-column prop="orderNo" label="订单号" min-width="150" class-name="bb-mono" />
        <el-table-column prop="customer" label="顾客" width="100" />
        <el-table-column prop="shopName" label="店铺" min-width="110" />
        <el-table-column prop="reason" label="售后原因" min-width="150" />
        <el-table-column prop="description" label="说明" min-width="140">
          <template #default="{ row }">{{ row.description || '—' }}</template>
        </el-table-column>
        <el-table-column prop="totalPrice" label="订单金额" width="100">
          <template #default="{ row }"><span class="bb-price">¥{{ row.totalPrice }}</span></template>
        </el-table-column>
        <el-table-column label="状态" width="100">
          <template #default="{ row }">
            <span class="bb-chip" :class="afterSaleChip(row.status)">{{ afterSaleText(row.status) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="处理" width="150">
          <template #default="{ row }">
            <el-button v-if="row.status === 'pending'" link type="primary" @click="openHandleAfterSale(row)">处理</el-button>
            <span v-else class="cell-muted">
              {{ row.status === 'approved' ? `已退款 ¥${row.refundAmount}` : (row.note || '—') }}
            </span>
          </template>
        </el-table-column>
      </el-table>
    </div>
  </template>

  <template v-if="activeTab === 'logs'">
    <div class="bb-table-card">
      <div class="table-head">
        <h3 class="bb-card-title">操作日志</h3>
        <span class="bb-card-hint">强制取消与售后处理均在此留痕</span>
      </div>
      <el-table :data="logs" v-loading="loadingLogs" stripe>
        <el-table-column prop="id" label="ID" width="70" class-name="bb-mono" />
        <el-table-column prop="username" label="操作人" width="120">
          <template #default="{ row }"><span class="bb-strong">{{ row.username }}</span></template>
        </el-table-column>
        <el-table-column prop="action" label="动作" width="160">
          <template #default="{ row }"><span class="bb-chip bb-chip--gray">{{ row.action }}</span></template>
        </el-table-column>
        <el-table-column prop="orderId" label="订单ID" width="90">
          <template #default="{ row }">{{ row.orderId || '—' }}</template>
        </el-table-column>
        <el-table-column prop="detail" label="详情" min-width="260" />
        <el-table-column prop="createdAt" label="时间" min-width="160">
          <template #default="{ row }">{{ formatTime(row.createdAt) }}</template>
        </el-table-column>
      </el-table>
    </div>
  </template>

  <!-- 强制取消弹窗 -->
  <el-dialog v-model="forceCancelVisible" title="强制取消（盲盒未开阶段）" width="520px">
    <div v-if="forceTarget" class="dialog-info">
      <p class="dialog-info-main">订单 {{ forceTarget.orderNo }}</p>
      <p>{{ forceTarget.customer }} @ {{ forceTarget.shopName }}</p>
      <p>金额 <span class="bb-price">¥{{ forceTarget.totalPrice }}</span> · 状态 {{ statusText(forceTarget.status) }}</p>
    </div>
    <el-form label-width="110px" style="margin-top: 12px;">
      <el-form-item label="责任判定" required>
        <el-radio-group v-model="forceForm.liability">
          <el-radio-button value="customer">顾客责任</el-radio-button>
          <el-radio-button value="merchant">商家责任</el-radio-button>
          <el-radio-button value="system">系统责任</el-radio-button>
        </el-radio-group>
      </el-form-item>
      <el-form-item label="处理说明">
        <el-input v-model="forceForm.reason" type="textarea" :rows="2" maxlength="200" show-word-limit placeholder="备注（可选）" />
      </el-form-item>
    </el-form>
    <p class="dialog-tip">
      退款按责任判定：顾客责任退 90%（扣 10%）；商家责任全额退并赔付 5 元券；系统责任全额退。操作将写入日志。
    </p>
    <template #footer>
      <el-button @click="forceCancelVisible = false">取消</el-button>
      <el-button type="danger" :loading="forceLoading" @click="submitForceCancel">确认强制取消</el-button>
    </template>
  </el-dialog>

  <!-- 售后处理弹窗 -->
  <el-dialog v-model="handleAsVisible" title="处理售后申请" width="520px">
    <div v-if="handleTarget" class="dialog-info">
      <p class="dialog-info-main">订单 {{ handleTarget.orderNo }}（订单金额 <span class="bb-price">¥{{ handleTarget.totalPrice }}</span>）</p>
      <p>原因：{{ handleTarget.reason }} · {{ handleTarget.description || '无说明' }}</p>
    </div>
    <el-form label-width="110px" style="margin-top: 12px;">
      <el-form-item label="处理结果" required>
        <el-radio-group v-model="handleForm.approve">
          <el-radio :value="true">同意退款</el-radio>
          <el-radio :value="false">拒绝</el-radio>
        </el-radio-group>
      </el-form-item>
      <el-form-item v-if="handleForm.approve" label="退款金额">
        <el-input-number v-model="handleForm.refundAmount" :min="0.01" :precision="2" :max="Number(handleTarget?.totalPrice || 0)" style="width: 100%;" />
        <div class="dialog-tip">最多不超过订单实付 ¥{{ handleTarget?.totalPrice }}</div>
      </el-form-item>
      <el-form-item label="处理备注">
        <el-input v-model="handleForm.note" type="textarea" :rows="2" maxlength="400" show-word-limit placeholder="备注（可选）" />
      </el-form-item>
    </el-form>
    <template #footer>
      <el-button @click="handleAsVisible = false">取消</el-button>
      <el-button type="primary" :loading="handleLoading" @click="submitHandleAfterSale">提交</el-button>
    </template>
  </el-dialog>

  <Teleport to="#bb-side" defer>
    <div class="bb-metricbar">
      <div class="bb-metric">
        <span class="bb-metric-label">订单总量</span>
        <span class="bb-metric-value">{{ orders.length }}<small>单</small></span>
      </div>
      <div class="bb-metric">
        <span class="bb-metric-label">进行中</span>
        <span class="bb-metric-value">{{ activeOrderCount }}<small>单</small></span>
      </div>
      <div class="bb-metric">
        <span class="bb-metric-label">待售后</span>
        <span class="bb-metric-value">{{ pendingAfterSales.length }}<small>笔</small></span>
      </div>
      <div class="bb-metric">
        <span class="bb-metric-label">操作日志</span>
        <span class="bb-metric-value">{{ logs.length }}<small>条</small></span>
      </div>
    </div>

    <div v-if="pendingAfterSales.length" class="bb-focus">
      <div class="bb-focus-head">
        <span class="bb-focus-ico"><BbIcon name="warning" /></span>
        <span class="bb-focus-title">待审批售后</span>
        <span class="bb-chip bb-chip--amber">{{ pendingAfterSales.length }} 笔</span>
      </div>
      <div v-for="a in pendingAfterSales.slice(0, 3)" :key="a.id" class="bb-focus-row">
        <BbIcon name="doc" />{{ a.orderNo }} · {{ a.reason }}
      </div>
    </div>
    <div v-else class="bb-card bb-empty">暂无待审批的售后申请</div>

    <div v-if="activeOrderCount" class="bb-focus">
      <div class="bb-focus-head">
        <span class="bb-focus-ico"><BbIcon name="pulse" /></span>
        <span class="bb-focus-title">流程中的订单</span>
      </div>
      <div class="bb-focus-row"><BbIcon name="clock" />待接单 {{ countStatus('to_accept') }} · 备餐 {{ countStatus('preparing') }}</div>
      <div class="bb-focus-row"><BbIcon name="shield" />取消申请待裁决 {{ countStatus('cancel_pending') }} 笔</div>
    </div>

    <div class="bb-promo">
      <h4>退款责任判定规则</h4>
      <p>顾客责任退 90%（扣 10%）；商家责任全额退并赔付 5 元券；系统责任全额退。强制取消仅适用于盲盒未开阶段，处理结果均写入操作日志。</p>
    </div>
  </Teleport>
</template>

<script setup>
import { ref, computed, onMounted, reactive } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import api from '../../api'
import BbIcon from '../../components/BbIcon.vue'

const activeTab = ref('orders')

const statusMap = {
  pending: { text: '待支付', type: 'warning' },
  to_accept: { text: '待接单', type: 'primary' },
  preparing: { text: '备餐中', type: 'primary' },
  cancel_pending: { text: '取消申请中', type: 'warning' },
  revealed: { text: '待取餐', type: 'success' },
  done: { text: '已完成', type: 'info' },
  cancelled: { text: '已取消', type: 'info' }
}
const cancellableStatuses = ['pending', 'to_accept', 'preparing', 'cancel_pending']

function statusText(s) {
  return statusMap[s]?.text || s
}
function isCancellable(s) {
  return cancellableStatuses.includes(s)
}
function afterSaleText(s) {
  return { pending: '待处理', approved: '已退款', rejected: '已拒绝' }[s] || s
}
function formatTime(t) {
  if (!t) return ''
  return new Date(t).toLocaleString()
}

function statusChip(s) {
  return {
    pending: 'bb-chip--amber',
    to_accept: 'bb-chip--blue',
    preparing: 'bb-chip--blue',
    cancel_pending: 'bb-chip--pink',
    revealed: 'bb-chip--green',
    done: 'bb-chip--gray',
    cancelled: 'bb-chip--gray'
  }[s] || 'bb-chip--gray'
}
function afterSaleChip(s) {
  return {
    pending: 'bb-chip--amber',
    approved: 'bb-chip--green',
    rejected: 'bb-chip--gray'
  }[s] || 'bb-chip--gray'
}

// 订单
const orders = ref([])
const loadingOrders = ref(false)
const orderFilter = ref('')
const forceCancelVisible = ref(false)
const forceTarget = ref(null)
const forceLoading = ref(false)
const forceForm = reactive({ liability: 'system', reason: '' })

// 售后
const afterSales = ref([])
const loadingAfterSales = ref(false)
const handleAsVisible = ref(false)
const handleTarget = ref(null)
const handleLoading = ref(false)
const handleForm = reactive({ approve: true, refundAmount: 0, note: '' })

// 日志
const logs = ref([])
const loadingLogs = ref(false)

function countStatus(s) {
  return orders.value.filter(o => o.status === s).length
}
const activeOrderCount = computed(() => orders.value.filter(o => cancellableStatuses.includes(o.status)).length)
const pendingAfterSales = computed(() => afterSales.value.filter(a => a.status === 'pending'))
const revenueTotal = computed(() =>
  orders.value
    .filter(o => ['done', 'revealed'].includes(o.status))
    .reduce((sum, o) => sum + Number(o.totalPrice || 0), 0)
)

onMounted(() => {
  loadOrders()
  loadAfterSales()
  loadLogs()
})

async function loadOrders() {
  loadingOrders.value = true
  try {
    orders.value = await api.get('/admin/orders', { params: { status: orderFilter.value || undefined } })
  } catch (e) {
    console.error(e)
  } finally {
    loadingOrders.value = false
  }
}

async function openForceCancel(row) {
  forceTarget.value = row
  forceForm.liability = 'system'
  forceForm.reason = ''
  forceCancelVisible.value = true
}

async function submitForceCancel() {
  forceLoading.value = true
  try {
    await api.post(`/admin/orders/${forceTarget.value.id}/force-cancel`, forceForm)
    ElMessage.success('已强制取消并记录日志')
    forceCancelVisible.value = false
    loadOrders()
    loadLogs()
  } catch (e) {
    console.error(e)
  } finally {
    forceLoading.value = false
  }
}

async function loadAfterSales() {
  loadingAfterSales.value = true
  try {
    afterSales.value = await api.get('/admin/after-sales')
  } catch (e) {
    console.error(e)
  } finally {
    loadingAfterSales.value = false
  }
}

function openHandleAfterSale(row) {
  handleTarget.value = row
  handleForm.approve = true
  handleForm.refundAmount = Number(row.totalPrice)
  handleForm.note = ''
  handleAsVisible.value = true
}

async function submitHandleAfterSale() {
  handleLoading.value = true
  try {
    await api.post(`/admin/after-sales/${handleTarget.value.id}/handle`, handleForm)
    ElMessage.success('处理完成')
    handleAsVisible.value = false
    loadAfterSales()
    loadOrders()
    loadLogs()
  } catch (e) {
    console.error(e)
  } finally {
    handleLoading.value = false
  }
}

async function loadLogs() {
  loadingLogs.value = true
  try {
    logs.value = await api.get('/admin/logs')
  } catch (e) {
    console.error(e)
  } finally {
    loadingLogs.value = false
  }
}
</script>

<style scoped>
.tab-count {
  display: inline-block;
  margin-left: 4px;
  padding: 0 5px;
  border-radius: 6px;
  background: #e6ebfa;
  color: #5c6888;
  font-size: 10px;
  line-height: 15px;
  font-weight: 600;
}

.bb-tab.active .tab-count {
  background: #dfe4ff;
  color: #3d55d6;
}

.table-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 12px 4px 10px;
}

.filter-bar {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  padding: 0 4px 14px;
}

.cell-text {
  font-size: 12px;
  color: #5b6581;
}

.cell-muted {
  color: var(--bb-muted-2);
}

.dialog-info {
  background: #f4f7ff;
  border: 1px solid var(--bb-line);
  border-radius: var(--bb-r-small);
  padding: 12px 14px;
  font-size: 12.5px;
  color: var(--bb-ink-3);
}

.dialog-info p {
  margin: 0 0 4px;
}

.dialog-info p:last-child {
  margin-bottom: 0;
}

.dialog-info-main {
  font-weight: 600;
  color: #26325a;
}

.dialog-tip {
  margin: 8px 0 0;
  font-size: 11.5px;
  line-height: 1.65;
  color: var(--bb-muted);
}

.bb-focus-head .bb-chip {
  margin-left: auto;
  margin-top: 6px;
}
</style>
