<template>
  <AppShell
    tag="商家端"
    :nav="railNav"
    :title="pageTitle"
    :subtitle="pageSubtitle"
  >
    <router-view />

    <template #side>
      <div class="bb-profile">
        <span class="bb-avatar bb-avatar--ink">{{ (shop?.name || '商').slice(0, 1) }}</span>
        <div class="bb-profile-meta">
          <span class="bb-profile-name">{{ shop?.name || '商家后台' }}</span>
          <span class="bb-profile-sub">{{ shop?.address || '店铺地址待补充' }}</span>
        </div>
      </div>
      <div class="notice-card">
        <div class="notice-head">
          <BbIcon name="info" size="sm" />
          <span>店铺公告</span>
        </div>
        <p class="notice-text">{{ shop?.notice || '暂无公告，建议补充营业时间与取餐须知' }}</p>
      </div>
    </template>
  </AppShell>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { useRoute } from 'vue-router'
import api from '../../api'
import AppShell from '../../components/AppShell.vue'
import BbIcon from '../../components/BbIcon.vue'

const route = useRoute()

const shop = ref(null)

const railNav = [
  { to: '/merchant/orders', label: '订单处理', icon: 'ticket' },
  { to: '/merchant/dishes', label: '菜品池', icon: 'bowl' },
  { to: '/merchant/tiers', label: '盲盒档位', icon: 'box' },
  { to: '/merchant/stats', label: '营业统计', icon: 'chart' }
]

const titleMap = {
  '/merchant/orders': '订单处理',
  '/merchant/dishes': '菜品池',
  '/merchant/tiers': '盲盒档位',
  '/merchant/stats': '营业统计'
}

const pageTitle = computed(() => titleMap[route.path] || '商家后台')

const pageSubtitle = computed(() => {
  if (!shop.value) return '盲盒订单的接单、备餐与核销工作台'
  return `${shop.value.name || '商家后台'} · ${shop.value.address || '到店自取'}`
})

onMounted(async () => {
  try {
    shop.value = await api.get('/merchant/shop')
  } catch (e) {
    console.error(e)
  }
})
</script>

<style scoped>
.notice-card {
  border-radius: var(--bb-r-inner);
  background: #f4f7ff;
  border: 1px solid var(--bb-line);
  padding: 12px 14px;
}

.notice-head {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  font-weight: 600;
  color: #3d486d;
}

.notice-head :deep(svg) {
  color: #4f67f2;
}

.notice-text {
  margin: 8px 0 0;
  font-size: 11.5px;
  line-height: 1.7;
  color: #5b6581;
}
</style>
