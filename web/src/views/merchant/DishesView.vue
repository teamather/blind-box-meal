<template>
  <div class="merchant-page">
    <section class="bb-stats">
      <article class="bb-stat bb-stat--violet">
        <div class="bb-stat-top">
          <span class="bb-stat-label">在售菜品</span>
          <span class="bb-stat-icon"><BbIcon name="bowl" /></span>
        </div>
        <div class="bb-stat-value">{{ onSaleCount }} <small>道</small></div>
        <div class="bb-stat-foot">菜品池共 {{ dishes.length }} 道，下架不出餐</div>
        <span class="bb-stat-tag">在售</span>
      </article>

      <article class="bb-stat bb-stat--blue">
        <div class="bb-stat-top">
          <span class="bb-stat-label">库存总量</span>
          <span class="bb-stat-icon"><BbIcon name="box" /></span>
        </div>
        <div class="bb-stat-value">{{ stockTotal }} <small>份</small></div>
        <div class="bb-stat-foot">每次出餐扣减 1 份库存</div>
        <span class="bb-stat-tag">全店</span>
      </article>

      <article class="bb-stat bb-stat--teal">
        <div class="bb-stat-top">
          <span class="bb-stat-label">低库存预警</span>
          <span class="bb-stat-icon"><BbIcon name="thermo" /></span>
        </div>
        <div class="bb-stat-value">{{ lowStockList.length }} <small>道</small></div>
        <div class="bb-stat-foot">在售且库存不足 10 份，及时补库存</div>
        <span class="bb-stat-tag">需处理</span>
      </article>

      <article class="bb-stat bb-stat--ink">
        <div class="bb-stat-top">
          <span class="bb-stat-label">盲盒档位</span>
          <span class="bb-stat-icon"><BbIcon name="tag" /></span>
        </div>
        <div class="bb-stat-value">{{ tierSummary.enabled }} <small>/ {{ tierSummary.total }} 启用</small></div>
        <div class="bb-stat-foot">菜品池为档位随机供餐，档位可在页签配置</div>
        <span class="bb-stat-tag">配置</span>
      </article>
    </section>

    <section class="bb-table-card">
      <div class="bb-card-head toolbar-head">
        <h3 class="bb-card-title">菜品池</h3>
        <div class="toolbar-actions">
          <el-button round :icon="Download" @click="downloadTemplate">下载模板</el-button>
          <el-button round :icon="Upload" @click="importDialogVisible = true">批量导入</el-button>
          <el-button round :icon="Document" @click="exportDishes">导出菜品</el-button>
          <el-button type="primary" round :icon="Plus" @click="openAddDialog">新增菜品</el-button>
        </div>
      </div>

      <el-table :data="dishes" v-loading="loading">
        <template #empty>
          <el-empty description="还没有菜品，先添加一道吧" :image-size="80" />
        </template>
        <el-table-column label="缩略图" width="92">
          <template #default="{ row }">
            <div class="dish-thumb bb-img-placeholder">[图片]</div>
          </template>
        </el-table-column>
        <el-table-column prop="name" label="名称" min-width="130">
          <template #default="{ row }"><span class="bb-strong">{{ row.name }}</span></template>
        </el-table-column>
        <el-table-column prop="price" label="价格" width="100">
          <template #default="{ row }"><span class="bb-price">¥{{ row.price }}</span></template>
        </el-table-column>
        <el-table-column label="库存" width="150">
          <template #default="{ row }">
            <el-input-number v-model="row.stock" :min="0" :max="1000000" :step="1" size="small" style="width: 140px;" @change="updateStock(row)" />
          </template>
        </el-table-column>
        <el-table-column label="忌口标签" min-width="158">
          <template #default="{ row }">
            <span v-for="tag in parseTags(row.tabooTags)" :key="tag" class="bb-chip bb-chip--amber taboo-chip">
              {{ tag }}
            </span>
            <span v-if="!parseTags(row.tabooTags).length" class="bb-muted">无忌口</span>
          </template>
        </el-table-column>
        <el-table-column label="上架" width="90">
          <template #default="{ row }">
            <el-switch v-model="row.onSale" :active-value="1" :inactive-value="0" @change="updateOnSale(row)" />
          </template>
        </el-table-column>
        <el-table-column label="操作" width="136">
          <template #default="{ row }">
            <el-button link type="primary" @click="openEditDialog(row)">编辑</el-button>
            <el-button link type="danger" @click="deleteDish(row)">删除</el-button>
          </template>
        </el-table-column>
      </el-table>
    </section>

    <Teleport to="#bb-side" defer>
      <div class="bb-metricbar">
        <div class="bb-metric">
          <span class="bb-metric-label">在售</span>
          <span class="bb-metric-value">{{ onSaleCount }}<small>道</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">库存</span>
          <span class="bb-metric-value">{{ stockTotal }}<small>份</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">低库存</span>
          <span class="bb-metric-value">{{ lowStockList.length }}<small>道</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">档位启用</span>
          <span class="bb-metric-value">{{ tierSummary.enabled }}<small>个</small></span>
        </div>
      </div>

      <div v-if="lowStockList.length" class="bb-focus">
        <div class="bb-focus-head">
          <span class="bb-focus-ico"><BbIcon name="warning" /></span>
          <span class="bb-focus-title">低库存菜品提醒</span>
          <span class="bb-chip bb-chip--pink">{{ lowStockList.length }} 道</span>
        </div>
        <div v-for="d in lowStockList.slice(0, 4)" :key="d.id" class="bb-focus-row">
          <BbIcon name="bowl" />
          <span class="low-name">{{ d.name }}</span>
          <span class="bb-chip" :class="d.stock === 0 ? 'bb-chip--pink' : 'bb-chip--amber'">剩 {{ d.stock }} 份</span>
        </div>
      </div>
      <div v-else class="bb-focus">
        <div class="bb-focus-head">
          <span class="bb-focus-ico"><BbIcon name="check" /></span>
          <span class="bb-focus-title">库存健康</span>
          <span class="bb-chip bb-chip--green">无低库存</span>
        </div>
        <div class="bb-focus-row"><BbIcon name="bowl" />在售 {{ onSaleCount }} 道 · 库存 {{ stockTotal }} 份</div>
      </div>

      <div class="bb-promo">
        <h4>批量导入说明</h4>
        <p>请在第一张工作表「导入模板」填写，支持 .xlsx / .xls，单次最多导入 1000 条；填写示例见模板第二张工作表。导入失败会逐条提示原因。</p>
      </div>
    </Teleport>

    <el-dialog v-model="dialogVisible" :title="isEdit ? '编辑菜品' : '新增菜品'" width="520px">
      <el-form :model="form" label-width="80px">
        <el-form-item label="名称">
          <el-input v-model="form.name" maxlength="100" show-word-limit placeholder="菜品名称" />
        </el-form-item>
        <el-form-item label="价格">
          <el-input-number v-model="form.price" :min="0" :max="99999999" :precision="2" style="width: 100%;" />
        </el-form-item>
        <el-form-item label="库存">
          <el-input-number v-model="form.stock" :min="0" :max="1000000" :step="1" style="width: 100%;" />
        </el-form-item>
        <el-form-item label="图片">
          <div class="form-thumb bb-img-placeholder">[图片]</div>
        </el-form-item>
        <el-form-item label="忌口标签">
          <el-checkbox-group v-model="form.tabooTags">
            <el-checkbox v-for="tag in tabooOptions" :key="tag" :value="tag">{{ tag }}</el-checkbox>
          </el-checkbox-group>
        </el-form-item>
        <el-form-item label="上架">
          <el-switch v-model="form.onSale" :active-value="1" :inactive-value="0" />
        </el-form-item>
      </el-form>
      <template #footer>
        <el-button round @click="dialogVisible = false">取消</el-button>
        <el-button type="primary" round :loading="saving" @click="saveDish">保存</el-button>
      </template>
    </el-dialog>

    <el-dialog v-model="importDialogVisible" title="批量导入菜品" width="520px">
      <el-alert
        title="请在第一张工作表「导入模板」填写，支持 .xlsx / .xls，单次最多导入 1000 条；示例见「填写示例」工作表"
        type="info"
        :closable="false"
        style="margin-bottom: 16px;"
      />
      <el-upload
        drag
        action=""
        accept=".xlsx,.xls"
        :http-request="importDishes"
        :file-list="importFileList"
        :limit="1"
        :auto-upload="true"
      >
        <el-icon class="el-icon--upload"><Upload /></el-icon>
        <div class="el-upload__text">
          拖拽文件到此处或 <em>点击上传</em>
        </div>
        <template #tip>
          <div class="el-upload__tip">只能上传 .xlsx / .xls 文件</div>
        </template>
      </el-upload>
      <template #footer>
        <el-button round @click="importDialogVisible = false">关闭</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, reactive } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Plus, Upload, Download, Document } from '@element-plus/icons-vue'
