<template>
  <section class="bb-stats">
    <article class="bb-stat bb-stat--violet">
      <div class="bb-stat-top">
        <span class="bb-stat-label">用户总数</span>
        <span class="bb-stat-icon"><BbIcon name="users" /></span>
      </div>
      <div class="bb-stat-value">{{ statTotal }} <small>个</small></div>
      <div class="bb-stat-foot">按当前筛选口径统计</div>
      <span class="bb-stat-tag">全平台</span>
    </article>

    <article class="bb-stat bb-stat--blue">
      <div class="bb-stat-top">
        <span class="bb-stat-label">顾客</span>
        <span class="bb-stat-icon"><BbIcon name="user" /></span>
      </div>
      <div class="bb-stat-value">{{ statCustomers }} <small>个</small></div>
      <div class="bb-stat-foot">下单与开盒的主要用户</div>
    </article>

    <article class="bb-stat bb-stat--teal">
      <div class="bb-stat-top">
        <span class="bb-stat-label">商家</span>
        <span class="bb-stat-icon"><BbIcon name="store" /></span>
      </div>
      <div class="bb-stat-value">{{ statMerchants }} <small>个</small></div>
      <div class="bb-stat-foot">创建时需填店铺名与地址</div>
    </article>

    <article class="bb-stat bb-stat--ink">
      <div class="bb-stat-top">
        <span class="bb-stat-label">管理员</span>
        <span class="bb-stat-icon"><BbIcon name="shield" /></span>
      </div>
      <div class="bb-stat-value">{{ statAdmins }} <small>个</small></div>
      <div class="bb-stat-foot">自身账号不可禁用删除</div>
    </article>

    <article class="bb-stat stat-rose">
      <div class="bb-stat-top">
        <span class="bb-stat-label">已禁用</span>
        <span class="bb-stat-icon"><BbIcon name="ban" /></span>
      </div>
      <div class="bb-stat-value">{{ statDisabled }} <small>个</small></div>
      <div class="bb-stat-foot">禁用后登录会话即时失效</div>
    </article>
  </section>

  <div class="bb-table-card">
    <div class="table-head">
      <h3 class="bb-card-title">账号列表</h3>
      <el-button type="primary" :icon="Plus" @click="openCreateDialog">新增用户</el-button>
    </div>

    <div class="filter-bar">
      <el-select v-model="filterRole" placeholder="全部角色" clearable style="width: 150px;" @change="loadUsers">
        <el-option label="顾客" value="customer" />
        <el-option label="商家" value="merchant" />
        <el-option label="管理员" value="admin" />
      </el-select>
      <el-input
        v-model="keyword"
        placeholder="按用户名 / 昵称搜索"
        clearable
        style="width: 220px;"
        @keyup.enter="loadUsers"
        @clear="loadUsers"
      />
      <el-button type="primary" plain @click="loadUsers">查询</el-button>
    </div>

    <el-table :data="users" v-loading="loading" stripe>
      <el-table-column prop="id" label="ID" width="56" class-name="bb-mono" />
      <el-table-column prop="username" label="用户名" min-width="112">
        <template #default="{ row }">
          <span class="bb-strong">{{ row.username }}</span>
        </template>
      </el-table-column>
      <el-table-column prop="nickname" label="昵称" min-width="112">
        <template #default="{ row }">{{ row.nickname || '—' }}</template>
      </el-table-column>
      <el-table-column label="角色" width="100">
        <template #default="{ row }">
          <span class="bb-chip" :class="roleChip(row.role)">{{ roleText(row.role) }}</span>
        </template>
      </el-table-column>
      <el-table-column prop="shop" label="店铺" min-width="118">
        <template #default="{ row }">{{ row.shop || '—' }}</template>
      </el-table-column>
      <el-table-column label="状态" width="100">
        <template #default="{ row }">
          <el-switch
            v-model="row.status"
            :active-value="1"
            :inactive-value="0"
            :disabled="row.id === myId"
            @change="toggleStatus(row)"
          />
        </template>
      </el-table-column>
      <el-table-column prop="createdAt" label="创建时间" width="112">
        <template #default="{ row }">{{ formatTime(row.createdAt) }}</template>
      </el-table-column>
      <el-table-column label="操作" width="126">
        <template #default="{ row }">
          <el-button link type="primary" :disabled="row.id === myId" @click="openEditDialog(row)">编辑</el-button>
          <el-button link type="danger" :disabled="row.id === myId" @click="deleteUser(row)">删除</el-button>
        </template>
      </el-table-column>
    </el-table>
  </div>

  <!-- 新增/编辑弹窗 -->
  <el-dialog v-model="dialogVisible" :title="isEdit ? `编辑用户「${form.username}」` : '新增用户'" width="560px">
    <el-form :model="form" label-width="110px">
      <el-form-item label="用户名" required>
        <el-input v-model="form.username" :disabled="isEdit" maxlength="50" placeholder="登录用户名" />
      </el-form-item>
      <el-form-item :label="isEdit ? '重置密码' : '密码'" :required="!isEdit">
        <el-input v-model="form.password" type="password" show-password maxlength="100"
          :placeholder="isEdit ? '留空则不修改密码' : '登录密码'" />
      </el-form-item>
      <el-form-item label="昵称">
        <el-input v-model="form.nickname" maxlength="50" placeholder="选填" />
      </el-form-item>
      <el-form-item label="角色" required>
        <el-radio-group v-model="form.role">
          <el-radio-button value="customer">顾客</el-radio-button>
          <el-radio-button value="merchant">商家</el-radio-button>
          <el-radio-button value="admin">管理员</el-radio-button>
        </el-radio-group>
      </el-form-item>
      <template v-if="form.role === 'merchant'">
        <el-form-item label="店铺名称" required>
          <el-input v-model="form.shopName" maxlength="100" placeholder="新商家的店铺名（如：老街烧烤）" />
        </el-form-item>
        <el-form-item label="店铺地址">
          <el-input v-model="form.shopAddress" maxlength="200" placeholder="选填" />
        </el-form-item>
      </template>
    </el-form>
    <template #footer>
      <el-button @click="dialogVisible = false">取消</el-button>
      <el-button type="primary" :loading="saving" @click="saveUser">保存</el-button>
    </template>
  </el-dialog>

  <Teleport to="#bb-side" defer>
    <div class="bb-metricbar">
      <div class="bb-metric">
        <span class="bb-metric-label">总账号</span>
        <span class="bb-metric-value">{{ statTotal }}<small>个</small></span>
      </div>
      <div class="bb-metric">
        <span class="bb-metric-label">顾客</span>
        <span class="bb-metric-value">{{ statCustomers }}<small>个</small></span>
      </div>
      <div class="bb-metric">
        <span class="bb-metric-label">商家</span>
        <span class="bb-metric-value">{{ statMerchants }}<small>个</small></span>
      </div>
      <div class="bb-metric">
        <span class="bb-metric-label">已禁用</span>
        <span class="bb-metric-value">{{ statDisabled }}<small>个</small></span>
      </div>
    </div>

    <div v-if="myAccount" class="bb-focus">
      <div class="bb-focus-head">
        <span class="bb-focus-ico"><BbIcon name="key" /></span>
        <span class="bb-focus-title">我的管理账号</span>
      </div>
      <div class="bb-focus-row"><BbIcon name="user" />{{ myAccount.username }}{{ myAccount.nickname ? ` · ${myAccount.nickname}` : '' }}</div>
      <div class="bb-focus-row"><BbIcon name="shield" />ID {{ myAccount.id }} · 不可禁用或删除</div>
    </div>

    <div v-if="disabledUsers.length" class="bb-focus">
      <div class="bb-focus-head">
        <span class="bb-focus-ico"><BbIcon name="ban" /></span>
        <span class="bb-focus-title">已禁用账号</span>
        <span class="bb-chip bb-chip--pink">{{ disabledUsers.length }} 个</span>
      </div>
      <div v-for="u in disabledUsers.slice(0, 3)" :key="u.id" class="bb-focus-row">
        <BbIcon name="user" />{{ u.username }}{{ u.shop ? ` · ${u.shop}` : '' }}
      </div>
    </div>
    <div v-else class="bb-card bb-empty">当前没有处于禁用状态的账号</div>

    <div class="bb-promo">
      <h4>账号维护规则</h4>
      <p>存在订单或评价等业务数据的账号无法删除，请改用禁用；商家账号必须填写店铺名称；当前登录的管理员自身不可禁用与删除。</p>
    </div>
  </Teleport>
