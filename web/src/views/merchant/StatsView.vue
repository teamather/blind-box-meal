<template>
  <div class="merchant-page">
    <section class="bb-stats">
      <article class="bb-stat bb-stat--violet">
        <div class="bb-stat-top">
          <span class="bb-stat-label">今日订单数</span>
          <span class="bb-stat-icon"><BbIcon name="list" /></span>
        </div>
        <div class="bb-stat-value">{{ stats.todayOrderCount }} <small>单</small></div>
        <div class="bb-stat-foot">累计成交 {{ stats.totalOrderCount }} 单</div>
        <span class="bb-stat-tag">今日</span>
      </article>

      <article class="bb-stat bb-stat--blue">
        <div class="bb-stat-top">
          <span class="bb-stat-label">今日营业额</span>
          <span class="bb-stat-icon"><BbIcon name="wallet" /></span>
        </div>
        <div class="bb-stat-value">¥ {{ todayRevenueText }}</div>
        <div class="bb-stat-foot">今日已支付订单金额合计</div>
        <span class="bb-stat-tag">营收</span>
      </article>

      <article class="bb-stat bb-stat--teal">
        <div class="bb-stat-top">
          <span class="bb-stat-label">今日接单率</span>
          <span class="bb-stat-icon"><BbIcon name="pulse" /></span>
        </div>
        <div class="bb-stat-value">{{ stats.acceptRate }} <small>%</small></div>
        <div class="bb-stat-foot">接单 ÷（接单 + 拒单/主动取消）</div>
        <span class="bb-stat-tag">履约</span>
      </article>

      <article class="bb-stat bb-stat--ink">
        <div class="bb-stat-top">
          <span class="bb-stat-label">评价均分</span>
          <span class="bb-stat-icon"><BbIcon name="star" /></span>
        </div>
        <div class="bb-stat-value">{{ ratingText }} <small>分</small></div>
        <div class="bb-stat-foot">来自已完成订单的顾客评分</div>
        <span class="bb-stat-tag">口碑</span>
      </article>

      <article class="bb-stat bb-stat--violet">
        <div class="bb-stat-top">
          <span class="bb-stat-label">今日主动取消</span>
          <span class="bb-stat-icon"><BbIcon name="ban" /></span>
        </div>
        <div class="bb-stat-value">{{ stats.merchantCancelToday }} <small>/ {{ stats.merchantCancelLimit }} 次</small></div>
        <div class="bb-stat-foot">拒单与备餐取消均计入，超限后不可再操作</div>
        <span class="bb-stat-tag">风控</span>
      </article>

      <article class="bb-stat bb-stat--blue">
        <div class="bb-stat-top">
          <span class="bb-stat-label">在售档位销量</span>
          <span class="bb-stat-icon"><BbIcon name="chart" /></span>
        </div>
        <div class="bb-stat-value">{{ tierSalesTotal }} <small>盒</small></div>
        <div class="bb-stat-foot">{{ (stats.tierStats || []).length }} 个档位产生过销量</div>
        <span class="bb-stat-tag">累计</span>
      </article>
    </section>

    <section class="bb-card chart-card">
      <div class="bb-card-head">
        <h3 class="bb-card-title">各档位销量</h3>
        <span class="bb-card-hint">按已支付订单统计，单位：盒</span>
      </div>
      <div v-if="stats.tierStats && stats.tierStats.length" ref="chartRef" class="chart-box"></div>
      <el-empty v-else description="还没有档位销量数据" />
    </section>

    <Teleport to="#bb-side" defer>
      <div class="bb-metricbar">
        <div class="bb-metric">
          <span class="bb-metric-label">今日订单</span>
          <span class="bb-metric-value">{{ stats.todayOrderCount }}<small>单</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">今日营业额</span>
          <span class="bb-metric-value">¥{{ todayRevenueText }}</span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">接单率</span>
          <span class="bb-metric-value">{{ stats.acceptRate }}<small>%</small></span>
        </div>
        <div class="bb-metric">
          <span class="bb-metric-label">均分</span>
          <span class="bb-metric-value">{{ ratingText }}</span>
        </div>
      </div>

      <div v-if="topTierStat" class="bb-focus">
        <div class="bb-focus-head">
          <span class="bb-focus-ico"><BbIcon name="sparkle" /></span>
          <span class="bb-focus-title">{{ topTierStat.title }}</span>
          <span class="bb-chip bb-chip--violet">销量冠军</span>
        </div>
        <div class="bb-focus-row"><BbIcon name="box" />累计售出 {{ topTierStat.count }} 盒</div>
        <div class="bb-focus-row"><BbIcon name="chart" />占全部档位销量 {{ topShareText }}</div>
      </div>
      <div v-else class="bb-card bb-empty">暂无档位销量数据，等第一单完成后这里会自动上榜</div>

      <div class="bb-promo">
        <h4>统计口径</h4>
        <p>营业额与订单数只计入已支付订单；取消与拒单订单不重复计收入。接单率与取消上限由系统按自然日重置，超限后当日无法再拒单或主动取消。</p>
      </div>
    </Teleport>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, onBeforeUnmount, nextTick } from 'vue'
