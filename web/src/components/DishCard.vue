<template>
  <div class="dish-card">
    <div class="dish-img bb-img-placeholder">[图片]</div>
    <div class="dish-info">
      <div class="dish-name">{{ dish.name }}</div>
      <div class="dish-tags">
        <span v-for="tag in dish.tabooTags" :key="tag" class="bb-chip bb-chip--amber">{{ tag }}</span>
        <span v-if="!dish.tabooTags || !dish.tabooTags.length" class="bb-chip bb-chip--gray">无忌口标签</span>
      </div>
      <div class="dish-foot">
        <span class="dish-price">¥{{ dish.price }}</span>
        <span class="dish-stock" :class="{ out: !dish.stock }">库存 {{ dish.stock ?? 0 }}</span>
      </div>
    </div>
  </div>
</template>

<script setup>
defineProps({
  dish: { type: Object, required: true }
})
</script>

<style scoped>
.dish-card {
  background: #fff;
  border: 1px solid var(--bb-line-2);
  border-radius: var(--bb-r-inner);
  overflow: hidden;
  box-shadow: var(--bb-shadow-soft);
  transition: transform .18s ease, box-shadow .18s ease;
}

.dish-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 14px 28px rgba(82, 95, 160, .10);
}

.dish-img {
  width: 100%;
  height: 116px;
}

.dish-info {
  padding: 10px 12px 12px;
}

.dish-name {
  font-size: 13.5px;
  font-weight: 600;
  color: #26325a;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.dish-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 4px;
  margin: 7px 0 9px;
  min-height: 22px;
}

.dish-foot {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
}

.dish-price {
  font-size: 15px;
  color: var(--bb-indigo);
  font-weight: 600;
  font-variant-numeric: tabular-nums;
}

.dish-stock {
  font-size: 11px;
  color: var(--bb-muted-2);
}

.dish-stock.out {
  color: #cf5878;
}
</style>