import api from '../../api'
import BbIcon from '../../components/BbIcon.vue'

const loading = ref(false)
const dishes = ref([])
const dialogVisible = ref(false)
const isEdit = ref(false)
const saving = ref(false)
const currentId = ref(null)
const originalStock = ref(null)
const tabooOptions = ['辣', '香菜', '葱', '蒜', '花生', '海鲜', '牛肉', '猪肉', '生冷']

const form = reactive({
  name: '',
  price: 0,
  image: '',
  stock: 0,
  tabooTags: [],
  onSale: 1
})

const importDialogVisible = ref(false)
const importLoading = ref(false)
const importFileList = ref([])

const onSaleCount = computed(() => dishes.value.filter(d => d.onSale !== 0).length)
const stockTotal = computed(() => dishes.value.reduce((s, d) => s + Number(d.stock || 0), 0))
const lowStockList = computed(() => dishes.value.filter(d => d.onSale !== 0 && Number(d.stock || 0) < 10))
const tierSummary = ref({ total: 0, enabled: 0 })

onMounted(() => {
  loadDishes()
  loadTierSummary()
})

async function loadDishes() {
  loading.value = true
  try {
    dishes.value = await api.get('/merchant/dishes')
  } catch (e) {
    console.error(e)
  } finally {
    loading.value = false
  }
}

