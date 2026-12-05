<template>
  <AppShell
    title="晒单评价"
    :subtitle="order ? `${order.shopName || '盲盒订单'} · 分享这盒的开盒体验` : '为已完成的盲盒订单打分晒图'"
    tag="顾客端"
    :nav="railNav"
  >
    <template #actions>
      <button class="bb-icon-btn" type="button" title="返回订单" aria-label="返回订单" @click="router.push('/orders')">
        <BbIcon name="arrow-left" />
      </button>
    </template>

    <div v-if="order" class="review-card">
      <div class="bb-card-head">
        <h3 class="bb-card-title">订单回顾</h3>
        <span class="bb-card-hint">共 {{ order.dishes?.length || 0 }} 道菜</span>
      </div>
      <div class="dish-review-list">
        <div v-for="dish in order.dishes" :key="dish.id" class="dish-review-item">
          <div class="dish-review-img bb-img-placeholder">[图片]</div>
          <span class="dish-review-name">{{ dish.name }}</span>
          <span class="dish-review-price">单点 <span class="bb-price">¥{{ dish.price }}</span></span>
        </div>
      </div>

      <div class="bb-divider" />

      <el-form label-position="top">
        <el-form-item label="评分">
          <el-rate v-model="form.rating" :max="5" size="large" />
        </el-form-item>
        <el-form-item label="评价内容">
          <el-input
            v-model="form.content"
            type="textarea"
            :rows="4"
            placeholder="说说你的盲盒体验吧"
            maxlength="500"
            show-word-limit
          />
        </el-form-item>
        <el-form-item label="上传图片（最多 3 张）">
          <el-upload
            :http-request="uploadFile"
            list-type="picture-card"
            accept="image/*"
            :limit="3"
            :on-success="handleUploadSuccess"
            :on-remove="handleRemove"
            :file-list="fileList"
          >
            <BbIcon name="plus" />
          </el-upload>
        </el-form-item>
      </el-form>

      <el-button type="primary" size="large" round class="submit-btn" :loading="submitting" @click="submitReview">
        提交评价
      </el-button>
    </div>

    <el-empty v-else description="订单信息加载中或不存在" />

    <!-- 右侧信息栏 -->
    <template #side>
      <div class="bb-profile">
        <span class="bb-avatar">{{ displayName.slice(0, 1) }}</span>
        <div class="bb-profile-meta">
          <span class="bb-profile-name">{{ displayName }}</span>
          <span class="bb-profile-sub">顾客 · 晒单评价</span>
        </div>
      </div>

      <div class="bb-metricbar">
        <div class="bb-metric">
          <span class="bb-metric-label">当前评分</span>
          <span class="bb-metric-value">{{ form.rating }}<small>星</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">已写</span>
          <span class="bb-metric-value">{{ form.content.length }}<small>字</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">已传图</span>
          <span class="bb-metric-value">{{ form.images.length }}<small>张</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">盒内</span>
          <span class="bb-metric-value">{{ order?.dishes?.length || 0 }}<small>道</small></span>
        </div>
      </div>

      <div class="bb-focus">
        <div class="bb-focus-head">
          <span class="bb-focus-ico"><BbIcon name="box" /></span>
          <span class="bb-focus-title">{{ order?.shopName || '盲盒订单' }}</span>
        </div>
        <div class="bb-focus-row"><BbIcon name="tag" />{{ order?.tierTitle || '盲盒档位' }}</div>
        <div class="bb-focus-row"><BbIcon name="clock" />{{ formatTime(order?.createdAt) }}</div>
        <div class="bb-focus-row"><BbIcon name="money" />实付 <span class="bb-price">¥{{ order?.totalPrice ?? '—' }}</span></div>
      </div>

      <div class="bb-promo">
        <h4>真实晒单帮助更多食客</h4>
        <p>评价将展示在店铺菜品池，真实打分与图片帮助后来者判断盲盒口味；晒单不可重复提交，请确认无误后提交。</p>
      </div>
    </template>
  </AppShell>
</template>

<script setup>
import { ref, onMounted, computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import api from '../api'
import { useUserStore } from '../store/user'
import AppShell from '../components/AppShell.vue'
import BbIcon from '../components/BbIcon.vue'

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()
const orderId = Number(route.query.order_id)

const order = ref(null)
const form = ref({
  rating: 5,
  content: '',
  images: []
})
const fileList = ref([])
const submitting = ref(false)

const railNav = [
  { to: '/', label: '首页', icon: 'grid' },
  { to: '/orders', label: '我的订单', icon: 'list' },
  { to: '/reveal', label: '开盒揭晓', icon: 'box' }
]

const displayName = computed(() => userStore.user?.nickname || userStore.user?.username || '食客')

function formatTime(time) {
  if (!time) return '—'
  return new Date(time).toLocaleString()
}

onMounted(async () => {
  if (!orderId) {
    ElMessage.error('订单参数错误')
    router.push('/orders')
    return
  }
  try {
    order.value = await api.get(`/orders/${orderId}`)
  } catch (e) {
    console.error(e)
  }
})

// 图片上传：走 axios 实例（自动携带登录 token），后端返回 {code,msg,data:{url}}
async function uploadFile(options) {
  const fd = new FormData()
  fd.append('file', options.file)
  try {
    const res = await api.post('/upload', fd)
    options.onSuccess({ url: res.url })
  } catch (e) {
    options.onError(e)
    console.error(e)
  }
}

function handleUploadSuccess(response) {
  if (response?.url) {
    form.value.images.push(response.url)
  }
}

function handleRemove(file) {
  const url = file.response?.url || file.url
  form.value.images = form.value.images.filter(u => u !== url)
}

async function submitReview() {
  if (!form.value.rating) {
    ElMessage.warning('请选择评分')
    return
  }
  submitting.value = true
  try {
    await api.post(`/orders/${orderId}/review`, form.value)
    ElMessage.success('评价成功')
    router.push('/orders')
  } catch (e) {
    console.error(e)
  } finally {
    submitting.value = false
  }
}
</script>

<style scoped>
.review-card {
  background: #fff;
  border: 1px solid var(--bb-line-2);
  border-radius: var(--bb-r-card);
  box-shadow: var(--bb-shadow-soft);
  padding: 18px 20px 22px;
}

.dish-review-list {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(280px, 1fr));
  gap: 10px;
}

.dish-review-item {
  display: flex;
  align-items: center;
  gap: 12px;
  background: #f6f8fe;
  border: 1px solid var(--bb-line-2);
  border-radius: var(--bb-r-inner);
  padding: 8px 12px;
}

.dish-review-img {
  width: 56px;
  height: 56px;
  border-radius: var(--bb-r-small);
  flex: none;
}

.dish-review-name {
  font-size: 13.5px;
  font-weight: 600;
  color: #26325a;
}

.dish-review-price {
  margin-left: auto;
  font-size: 12px;
  color: var(--bb-muted);
}

.submit-btn {
  width: 100%;
  margin-top: 18px;
}
</style>
