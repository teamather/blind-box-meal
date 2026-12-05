<template>
  <div class="bb-bg login-bg">
    <div class="login-shell">
      <!-- 左侧品牌面板 -->
      <section class="login-brand">
        <div class="login-brand-logo">
          <svg viewBox="0 0 24 24" aria-hidden="true">
            <path
              d="M2.25 15a4.5 4.5 0 0 0 4.5 4.5H18a3.75 3.75 0 0 0 1.332-7.257 3 3 0 0 0-3.758-3.848 5.25 5.25 0 0 0-10.233 2.33A4.502 4.502 0 0 0 2.25 15Z"
              fill="#fff"
              opacity=".92"
            />
          </svg>
          <span>吃什么盲盒</span>
        </div>

        <h1 class="login-h1">把「今天吃什么」<br />交给一次开盒</h1>
        <p class="login-lead">选档位 · 勾忌口 · 随机出餐 · 凭码取餐</p>

        <ul class="login-points">
          <li>
            <span class="pt-ico"><BbIcon name="shield" /></span>
            <span><b>忌口可控</b>抽取前过滤，随机也不踩雷</span>
          </li>
          <li>
            <span class="pt-ico"><BbIcon name="key" /></span>
            <span><b>开盒前保密</b>取餐码只在揭晓后出现</span>
          </li>
          <li>
            <span class="pt-ico"><BbIcon name="money" /></span>
            <span><b>价格透明</b>开盒即见单点参考价与省下金额</span>
          </li>
        </ul>

        <div class="login-foot">校园及周边小餐饮 · 到店自取</div>
      </section>

      <!-- 右侧表单 -->
      <section class="login-form-side">
        <h2 class="login-title">欢迎回来</h2>
        <p class="login-sub">登录后即可挑选今日盲盒</p>

        <el-tabs v-model="activeTab" stretch>
          <el-tab-pane label="登录" name="login">
            <el-form :model="loginForm" label-position="top" @keyup.enter="handleLogin">
              <el-form-item label="用户名">
                <el-input v-model="loginForm.username" maxlength="50" placeholder="请输入用户名" clearable />
              </el-form-item>
              <el-form-item label="密码">
                <el-input v-model="loginForm.password" type="password" maxlength="100" placeholder="请输入密码" show-password />
              </el-form-item>
              <el-button type="primary" size="large" round class="login-submit" :loading="loading" @click="handleLogin">
                登录
              </el-button>
            </el-form>
          </el-tab-pane>

          <el-tab-pane label="注册" name="register">
            <el-form :model="registerForm" label-position="top" @keyup.enter="handleRegister">
              <el-form-item label="用户名">
                <el-input v-model="registerForm.username" maxlength="50" placeholder="请输入用户名" clearable />
              </el-form-item>
              <el-form-item label="密码">
                <el-input v-model="registerForm.password" type="password" maxlength="100" placeholder="请输入密码" show-password />
              </el-form-item>
              <el-form-item label="昵称">
                <el-input v-model="registerForm.nickname" maxlength="50" placeholder="选填" clearable />
              </el-form-item>
              <el-button type="primary" size="large" round class="login-submit" :loading="loading" @click="handleRegister">
                注册
              </el-button>
            </el-form>
          </el-tab-pane>
        </el-tabs>

        <div class="demo-accounts">
          <p class="demo-title">快速体验 · 点击账号一键登录</p>
          <div class="account-buttons">
            <button
              v-for="acc in demoAccounts"
              :key="acc.username"
              class="acc-btn"
              :class="`acc-btn--${acc.tone}`"
              type="button"
              :disabled="loading"
              @click="demoLogin(acc)"
            >
              <span class="acc-role">{{ acc.label }}</span>
              <span class="acc-cred">{{ acc.username }}{{ acc.password ? ' / ' + acc.password : '（口令见 README）' }}</span>
            </button>
          </div>
        </div>
      </section>
    </div>
  </div>
