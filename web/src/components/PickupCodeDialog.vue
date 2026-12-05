<template>
  <el-dialog v-model="visible" title="取餐码" width="360px" align-center :show-close="false">
    <div class="pickup">
      <div class="pickup-code-card">
        <span class="pickup-label">到店出示 · 6 位取餐码</span>
        <div class="pickup-code">{{ code }}</div>
        <span class="pickup-note">核销前请勿截图外发</span>
      </div>
      <p class="pickup-tip">请到店出示取餐码，由商家输入核销后完成订单</p>
    </div>
    <template #footer>
      <el-button size="large" round @click="visible = false">关闭</el-button>
      <el-button type="primary" size="large" round @click="visible = false">知道了</el-button>
    </template>
  </el-dialog>
</template>

<script setup>
import { ref, watch } from 'vue'

const props = defineProps({
  modelValue: Boolean,
  code: { type: String, default: '' }
})

const emit = defineEmits(['update:modelValue'])

const visible = ref(false)

watch(() => props.modelValue, (val) => {
  visible.value = val
})

watch(visible, (val) => {
  emit('update:modelValue', val)
})
</script>

<style scoped>
.pickup {
  text-align: center;
  padding: 4px 0 8px;
}

.pickup-code-card {
  position: relative;
  overflow: hidden;
  padding: 20px 16px 18px;
  border-radius: var(--bb-r-card);
  color: #fff;
  background:
    radial-gradient(140px 100px at 20% 8%, rgba(255, 255, 255, .22), rgba(255, 255, 255, 0) 70%),
    linear-gradient(140deg, #8b61f5 0%, #5b4fe7 52%, #4a32ed 100%);
  box-shadow: var(--bb-shadow-violet);
}

.pickup-label {
  font-size: 11.5px;
  letter-spacing: .4px;
  color: rgba(255, 255, 255, .82);
}

.pickup-code {
  margin-top: 8px;
  font-size: 44px;
  line-height: 52px;
  font-weight: 600;
  letter-spacing: 10px;
  text-indent: 10px;
  font-variant-numeric: tabular-nums;
}

.pickup-note {
  font-size: 11px;
  color: rgba(255, 255, 255, .7);
}

.pickup-tip {
  margin: 14px 0 0;
  font-size: 12.5px;
  color: var(--bb-muted);
}
</style>
