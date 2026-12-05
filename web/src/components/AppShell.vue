<template>
  <div class="bb-bg">
    <div class="bb-shell" :class="{ 'bb-shell--solo': !$slots.side }">
      <main class="bb-main">
        <header class="bb-brandbar">
          <div class="bb-brand">
            <svg class="bb-brand-mark" viewBox="0 0 24 24" aria-hidden="true">
              <defs>
                <linearGradient id="bbLogoGrad" x1="0" y1="0" x2="1" y2="1">
                  <stop offset="0" stop-color="#b7c3ff" />
                  <stop offset="1" stop-color="#8b96fa" />
                </linearGradient>
              </defs>
              <path
                d="M2.25 15a4.5 4.5 0 0 0 4.5 4.5H18a3.75 3.75 0 0 0 1.332-7.257 3 3 0 0 0-3.758-3.848 5.25 5.25 0 0 0-10.233 2.33A4.502 4.502 0 0 0 2.25 15Z"
                fill="url(#bbLogoGrad)"
              />
              <circle cx="17.4" cy="8.3" r="1.25" fill="#fff" opacity=".55" />
            </svg>
            <span>{{ brand }}</span>
            <span v-if="tag" class="bb-brand-sub">{{ tag }}</span>
          </div>

          <div class="bb-brandbar-acts">
            <slot name="actions" />
            <button
              v-if="showBell"
              class="bb-icon-btn"
              type="button"
              :title="bellTitle"
              :aria-label="bellTitle"
              @click="$emit('bell-click')"
            >
              <BbIcon name="bell" />
              <span v-if="bellDot" class="dot" />
            </button>
            <button class="bb-icon-btn" type="button" title="退出登录" aria-label="退出登录" @click="handleLogout">
              <BbIcon name="logout" />
            </button>
          </div>
        </header>

        <nav v-if="nav && nav.length" class="bb-rail" aria-label="主导航">
          <RouterLink
            v-for="item in nav"
            :key="item.to"
            :to="item.to"
            class="bb-rail-btn"
            :class="{ active: isActive(item.to) }"
            :title="item.label"
            :aria-label="item.label"
          >
            <BbIcon :name="item.icon" />
          </RouterLink>
        </nav>

        <h1 class="bb-title">{{ title }}</h1>
        <p v-if="subtitle" class="bb-title-sub">{{ subtitle }}</p>

        <div v-if="tabs && tabs.length" class="bb-tabs" role="tablist">
          <button
            v-for="item in tabs"
            :key="item.value"
            class="bb-tab"
            :class="{ active: item.value === modelValue }"
            type="button"
            role="tab"
            :aria-selected="item.value === modelValue"
            @click="$emit('update:modelValue', item.value)"
          >
            {{ item.label }}
            <span v-if="item.count !== undefined" class="bb-tab-count">{{ item.count }}</span>
          </button>
        </div>
        <div v-else class="bb-tabs-spacer" />

        <slot />
      </main>

      <aside v-if="$slots.side" id="bb-side" class="bb-side">
        <slot name="side" />
      </aside>
    </div>
  </div>
</template>

<script setup>
import { useRoute, useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import api from '../api'
import { useUserStore } from '../store/user'
import BbIcon from './BbIcon.vue'

const props = defineProps({
  title: { type: String, required: true },
  subtitle: { type: String, default: '' },
  brand: { type: String, default: '吃什么盲盒' },
  tag: { type: String, default: '' },
  nav: { type: Array, default: () => [] },
  tabs: { type: Array, default: () => [] },
  modelValue: { type: [String, Number], default: '' },
  showBell: { type: Boolean, default: false },
  bellDot: { type: Boolean, default: false },
  bellTitle: { type: String, default: '通知' }
})

defineEmits(['update:modelValue', 'bell-click'])

const route = useRoute()
const router = useRouter()
const userStore = useUserStore()

function isActive(to) {
  const path = route.path
  return path === to || (to !== '/' && path.startsWith(to))
}

async function handleLogout() {
  try {
    await api.post('/auth/logout')
  } catch (e) {
    // token 可能已失效，忽略即可
  }
  userStore.logout()
  ElMessage.success('已退出登录')
  router.push('/login')
}
</script>

<style scoped>
.bb-tabs-spacer {
  height: 18px;
}

.bb-tab-count {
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

.bb-tab.active .bb-tab-count {
  background: #dfe4ff;
  color: #3d55d6;
}
</style>