</template>

<script setup>
import { ref, reactive, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { ElMessage } from 'element-plus'
import api from '../api'
import { useUserStore } from '../store/user'
import BbIcon from '../components/BbIcon.vue'

const router = useRouter()
const userStore = useUserStore()

const activeTab = ref('login')
const loading = ref(false)

onMounted(() => {
  try {
    const flash = sessionStorage.getItem('blind_box_flash')
    if (flash) {
      sessionStorage.removeItem('blind_box_flash')
      ElMessage.warning(flash)
    }
  } catch (e) {
    // 隐私模式等无法访问 sessionStorage 时忽略
  }
})

const loginForm = reactive({
  username: '',
  password: ''
})

const registerForm = reactive({
  username: '',
  password: '',
  nickname: ''
})

// 演示口令不入库：构建时通过环境变量 VITE_DEMO_PASSWORD 注入，未设置时只显示账号名
const DEMO_PASSWORD = import.meta.env.VITE_DEMO_PASSWORD || ''

const demoAccounts = [
  { label: '管理员', username: 'admin', password: DEMO_PASSWORD, tone: 'ink' },
  { label: '顾客', username: 'test', password: DEMO_PASSWORD, tone: 'violet' },
  { label: '商家 · 川味小厨', username: 'shop1', password: DEMO_PASSWORD, tone: 'blue' },
  { label: '商家 · 轻食沙拉', username: 'shop2', password: DEMO_PASSWORD, tone: 'teal' }
]

/** 统一登录：按角色跳转对应首页 */
async function doLogin(username, password) {
  loading.value = true
  try {
    const res = await api.post('/auth/login', { username, password })
    userStore.setAuth(res.token, res.user)
    ElMessage.success(`登录成功：${res.user.nickname || res.user.username}`)
    if (res.user.role === 'merchant') {
      router.push('/merchant/orders')
    } else if (res.user.role === 'admin') {
      router.push('/admin/users')
    } else {
      router.push('/')
    }
  } catch (e) {
    console.error(e)
  } finally {
    loading.value = false
  }
}

async function handleLogin() {
  if (!loginForm.username || !loginForm.password) {
    ElMessage.warning('请输入用户名和密码')
    return
  }
  await doLogin(loginForm.username, loginForm.password)
}

/** 点击演示账号：填入表单并直接登录 */
async function demoLogin(acc) {
  loginForm.username = acc.username
  loginForm.password = acc.password
  if (!acc.password) {
    ElMessage.warning('演示口令请查看 README「演示账号」，或在构建时设置 VITE_DEMO_PASSWORD')
    return
  }
  await doLogin(acc.username, acc.password)
}

async function handleRegister() {
  if (!registerForm.username || !registerForm.password) {
    ElMessage.warning('请输入用户名和密码')
    return
  }
  loading.value = true
  try {
    await api.post('/auth/register', registerForm)
    ElMessage.success('注册成功，请登录')
    activeTab.value = 'login'
    loginForm.username = registerForm.username
    loginForm.password = registerForm.password
  } finally {
    loading.value = false
  }
}
</script>

<style scoped>
.login-bg {
  display: grid;
  place-items: center;
  padding: 28px 22px;
}

.login-shell {
  width: 100%;
  max-width: 940px;
  display: grid;
  grid-template-columns: 380px minmax(0, 1fr);
  background: #fff;
  border-radius: var(--bb-r-shell);
  box-shadow: var(--bb-shadow-shell);
  overflow: hidden;
}

/* ---------- 左侧品牌 ---------- */
.login-brand {
  position: relative;
  overflow: hidden;
  padding: 34px 30px;
  color: #fff;
  background:
    radial-gradient(220px 180px at 82% 8%, rgba(255, 255, 255, .26), rgba(255, 255, 255, 0) 70%),
    linear-gradient(150deg, #8f74f8 0%, #6150ec 48%, #4a32ed 100%);
}

.login-brand::after {
  content: "";
  position: absolute;
  right: -70px;
  bottom: -90px;
  width: 230px;
  height: 230px;
  border-radius: 50%;
  background: rgba(255, 255, 255, .10);
}

.login-brand-logo {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13.5px;
  font-weight: 600;
  letter-spacing: .2px;
}

.login-brand-logo svg {
  width: 24px;
  height: 24px;
}

.login-h1 {
  margin: 34px 0 0;
  font-size: 26px;
  line-height: 1.42;
  font-weight: 600;
  letter-spacing: -.3px;
}

.login-lead {
  margin: 12px 0 0;
  font-size: 12.5px;
  color: rgba(255, 255, 255, .82);
}

.login-points {
  list-style: none;
  margin: 28px 0 0;
  padding: 0;
  display: flex;
  flex-direction: column;
  gap: 13px;
  position: relative;
  z-index: 1;
}

.login-points li {
  display: flex;
  align-items: center;
  gap: 10px;
  font-size: 12px;
  color: rgba(255, 255, 255, .9);
}

.login-points b {
  font-weight: 600;
  margin-right: 4px;
}

.pt-ico {
  width: 30px;
  height: 30px;
  flex: none;
  display: grid;
  place-items: center;
  border-radius: 10px;
  background: rgba(255, 255, 255, .18);
}

.pt-ico :deep(svg) {
  width: 16px;
  height: 16px;
}

.login-foot {
  margin-top: 30px;
  font-size: 11px;
  color: rgba(255, 255, 255, .66);
}

/* ---------- 右侧表单 ---------- */
.login-form-side {
  padding: 34px 36px 30px;
}

.login-title {
  margin: 0;
  font-size: 22px;
  line-height: 28px;
  font-weight: 600;
  color: #1f2949;
  letter-spacing: -.3px;
}

.login-sub {
  margin: 6px 0 18px;
  font-size: 12.5px;
  color: var(--bb-muted);
}

.login-submit {
  width: 100%;
  margin-top: 4px;
}

.demo-accounts {
  margin-top: 22px;
  padding-top: 18px;
  border-top: 1px dashed var(--bb-line);
}

.demo-title {
  margin: 0 0 10px;
  font-size: 11.5px;
  color: var(--bb-muted);
}

.account-buttons {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 8px;
}

.acc-btn {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  padding: 9px 12px;
  border: 1px solid var(--bb-line-2);
  border-radius: var(--bb-r-small);
  background: #fbfcff;
  cursor: pointer;
  transition: transform .16s ease, border-color .16s ease, background .16s ease;
}

.acc-btn:hover:not(:disabled) {
  transform: translateY(-1px);
  border-color: #cfd8f5;
  background: #fff;
}

.acc-btn:disabled {
  opacity: .6;
  cursor: not-allowed;
}

.acc-role {
  font-size: 12px;
  font-weight: 600;
  color: #2b365c;
  white-space: nowrap;
}

.acc-cred {
  font-size: 11px;
  color: var(--bb-muted);
  font-variant-numeric: tabular-nums;
}

.acc-btn--violet .acc-role { color: #5b4fe7; }
.acc-btn--blue .acc-role { color: #3d55d6; }
.acc-btn--teal .acc-role { color: #12a3a5; }
.acc-btn--ink .acc-role { color: #2d2a92; }

@media (max-width: 860px) {
  .login-shell {
    grid-template-columns: minmax(0, 1fr);
    max-width: 460px;
  }

  .login-brand {
    padding: 26px 24px;
  }

  .login-h1 {
    margin-top: 18px;
    font-size: 22px;
  }

  .login-points,
  .login-foot {
    display: none;
  }

  .login-form-side {
    padding: 24px;
  }

  .account-buttons {
    grid-template-columns: minmax(0, 1fr);
  }
}
</style>
