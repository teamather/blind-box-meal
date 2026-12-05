import { defineStore } from 'pinia'
import { ref, computed } from 'vue'

const VALID_ROLES = ['customer', 'merchant', 'admin']

function safeGet(key) {
  try {
    return localStorage.getItem(key)
  } catch (e) {
    return null
  }
}

function safeSet(key, value) {
  try {
    localStorage.setItem(key, value)
  } catch (e) {
    // 隐私模式/存储配额满时忽略，保证页面可用
  }
}

function safeRemove(key) {
  try {
    localStorage.removeItem(key)
  } catch (e) {
    // ignore
  }
}

function readStoredUser() {
  try {
    const parsed = JSON.parse(safeGet('blind_box_user') || 'null')
    if (!parsed || typeof parsed !== 'object' || !VALID_ROLES.includes(parsed.role)) {
      return null
    }
    return parsed
  } catch (e) {
    return null
  }
}

export const useUserStore = defineStore('user', () => {
  const token = ref(safeGet('blind_box_token') || '')
  const user = ref(readStoredUser())
  // token 与合法用户信息必须同时存在，避免本地存储损坏导致白屏/路由反复重定向
  if (!user.value || !token.value) {
    token.value = ''
    user.value = null
    safeRemove('blind_box_token')
    safeRemove('blind_box_user')
  }

  const isLoggedIn = computed(() => !!token.value && !!user.value)
  const isCustomer = computed(() => user.value?.role === 'customer')
  const isMerchant = computed(() => user.value?.role === 'merchant')
  const isAdmin = computed(() => user.value?.role === 'admin')

  function setAuth(t, u) {
    const safeUser = u
      ? { id: u.id, username: u.username, nickname: u.nickname, role: u.role, status: u.status }
      : null
    token.value = t
    user.value = safeUser
    safeSet('blind_box_token', t)
    safeSet('blind_box_user', JSON.stringify(safeUser))
  }

  function logout() {
    token.value = ''
    user.value = null
    safeRemove('blind_box_token')
    safeRemove('blind_box_user')
  }

  return {
    token,
    user,
    isLoggedIn,
    isCustomer,
    isMerchant,
    isAdmin,
    setAuth,
    logout
  }
})
