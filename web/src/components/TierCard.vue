<template>
  <div class="tier-card">
    <span class="tier-mark"><BbIcon name="box" size="lg" /></span>

    <div class="tier-body">
      <div class="tier-head">
        <h3 class="tier-title">{{ tier.title }}</h3>
        <span class="bb-chip bb-chip--violet">每盒 {{ tier.dishCount }} 道菜</span>
        <span
          v-if="available !== null && available !== undefined"
          class="bb-chip"
          :class="available > 0 ? 'bb-chip--green' : 'bb-chip--pink'"
        >
          {{ available > 0 ? `当前约可出 ${available} 份` : '库存不足一盒' }}
        </span>
      </div>
      <p class="tier-desc">{{ tier.description || '随机搭配，开盒前不预告菜品' }}</p>
    </div>

    <div class="tier-side">
      <div class="tier-price"><span class="sym">¥</span>{{ tier.price }}</div>
      <el-button type="primary" size="large" round :disabled="available === 0" @click="$emit('select', tier)">
        就它了
      </el-button>
    </div>
  </div>
</template>

<script setup>
import BbIcon from './BbIcon.vue'

defineProps({
  tier: { type: Object, required: true },
  available: { type: Number, default: null }
})

defineEmits(['select'])
</script>

<style scoped>
.tier-card {
  display: grid;
  grid-template-columns: 46px minmax(0, 1fr) auto;
  align-items: center;
  gap: 14px;
  padding: 14px 16px;
  margin-bottom: 10px;
  background: #fff;
  border: 1px solid var(--bb-line-2);
  border-radius: var(--bb-r-inner);
  box-shadow: var(--bb-shadow-soft);
  transition: transform .18s ease, box-shadow .18s ease;
}

.tier-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 16px 32px rgba(82, 95, 160, .10);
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

.tier-title {
  margin: 0;
  font-size: 15px;
  line-height: 20px;
  font-weight: 600;
  color: #26325a;
}

.tier-desc {
  margin: 5px 0 0;
  font-size: 12px;
  line-height: 17px;
  color: var(--bb-muted);
}

.tier-side {
  display: flex;
  align-items: center;
  gap: 14px;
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

@media (max-width: 640px) {
  .tier-card {
    grid-template-columns: 40px minmax(0, 1fr);
  }

  .tier-side {
    grid-column: 1 / -1;
    justify-content: space-between;
  }
}
</style>