</template>

<script setup>
import { ref, computed, onMounted, reactive } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Plus } from '@element-plus/icons-vue'
import api from '../../api'
import { useUserStore } from '../../store/user'
import BbIcon from '../../components/BbIcon.vue'

const userStore = useUserStore()
const myId = userStore.user?.id

const loading = ref(false)
const users = ref([])
const filterRole = ref('')
const keyword = ref('')
const dialogVisible = ref(false)
const isEdit = ref(false)
const saving = ref(false)
const currentId = ref(null)
const originalRole = ref('')

const roleMap = {
  customer: { text: '顾客', type: 'info' },
  merchant: { text: '商家', type: 'warning' },
  admin: { text: '管理员', type: 'danger' }
}

function roleText(role) {
  return roleMap[role]?.text || role
}


function formatTime(time) {
  if (!time) return ''
  const d = new Date(time)
  if (Number.isNaN(d.getTime())) return String(time).slice(0, 16)
  const pad = n => String(n).padStart(2, '0')
  return `${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`
}

const statTotal = computed(() => users.value.length)
const statCustomers = computed(() => users.value.filter(u => u.role === 'customer').length)
const statMerchants = computed(() => users.value.filter(u => u.role === 'merchant').length)
const statAdmins = computed(() => users.value.filter(u => u.role === 'admin').length)
const disabledUsers = computed(() => users.value.filter(u => u.status === 0))
const statDisabled = computed(() => disabledUsers.value.length)
const myAccount = computed(() => users.value.find(u => u.id === myId))

