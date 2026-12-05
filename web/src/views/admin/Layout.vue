<template>
  <AppShell
    tag="管理端"
    :nav="nav"
    :title="pageTitle"
    subtitle="平台监管与异常处置"
  >
    <router-view />

    <template #side>
      <div class="bb-profile">
        <span class="bb-avatar bb-avatar--ink">{{ adminName.slice(0, 1) }}</span>
        <div class="bb-profile-meta">
          <span class="bb-profile-name">{{ adminName }}</span>
          <span class="bb-profile-sub">管理员 · 平台监管</span>
        </div>
      </div>

      <div class="bb-card side-note">
        <h3 class="bb-card-title">监管范围</h3>
        <p>账号与角色维护、全平台订单处置、售后仲裁与操作日志审计。所有敏感操作均会留痕。</p>
      </div>
    </template>
  </AppShell>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue'
import { useRoute } from 'vue-router'
import api from '../../api'
import AppShell from '../../components/AppShell.vue'
import { useUserStore } from '../../store/user'

const route = useRoute()
const userStore = useUserStore()

const nav = [
  { to: '/admin/users', label: '账号管理', icon: 'users' },
  { to: '/admin/orders', label: '订单运营', icon: 'shield' }
]

const titleMap = {
  '/admin/users': '用户与角色管理',
  '/admin/orders': '订单运营'
}
const pageTitle = computed(() => titleMap[route.path] || '管理后台')

const adminName = ref(userStore.user?.nickname || '管理员')

onMounted(async () => {
  try {
    const profile = await api.get('/auth/profile')
    adminName.value = profile.nickname || '管理员'
  } catch (e) {
    console.error(e)
  }
})
</script>

<style scoped>
.side-note {
  margin-bottom: 2px;
}

.side-note p {
  margin: 8px 0 0;
  font-size: 11.5px;
  line-height: 1.7;
  color: #5b6581;
}
</style>
