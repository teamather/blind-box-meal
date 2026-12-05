<template>
  <div class="merchant-page">
    <div class="tier-toolbar">
      <div class="tier-toolbar-meta">
        <h3 class="bb-card-title">档位列表</h3>
        <span class="bb-card-hint">共 {{ tiers.length }} 档，启用 {{ enabledCount }} 档；顾客只能下单已启用的档位</span>
      </div>
      <el-button type="primary" round :icon="Plus" @click="openAddDialog">新增档位</el-button>
    </div>

    <div v-if="tiers.length === 0 && !loading" class="bb-card bb-empty">
      还没有配置盲盒档位，点右上角新增第一档
    </div>

    <div v-else class="tier-list" v-loading="loading">
      <div v-for="tier in tiers" :key="tier.id" class="tier-row" :class="{ 'tier-row--off': tier.enabled !== 1 }">
        <span class="tier-mark"><BbIcon name="box" size="lg" /></span>

        <div class="tier-info">
          <div class="tier-head">
            <h4 class="tier-name">{{ tier.title }}</h4>
            <span class="bb-chip bb-chip--violet">每盒 {{ tier.dishCount }} 道菜</span>
            <span class="bb-chip" :class="availableCount(tier) > 0 ? 'bb-chip--green' : 'bb-chip--pink'">
              {{ availableCount(tier) > 0 ? `当前可开约 ${availableCount(tier)} 份` : '库存不足一盒' }}
            </span>
            <span class="bb-chip" :class="tier.enabled === 1 ? 'bb-chip--blue' : 'bb-chip--gray'">
              {{ tier.enabled === 1 ? '已启用' : '已停用' }}
            </span>
          </div>
          <p class="tier-desc">{{ tier.description || '随机搭配，开盒前不预告菜品' }}</p>
        </div>

        <div class="tier-side">
          <div class="tier-price"><span class="sym">¥</span>{{ tier.price }}</div>
          <el-switch v-model="tier.enabled" :active-value="1" :inactive-value="0" @change="updateEnabled(tier)" />
          <div class="tier-ops">
            <el-button link type="primary" @click="openEditDialog(tier)">编辑</el-button>
            <el-button link type="danger" @click="deleteTier(tier)">删除</el-button>
          </div>
        </div>
      </div>
    </div>

    <Teleport to="#bb-side" defer>
      <div class="bb-metricbar">
        <div class="bb-metric">
          <span class="bb-metric-label">档位总数</span>
          <span class="bb-metric-value">{{ tiers.length }}<small>档</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">已启用</span>
          <span class="bb-metric-value">{{ enabledCount }}<small>档</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">最低价</span>
          <span class="bb-metric-value">{{ priceRange.min }}</span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">最高价</span>
          <span class="bb-metric-value">{{ priceRange.max }}</span>
        </div>
      </div>

      <div v-if="topTier" class="bb-focus">
        <div class="bb-focus-head">
          <span class="bb-focus-ico"><BbIcon name="sparkle" /></span>
          <span class="bb-focus-title">{{ topTier.title }}</span>
          <span class="bb-chip bb-chip--green">供餐最足</span>
        </div>
        <div class="bb-focus-row"><BbIcon name="tag" />¥{{ topTier.price }} · 每盒 {{ topTier.dishCount }} 道</div>
        <div class="bb-focus-row"><BbIcon name="box" />按当前库存约可开 {{ availableCount(topTier) }} 份</div>
      </div>
      <div v-else class="bb-card bb-empty">暂无启用中的档位，先新增并启用一档</div>

      <div class="bb-promo">
        <h4>档位配置建议</h4>
        <p>每盒道数越大，对菜品池库存要求越高：可开份数按「在售且有库存的菜品，每 dishCount 道抽一盒」估算。停用档位不影响已支付订单，仅让顾客无法新下该档。</p>
      </div>
    </Teleport>

    <el-dialog v-model="dialogVisible" :title="isEdit ? '编辑档位' : '新增档位'" width="520px">
      <el-form :model="form" label-width="100px">
        <el-form-item label="档位名称">
          <el-input v-model="form.title" maxlength="100" show-word-limit placeholder="如 9.9 元单菜盲盒" />
        </el-form-item>
        <el-form-item label="价格">
          <el-input-number v-model="form.price" :min="0" :max="99999999" :precision="2" style="width: 100%;" />
        </el-form-item>
        <el-form-item label="每盒道数">
          <el-input-number v-model="form.dishCount" :min="1" :max="10" :step="1" style="width: 100%;" />
        </el-form-item>
        <el-form-item label="描述">
          <el-input v-model="form.description" type="textarea" :rows="3" maxlength="500" show-word-limit placeholder="档位描述" />
        </el-form-item>
        <el-form-item label="启用">
          <el-switch v-model="form.enabled" :active-value="1" :inactive-value="0" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button round @click="dialogVisible = false">取消</el-button>
        <el-button type="primary" round :loading="saving" @click="saveTier">保存</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, reactive } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Plus } from '@element-plus/icons-vue'
import api from '../../api'
import BbIcon from '../../components/BbIcon.vue'
import { availableBoxes as calcAvailableBoxes } from '../../utils/availability'

const loading = ref(false)
const tiers = ref([])
const dishes = ref([])
const dialogVisible = ref(false)
const isEdit = ref(false)
const saving = ref(false)
const currentId = ref(null)

const form = reactive({
  title: '',
  price: 9.9,
  dishCount: 1,
  description: '',
  enabled: 1
})