import * as echarts from 'echarts'
import api from '../../api'
import BbIcon from '../../components/BbIcon.vue'

const stats = ref({
  todayOrderCount: 0,
  todayRevenue: 0,
  totalOrderCount: 0,
  avgRating: 0,
  tierStats: [],
  merchantCancelToday: 0,
  merchantCancelLimit: 3,
  acceptRate: 100
})
const chartRef = ref(null)
let chartInstance = null

const todayRevenueText = computed(() => Number(stats.value.todayRevenue || 0).toFixed(2))
const ratingText = computed(() => Number(stats.value.avgRating || 0).toFixed(1))
const tierSalesTotal = computed(() => (stats.value.tierStats || []).reduce((s, t) => s + Number(t.count || 0), 0))
const topTierStat = computed(() => {
  const list = stats.value.tierStats || []
  if (!list.length) return null
  return list.reduce((best, t) => (Number(t.count || 0) > Number(best.count || 0) ? t : best), list[0])
})
const topShareText = computed(() => {
  if (!topTierStat.value || !tierSalesTotal.value) return '—'
  return `${Math.round((Number(topTierStat.value.count) / tierSalesTotal.value) * 100)}%`
})

onMounted(async () => {
  await loadStats()
  nextTick(() => {
    initChart()
  })
  window.addEventListener('resize', handleResize)
})

onBeforeUnmount(() => {
  window.removeEventListener('resize', handleResize)
  if (chartInstance) {
    chartInstance.dispose()
    chartInstance = null
  }
})

function handleResize() {
  chartInstance?.resize()
}

async function loadStats() {
  try {
    stats.value = await api.get('/merchant/stats')
  } catch (e) {
    console.error(e)
  }
}

function initChart() {
  if (!chartRef.value) return
  chartInstance = echarts.init(chartRef.value)
  const titles = stats.value.tierStats.map(t => t.title)
  const counts = stats.value.tierStats.map(t => t.count)

  const option = {
    tooltip: {
      trigger: 'axis'
    },
    grid: {
      left: 48,
      right: 24,
      top: 30,
      bottom: 44
    },
    xAxis: {
      type: 'category',
      data: titles,
      axisLine: { lineStyle: { color: '#e6ebf6' } },
      axisLabel: {
        interval: 0,
        rotate: 15,
        color: '#7f8ba8'
      }
    },
    yAxis: {
      type: 'value',
      minInterval: 1,
      splitLine: { lineStyle: { color: '#eef2fb' } },
      axisLabel: { color: '#9aa5bf' }
    },
    series: [
      {
        data: counts,
        type: 'bar',
        barMaxWidth: 42,
        itemStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: '#8b61f5' },
            { offset: 1, color: '#4a32ed' }
          ]),
          borderRadius: [6, 6, 0, 0]
        }
      }
    ]
  }
  chartInstance.setOption(option)
}
</script>

<style scoped>
.chart-card {
  margin-bottom: 4px;
}

.chart-box {
  width: 100%;
  height: 400px;
}

.bb-focus-head .bb-chip {
  margin-left: auto;
  margin-top: 6px;
}
</style>
