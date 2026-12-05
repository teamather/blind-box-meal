<template>
  <svg
    class="bb-svg-icon"
    :class="`bb-svg-icon--${size}`"
    viewBox="0 0 24 24"
    :aria-label="label || null"
    :aria-hidden="label ? null : 'true'"
    role="img"
  >
    <path v-for="(d, i) in paths" :key="i" :d="d" />
  </svg>
</template>

<script setup>
import { computed } from 'vue'

/* 小样风格线性图标集：24×24 网格、1.7 描边、圆角端点 */
const PATHS = {
  grid: ['M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z'],
  user: ['M12 11a3.6 3.6 0 1 0 0-7.2 3.6 3.6 0 0 0 0 7.2z', 'M4.8 20.2c.5-3.5 3.4-5.7 7.2-5.7s6.7 2.2 7.2 5.7'],
  users: ['M9.5 11a3.4 3.4 0 1 0 0-6.8 3.4 3.4 0 0 0 0 6.8z', 'M3 20c.5-3.2 3.1-5.2 6.5-5.2s6 2 6.5 5.2', 'M16.5 5a3.2 3.2 0 0 1 0 6.2', 'M18 14.6c2.2.7 3.5 2.4 3.9 4.6'],
  calendar: ['M4 6.5h16V20H4z', 'M8 3.5v5M16 3.5v5M4 11h16'],
  box: ['M4 8.2 12 3l8 5.2v8.1L12 21l-8-4.7z', 'M4.5 8 12 12.8 19.5 8M12 12.8V21'],
  ticket: ['M4 7.3h16v3.1a3 3 0 0 0 0 5.8v3.1H4v-3.1a3 3 0 0 0 0-5.8z', 'M12 7.5v2.2M12 12.2v1.6M12 16v1.8'],
  clock: ['M12 20.4a8.4 8.4 0 1 0 0-16.8 8.4 8.4 0 0 0 0 16.8z', 'M12 7.7v4.8l3.2 1.9'],
  search: ['M11 17.4a6.4 6.4 0 1 0 0-12.8 6.4 6.4 0 0 0 0 12.8z', 'M16.2 16.2 20.6 20.6'],
  bell: ['M18 8.6a6 6 0 1 0-12 0c0 6-2.2 7.2-2.2 7.2h16.4S18 14.6 18 8.6z', 'M10.2 19.2a2 2 0 0 0 3.6 0'],
  chart: ['M4 20h16', 'M7 20v-6M12 20V8M17 20v-9'],
  pulse: ['M3 12h4l2.2-5.4 4.2 10.8L16 12h5'],
  thermo: ['M14.5 14.1V5.8a2.5 2.5 0 1 0-5 0v8.3a4.2 4.2 0 1 0 5 0z', 'M12 8.5v7.1'],
  tag: ['M20.6 12.4 12.4 20.6a2 2 0 0 1-2.8 0L3.4 14.4a2 2 0 0 1-.6-1.6l.8-7.2 7.2-.8a2 2 0 0 1 1.6.6l8.2 8.2a2 2 0 0 1 0 2.8z', 'M8 8h.01'],
  store: ['M4 9.5h16V20H4z', 'M3 9.5 5.5 4h13L21 9.5', 'M9 20v-6h6v6'],
  upload: ['M12 16V4', 'M7.5 8.5 12 4l4.5 4.5', 'M4 20h16'],
  download: ['M12 4v12', 'M7.5 11.5 12 16l4.5-4.5', 'M4 20h16'],
  logout: ['M15 4h4a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1h-4', 'M10 8l-4 4 4 4', 'M6 12h10'],
  edit: ['M4 20h4L20 8l-4-4L4 16z', 'M14 6l4 4'],
  trash: ['M5 7h14', 'M9 7V4h6v3', 'M6 7l1 13h10l1-13', 'M10 11v6M14 11v6'],
  refresh: ['M20 12a8 8 0 1 1-2.3-5.6', 'M20 4v4h-4'],
  'arrow-left': ['M19 12H5', 'M11 6l-6 6 6 6'],
  'arrow-right': ['M5 12h14', 'M13 6l6 6-6 6'],
  'chevron-down': ['M6 9l6 6 6-6'],
  'chevron-right': ['M9 6l6 6-6 6'],
  check: ['M4 12.5 9 17.5 20 6.5'],
  close: ['M6 6l12 12', 'M18 6 6 18'],
  plus: ['M12 5v14M5 12h14'],
  minus: ['M5 12h14'],
  money: ['M12 3v18', 'M8 7h5.5a3 3 0 0 1 0 6H8', 'M7 17h10'],
  wallet: ['M3 8h14a3 3 0 0 1 3 3v6a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3z', 'M3 8V6a2 2 0 0 1 2-2h9v4', 'M16.5 14h.01'],
  warning: ['M12 4 2.5 20h19z', 'M12 10v4M12 17h.01'],
  info: ['M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z', 'M12 11v5M12 8h.01'],
  gift: ['M4 11h16v9H4z', 'M4 7h16v4H4z', 'M12 7v13', 'M12 7c-1.4-3-3.6-3.4-4.5-1.8S8.9 7 12 7c3.1 0 4.1-.8 3.2-2.4S13.4 4 12 7z'],
  eye: ['M2.5 12S6 6 12 6s9.5 6 9.5 6-3.5 6-9.5 6-9.5-6-9.5-6z', 'M12 14.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5z'],
  key: ['M15 9a3 3 0 1 0 0-6 3 3 0 0 0 0 6z', 'M13 8 4 17v3h3l1-1v-2h2v-2h2'],
  list: ['M8 6h13M8 12h13M8 18h13', 'M3.6 6h.01M3.6 12h.01M3.6 18h.01'],
  filter: ['M4 5h16l-6 7v6l-4 2v-8z'],
  star: ['M12 4l2.4 5 5.6.7-4 3.9 1 5.4-5-2.7-5 2.7 1-5.4-4-3.9 5.6-.7z'],
  shield: ['M12 3l7 3v6c0 4-3 7-7 9-4-2-7-5-7-9V6z', 'M9 12l2 2 4-4'],
  copy: ['M9 9h11v11H9z', 'M5 15V5h11'],
  image: ['M4 5h16v14H4z', 'M4 15l4.5-4.5 4 4 2.5-2.5L20 15', 'M15.5 8.5h.01'],
  sparkle: ['M12 3l1.8 4.9L18.7 9l-4.9 1.8L12 15.7l-1.8-4.9L5.3 9l4.9-1.1z', 'M18 16l.9 2.4 2.4.9-2.4.9-.9 2.4-.9-2.4-2.4-.9 2.4-.9z'],
  bowl: ['M4 12h16a8 8 0 0 1-16 0z', 'M8 9c0-2 1.5-3 4-3s4 1 4 3', 'M3 20h18'],
  card: ['M3 6h18v12H3z', 'M3 10h18M7 15h3'],
  bag: ['M6 8h12l-1 12H7z', 'M9 8V6a3 3 0 0 1 6 0v2'],
  doc: ['M6 3h8l4 4v14H6z', 'M14 3v4h4', 'M9 12h6M9 16h6'],
  ban: ['M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z', 'M5.6 5.6l12.8 12.8']
}

const props = defineProps({
  name: { type: String, required: true },
  size: { type: String, default: 'md' },
  label: { type: String, default: '' }
})

const paths = computed(() => PATHS[props.name] || PATHS.info)
</script>

<style scoped>
.bb-svg-icon {
  fill: none;
  stroke: currentColor;
  stroke-width: 1.7;
  stroke-linecap: round;
  stroke-linejoin: round;
  flex: none;
}

.bb-svg-icon--sm { width: 14px; height: 14px; }
.bb-svg-icon--md { width: 18px; height: 18px; }
.bb-svg-icon--lg { width: 22px; height: 22px; }
</style>