const enabledTiers = computed(() => tiers.value.filter(t => t.enabled === 1))
const enabledCount = computed(() => enabledTiers.value.length)
const priceRange = computed(() => {
  if (!tiers.value.length) return { min: '—', max: '—' }
  const prices = tiers.value.map(t => Number(t.price || 0))
  return { min: `¥${Math.min(...prices)}`, max: `¥${Math.max(...prices)}` }
})
const topTier = computed(() => {
  if (!enabledTiers.value.length) return null
  return enabledTiers.value.reduce((best, t) => (availableCount(t) > availableCount(best) ? t : best), enabledTiers.value[0])
})

onMounted(() => {
  loadData()
})

async function loadData() {
  loading.value = true
  try {
    const [tierRes, dishRes] = await Promise.all([
      api.get('/merchant/tiers'),
      api.get('/merchant/dishes')
    ])
    tiers.value = tierRes
    dishes.value = dishRes
  } catch (e) {
    console.error(e)
  } finally {
    loading.value = false
  }
}

function availableCount(tier) {
  const onSaleDishes = dishes.value.filter(d => d.onSale === 1 && d.stock > 0)
  return calcAvailableBoxes(onSaleDishes, tier.dishCount)
}

function openAddDialog() {
  isEdit.value = false
  currentId.value = null
  form.title = ''
  form.price = 9.9
  form.dishCount = 1
  form.description = ''
  form.enabled = 1
  dialogVisible.value = true
}

function openEditDialog(tier) {
  isEdit.value = true
  currentId.value = tier.id
  form.title = tier.title
  form.price = tier.price
  form.dishCount = tier.dishCount
  form.description = tier.description
  form.enabled = tier.enabled
  dialogVisible.value = true
}

async function saveTier() {
  if (!form.title) {
    ElMessage.warning('请输入档位名称')
    return
  }
  if (form.title.length > 100) {
    ElMessage.warning('档位名称不能超过 100 个字符')
    return
  }
  saving.value = true
  try {
    if (isEdit.value) {
      await api.put(`/merchant/tiers/${currentId.value}`, form)
    } else {
      await api.post('/merchant/tiers', form)
    }
    ElMessage.success('保存成功')
    dialogVisible.value = false
    loadData()
  } catch (e) {
    console.error(e)
  } finally {
    saving.value = false
  }
}

async function deleteTier(tier) {
  try {
    await ElMessageBox.confirm(`确定删除「${tier.title}」吗？`, '提示', { type: 'warning' })
    await api.delete(`/merchant/tiers/${tier.id}`)
    ElMessage.success('删除成功')
    loadData()
  } catch (e) {
    if (e !== 'cancel') console.error(e)
  }
}

async function updateEnabled(tier) {
  try {
    await api.put(`/merchant/tiers/${tier.id}`, { enabled: tier.enabled })
  } catch (e) {
    console.error(e)
    loadData()
  }
}
</script>

<style scoped>
.tier-toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
  padding: 14px 18px;
  margin-bottom: 12px;
  background: #fff;
  border: 1px solid var(--bb-line-2);
  border-radius: var(--bb-r-inner);
  box-shadow: var(--bb-shadow-soft);
}

.tier-toolbar-meta {
  display: flex;
  align-items: baseline;
  gap: 10px;
  flex-wrap: wrap;
}

.tier-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
  min-height: 120px;
}

.tier-row {
  display: grid;
  grid-template-columns: 46px minmax(0, 1fr) auto;
  align-items: center;
  gap: 14px;
  padding: 14px 18px;
  background: #fff;
  border: 1px solid var(--bb-line-2);
  border-radius: var(--bb-r-inner);
  box-shadow: var(--bb-shadow-soft);
  transition: transform .18s ease, box-shadow .18s ease;
}

.tier-row:hover {
  transform: translateY(-2px);
  box-shadow: 0 16px 32px rgba(82, 95, 160, .1);
}

.tier-row--off {
  background: #fbfcff;
}

.tier-row--off .tier-mark {
  color: #b3bdd6;
  background: #eef2fb;
  box-shadow: none;
}

.tier-mark {
  width: 46px;
  height: 46px;
  display: grid;
  place-items: center;
  border-radius: 13px;
  color: #fff;
  background: linear-gradient(140deg, #9b7bf8 0%, #5b4fe7 100%);
  box-shadow: 0 10px 20px rgba(101, 79, 232, .26);
}

.tier-head {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 8px;
}

.tier-name {
  margin: 0;
  font-size: 15px;
  line-height: 20px;
  font-weight: 600;
  color: #26325a;
}

.tier-desc {
  margin: 6px 0 0;
  font-size: 12px;
  line-height: 17px;
  color: var(--bb-muted);
}

.tier-side {
  display: flex;
  align-items: center;
  gap: 16px;
}

.tier-price {
  color: var(--bb-indigo);
  font-weight: 600;
  font-size: 24px;
  line-height: 28px;
  letter-spacing: -.5px;
  font-variant-numeric: tabular-nums;
}

.tier-price .sym {
  font-size: 13px;
  margin-right: 1px;
}

.tier-ops {
  display: flex;
  gap: 4px;
}

.bb-focus-head .bb-chip {
  margin-left: auto;
  margin-top: 6px;
}

@media (max-width: 720px) {
  .tier-row {
    grid-template-columns: 40px minmax(0, 1fr);
  }

  .tier-side {
    grid-column: 1 / -1;
    justify-content: space-between;
  }
}
</style>