function roleChip(role) {
  if (role === 'admin') return 'bb-chip--violet'
  if (role === 'merchant') return 'bb-chip--blue'
  return 'bb-chip--gray'
}

const form = reactive({
  username: '',
  password: '',
  nickname: '',
  role: 'customer',
  shopName: '',
  shopAddress: ''
})

onMounted(() => {
  loadUsers()
})

async function loadUsers() {
  loading.value = true
  try {
    users.value = await api.get('/admin/users', {
      params: { role: filterRole.value || undefined, keyword: keyword.value || undefined }
    })
  } catch (e) {
    console.error(e)
  } finally {
    loading.value = false
  }
}

function resetForm() {
  form.username = ''
  form.password = ''
  form.nickname = ''
  form.role = 'customer'
  form.shopName = ''
  form.shopAddress = ''
}

function openCreateDialog() {
  isEdit.value = false
  currentId.value = null
  originalRole.value = ''
  resetForm()
  dialogVisible.value = true
}

function openEditDialog(row) {
  isEdit.value = true
  currentId.value = row.id
  originalRole.value = row.role
  form.username = row.username
  form.password = ''
  form.nickname = row.nickname || ''
  form.role = row.role
  // 编辑既有商家时回填当前店铺信息，避免只改昵称/密码也被要求重填或误清空
  form.shopName = row.shop || ''
  form.shopAddress = row.shopAddress || ''
  dialogVisible.value = true
}

async function saveUser() {
  if (!form.username) {
    ElMessage.warning('请输入用户名')
    return
  }
  if (!isEdit.value && !form.password) {
    ElMessage.warning('请输入密码')
    return
  }
  if (form.role === 'merchant' && !form.shopName && (!isEdit.value || originalRole.value !== 'merchant')) {
    ElMessage.warning('商家账号必须填写店铺名称')
    return
  }
  saving.value = true
  try {
    const body = {
      username: form.username,
      nickname: form.nickname,
      role: form.role,
      shopName: form.shopName,
      shopAddress: form.shopAddress
    }
    if (form.password) body.password = form.password
    if (isEdit.value) {
      await api.put(`/admin/users/${currentId.value}`, body)
      ElMessage.success('保存成功')
    } else {
      await api.post('/admin/users', body)
      ElMessage.success('创建成功')
    }
    dialogVisible.value = false
    loadUsers()
  } catch (e) {
    console.error(e)
  } finally {
    saving.value = false
  }
}

async function toggleStatus(row) {
  const targetStatus = row.status
  if (targetStatus === 0) {
    try {
      await ElMessageBox.confirm(
        `禁用「${row.username}」后该账号将无法登录，现有会话也会失效。确认禁用？`,
        '禁用账号',
        { type: 'warning' }
      )
    } catch (e) {
      row.status = 1
      return
    }
  }
  try {
    await api.put(`/admin/users/${row.id}`, { status: targetStatus })
    ElMessage.success(targetStatus === 1 ? '已启用' : '已禁用')
  } catch (e) {
    // 失败或取消时回滚开关
    row.status = targetStatus === 1 ? 0 : 1
    console.error(e)
  }
}

async function deleteUser(row) {
  try {
    await ElMessageBox.confirm(
      `确定删除用户「${row.username}」吗？存在订单/评价等业务数据的账号无法删除，可改用禁用。`,
      '提示',
      { type: 'warning' }
    )
    await api.delete(`/admin/users/${row.id}`)
    ElMessage.success('删除成功')
    loadUsers()
  } catch (e) {
    if (e !== 'cancel') console.error(e)
  }
}
</script>

<style scoped>
.stat-rose {
  background:
    radial-gradient(90px 80px at 58% 102%, rgba(255, 255, 255, .28), rgba(255, 255, 255, 0) 72%),
    linear-gradient(140deg, #f9779f 0%, #ef5c8c 52%, #dd4d7c 100%);
  box-shadow: 0 13px 26px rgba(239, 92, 140, .22);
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

.bb-focus-head .bb-chip {
  margin-left: auto;
  margin-top: 6px;
}
</style>