async function loadTierSummary() {
  try {
    const tiers = await api.get('/merchant/tiers', { silent: true })
    tierSummary.value = {
      total: tiers.length,
      enabled: tiers.filter(t => t.enabled === 1).length
    }
  } catch (e) {
    tierSummary.value = { total: 0, enabled: 0 }
  }
}

function parseTags(tags) {
  try {
    return JSON.parse(tags || '[]')
  } catch (e) {
    return []
  }
}

function openAddDialog() {
  isEdit.value = false
  currentId.value = null
  originalStock.value = null
  form.name = ''
  form.price = 0
  form.image = ''
  form.stock = 0
  form.tabooTags = []
  form.onSale = 1
  dialogVisible.value = true
}

function openEditDialog(row) {
  isEdit.value = true
  currentId.value = row.id
  originalStock.value = row.stock
  form.name = row.name
  form.price = row.price
  form.image = row.image
  form.stock = row.stock
  form.tabooTags = parseTags(row.tabooTags)
  form.onSale = row.onSale
  dialogVisible.value = true
}

async function saveDish() {
  if (!form.name) {
    ElMessage.warning('请输入菜品名称')
    return
  }
  if (form.name.length > 100) {
    ElMessage.warning('菜品名称不能超过 100 个字符')
    return
  }
  saving.value = true
  try {
    const payload = {
      name: form.name,
      price: form.price,
      image: form.image,
      tabooTags: form.tabooTags,
      onSale: form.onSale
    }
    if (!isEdit.value || form.stock !== originalStock.value) {
      payload.stock = form.stock
    }
    if (isEdit.value) {
      await api.put(`/merchant/dishes/${currentId.value}`, payload)
    } else {
      await api.post('/merchant/dishes', payload)
    }
    ElMessage.success('保存成功')
    dialogVisible.value = false
    loadDishes()
  } catch (e) {
    console.error(e)
  } finally {
    saving.value = false
  }
}

async function deleteDish(row) {
  try {
    await ElMessageBox.confirm(`确定删除「${row.name}」吗？`, '提示', { type: 'warning' })
    await api.delete(`/merchant/dishes/${row.id}`)
    ElMessage.success('删除成功')
    loadDishes()
  } catch (e) {
    if (e !== 'cancel') console.error(e)
  }
}

async function updateStock(row) {
  try {
    await api.put(`/merchant/dishes/${row.id}`, { stock: row.stock })
  } catch (e) {
    console.error(e)
    loadDishes()
  }
}

async function updateOnSale(row) {
  try {
    await api.put(`/merchant/dishes/${row.id}`, { onSale: row.onSale })
  } catch (e) {
    console.error(e)
    loadDishes()
  }
}

async function downloadTemplate() {
  try {
    const res = await api.get('/merchant/dishes/template', {
      responseType: 'blob'
    })
    downloadBlob(res.data, '菜品导入模板.xlsx')
  } catch (e) {
    console.error(e)
  }
}

async function exportDishes() {
  try {
    const res = await api.get('/merchant/dishes/export', {
      responseType: 'blob'
    })
    downloadBlob(res.data, `菜品池_${new Date().toISOString().slice(0, 10).replace(/-/g, '')}.xlsx`)
  } catch (e) {
    console.error(e)
  }
}

function downloadBlob(blob, fileName) {
  const url = window.URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = fileName
  document.body.appendChild(link)
  link.click()
  document.body.removeChild(link)
  window.URL.revokeObjectURL(url)
}

async function importDishes(options) {
  importLoading.value = true
  const fd = new FormData()
  fd.append('file', options.file)
  try {
    const res = await api.post('/merchant/dishes/import', fd, {
      headers: { 'Content-Type': 'multipart/form-data' }
    })
    let msg = `导入成功 ${res.success} 条`
    if (res.failed > 0) {
      msg += `，失败 ${res.failed} 条`
      ElMessageBox.alert(res.errors.join('<br>'), '导入结果', { dangerouslyUseHTMLString: true })
    } else {
      ElMessage.success(msg)
    }
    importDialogVisible.value = false
    importFileList.value = []
    loadDishes()
  } catch (e) {
    console.error(e)
  } finally {
    importLoading.value = false
  }
}
</script>

<style scoped>
.toolbar-head {
  padding: 12px 0 2px;
  margin-bottom: 4px;
}

.toolbar-actions {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}

.dish-thumb {
  width: 52px;
  height: 52px;
  border-radius: 10px;
}

.taboo-chip {
  margin: 2px 6px 2px 0;
}

.form-thumb {
  width: 120px;
  height: 90px;
  border-radius: 10px;
}

.low-name {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.bb-focus-row .bb-chip {
  margin-left: auto;
}
</style>
