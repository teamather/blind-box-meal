<template>
  <div class="rb-scene" ref="sceneEl" :class="`is-${phase}`">
    <!-- 冲击帧：白闪 + 集中线 -->
    <span class="rb-flash" ref="flashEl" aria-hidden="true" />
    <span class="rb-rays" ref="raysEl" aria-hidden="true" />

    <!-- 冲击波环 -->
    <span class="rb-wave" ref="wave1" aria-hidden="true" />
    <span class="rb-wave rb-wave--lag" ref="wave2" aria-hidden="true" />

    <!-- 礼盒本体 -->
    <div
      v-show="phase !== 'gone'"
      class="rb-box"
      ref="boxEl"
      role="button"
      tabindex="0"
      :class="{ 'is-nudge': nudge }"
      :aria-label="ariaLabel"
      :aria-disabled="phase !== 'idle'"
      @pointerdown="onPointerDown"
      @pointerup="onPointerUp"
      @pointercancel="onPointerUp"
      @keydown="onKeyDown"
      @keyup="onKeyUp"
      @contextmenu.prevent
    >
      <span class="rb-body" />
      <span class="rb-lid" />
      <span class="rb-tape" />
      <span class="rb-seam" :style="{ opacity: 0.25 + progress * 0.75, transform: `scaleX(${0.35 + progress * 0.65})` }" />

      <svg class="rb-cracks" viewBox="0 0 230 230" aria-hidden="true">
        <path
          v-for="(d, i) in CRACKS"
          :key="i"
          :d="d"
          pathLength="1"
          fill="none"
          stroke="rgba(255,255,255,.92)"
          stroke-width="1.6"
          stroke-linecap="round"
          :stroke-dasharray="1"
          :stroke-dashoffset="1 - Math.max(0, progress * 1.15 - i * 0.08)"
          :style="{ opacity: progress > 0.02 ? 1 : 0 }"
        />
      </svg>

      <span class="rb-halo" :style="{ opacity: progress * 0.85 }" />
      <span class="rb-icon"><BbIcon name="gift" size="lg" /></span>
      <span class="rb-label">{{ labelText }}</span>

      <svg class="rb-arc" viewBox="0 0 230 230" aria-hidden="true" :style="{ opacity: phase === 'charging' ? 1 : 0 }">
        <circle cx="115" cy="115" r="106" fill="none" stroke="rgba(255,255,255,.26)" stroke-width="2" />
        <circle
          cx="115"
          cy="115"
          r="106"
          fill="none"
          stroke="#fff"
          stroke-width="4"
          stroke-linecap="round"
          pathLength="1"
          :stroke-dasharray="1"
          :stroke-dashoffset="1 - progress"
          transform="rotate(-90 115 115)"
          style="filter: drop-shadow(0 0 6px rgba(255, 255, 255, 0.9))"
        />
      </svg>
    </div>

    <!-- 碎片与纸屑（运行时生成） -->
    <span class="rb-shards" ref="shardsEl" aria-hidden="true" />
    <span class="rb-dust" ref="dustEl" aria-hidden="true" />

    <!-- 动画领先于接口时的等待态 -->
    <span v-if="phase === 'gone' && pending" class="rb-scanning" aria-live="polite">
      <span class="rb-scanning-bar" />
      <span class="rb-scanning-text">菜单解析中…</span>
    </span>
  </div>
</template>

<script setup>
import { ref, computed, onBeforeUnmount } from 'vue'
import BbIcon from './BbIcon.vue'
import * as sfx from '../lib/sfx'
import * as haptics from '../lib/haptics'

const props = defineProps({
  /** 接口还未返回时，盒子爆开后会显示"解析中"等待态 */
  pending: { type: Boolean, default: false },
  /** 长按蓄力总时长（毫秒） */
  holdDuration: { type: Number, default: 1200 }
})

const emit = defineEmits(['complete', 'cancel', 'charge-start'])

const sceneEl = ref(null)
const boxEl = ref(null)
const flashEl = ref(null)
const raysEl = ref(null)
const wave1 = ref(null)
const wave2 = ref(null)
const shardsEl = ref(null)
const dustEl = ref(null)

const BOX = 230

// 裂纹：从中心向外的不规则折线，按 pathLength=1 做描边生长，末端一直裂到盒沿
const CRACKS = [
  'M96 82 L76 62 L70 36 L58 14 L52 2',
  'M148 74 L168 52 L178 30 L196 14 L210 4',
  'M84 152 L64 172 L52 196 L36 214 L26 228',
  'M154 154 L176 174 L188 198 L204 214 L214 228',
  'M100 196 L94 214 L100 228',
  'M156 188 L164 208 L160 228'
]

/** idle / charging / freeze / burst / gone */
const phase = ref('idle')
const progress = ref(0)
/** 点一下就走 → 给个"要按住"的提示，避免用户以为坏了 */
const nudge = ref(false)

const labelText = computed(() => {
  if (nudge.value) return '要按住不放哦'
  if (phase.value === 'idle') return '按住开盒'
  if (phase.value === 'charging') return progress.value > 0.86 ? '就快了…' : '继续按住'
  if (phase.value === 'freeze') return ''
  return ''
})

const ariaLabel = computed(() => (phase.value === 'idle' ? '按住不放即可开盒' : '开盒进行中'))

let raf = 0
let startTs = 0
let tickAt = 0
let freezeTimer = 0
let goneTimer = 0
let nudgeTimer = 0
let cancelled = false

function reduceMotion() {
  return typeof window !== 'undefined' && window.matchMedia
    ? window.matchMedia('(prefers-reduced-motion: reduce)').matches
    : false
}

function mulberry32(a) {
  return function next() {
    a |= 0
    a = (a + 0x6d2b79f5) | 0
    let t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

/* ------------------------------ 蓄力 ------------------------------ */

function onPointerDown(e) {
  if (phase.value !== 'idle') return
  e.preventDefault()
  if (typeof boxEl.value?.setPointerCapture === 'function') {
    try {
      boxEl.value.setPointerCapture(e.pointerId)
    } catch (err) {
      /* ignore */
    }
  }
  startCharge()
}

function onPointerUp() {
  if (phase.value !== 'charging') return
  cancelCharge()
}

function onKeyDown(e) {
  if (e.key !== ' ' && e.key !== 'Enter') return
  e.preventDefault()
  if (phase.value === 'idle') startCharge()
}

function onKeyUp(e) {
  if (e.key !== ' ' && e.key !== 'Enter') return
  if (phase.value === 'charging') cancelCharge()
}

function startCharge() {
  if (phase.value !== 'idle') return
  cancelled = false
  nudge.value = false
  window.clearTimeout(nudgeTimer)
  sfx.unlock()
  sfx.riserStart()
  phase.value = 'charging'
  progress.value = 0
  startTs = performance.now()
  tickAt = 0
  emit('charge-start')
  // 指针移出盒子后仍要能收到松手事件，否则蓄力会卡住
  window.addEventListener('pointerup', onPointerUp)
  window.addEventListener('pointercancel', onPointerUp)
  raf = requestAnimationFrame(step)
}

function detachRelease() {
  window.removeEventListener('pointerup', onPointerUp)
  window.removeEventListener('pointercancel', onPointerUp)
}

function step(now) {
  if (cancelled) return
  const p = Math.min(1, (now - startTs) / props.holdDuration)
  progress.value = p

  // 抖动：振幅随蓄力平方增长，读作"手里越来越压不住"
  const amp = 8 * p * p
  const x = Math.sin(now / 23) * amp
  const y = Math.cos(now / 29) * amp * 0.82
  const r = Math.sin(now / 37) * 1.5 * p
  if (boxEl.value) {
    boxEl.value.style.transform = `translate3d(${x.toFixed(2)}px, ${y.toFixed(2)}px, 0) rotate(${r.toFixed(2)}deg)`
  }

  sfx.riserUpdate(p)

  // 每 15% 一次心跳
  if (p - tickAt >= 0.15) {
    tickAt = p
    haptics.chargeTick(p)
    sfx.tick(0.45 + p * 0.55)
  }

  if (p >= 1) {
    fire()
    return
  }
  raf = requestAnimationFrame(step)
}

function cancelCharge() {
  cancelAnimationFrame(raf)
  detachRelease()
  cancelled = true
  sfx.riserStop()
  sfx.fizzle()
  haptics.cancel()
  const wasEarly = progress.value < 0.3
  phase.value = 'idle'
  const el = boxEl.value
  if (el) {
    if (wasEarly) {
      // 交给带 is-nudge 的 CSS 动画驱动，清掉内联 transform 免得覆盖
      el.style.transform = ''
    } else {
      const from = el.style.transform || 'translate3d(0,0,0) rotate(0deg)'
      el.animate(
        [{ transform: from }, { transform: 'translate3d(0,0,0) rotate(0deg)' }],
        { duration: 240, easing: 'cubic-bezier(.2,.9,.3,1)' }
      )
      el.style.transform = 'translate3d(0,0,0) rotate(0deg)'
    }
  }
  progress.value = 0
  if (wasEarly) {
    nudge.value = true
    window.clearTimeout(nudgeTimer)
    nudgeTimer = window.setTimeout(() => {
      nudge.value = false
    }, 1100)
  }
  emit('cancel')
}

/* ------------------------------ 炸开 ------------------------------ */

function fire() {
  cancelAnimationFrame(raf)
  detachRelease()
  progress.value = 1
  phase.value = 'freeze'
  if (boxEl.value) boxEl.value.style.transform = 'translate3d(0,0,0) rotate(0deg)'
  // 先切断 riser，留出 55ms 静默——静默之后那一记才够响
  sfx.riserStop()
  haptics.lock()
  freezeTimer = window.setTimeout(() => {
    phase.value = 'burst'
    burst()
  }, 55)
}

function burst() {
  const soft = reduceMotion()

  if (!soft) {
    sfx.burst()
    flash()
    rays()
    waves()
    shake()
    shards()
    dust()
  } else {
    sfx.tear(0.5)
  }
  haptics.burst()
  emit('complete')

  goneTimer = window.setTimeout(
    () => {
      phase.value = 'gone'
    },
    soft ? 120 : 900
  )
}

function flash() {
  if (!flashEl.value) return
  flashEl.value.animate(
    [
      { opacity: 0, offset: 0 },
      { opacity: 0.98, offset: 0.04 },
      { opacity: 0.82, offset: 0.16 },
      { opacity: 0.3, offset: 0.42 },
      { opacity: 0.5, offset: 0.52 },
      { opacity: 0, offset: 1 }
    ],
    { duration: 340, easing: 'ease-out' }
  )
}

function rays() {
  if (!raysEl.value) return
  raysEl.value.animate(
    [
      { opacity: 0, transform: 'scale(.55) rotate(0deg)' },
      { opacity: 0.9, transform: 'scale(1) rotate(0deg)', offset: 0.18 },
      { opacity: 0, transform: 'scale(1.6) rotate(14deg)' }
    ],
    { duration: 300, easing: 'cubic-bezier(.1,.7,.3,1)' }
  )
}

function waves() {
  ;[wave1.value, wave2.value].forEach((el, i) => {
    if (!el) return
    el.animate(
      [
        { opacity: 0, transform: 'scale(.24)', borderWidth: '9px' },
        { opacity: 1, transform: 'scale(.44)', borderWidth: '6px', offset: 0.14 },
        { opacity: 1, transform: 'scale(1.5)', borderWidth: '3px', offset: 0.55 },
        { opacity: 0, transform: 'scale(2.5)', borderWidth: '1px' }
      ],
      { duration: 620, delay: i * 110, easing: 'cubic-bezier(.08,.62,.28,1)', fill: 'forwards' }
    )
  })
}

function shake() {
  const el = sceneEl.value
  if (!el) return
  const frames = []
  const steps = 16
  const seed = 2.399963
  for (let i = 0; i <= steps; i += 1) {
    const t = i / steps
    const amp = 15 * Math.exp(-t * 4.4)
    const ang = i * seed
    frames.push({
      transform: `translate3d(${(Math.cos(ang) * amp).toFixed(2)}px, ${(Math.sin(ang) * amp * 0.78).toFixed(2)}px, 0)`,
      offset: t
    })
  }
  el.animate(frames, { duration: 430, easing: 'linear' })
  el.animate(
    [
      { filter: 'brightness(1.16) saturate(1.3) contrast(1.04)' },
      { filter: 'brightness(1) saturate(1) contrast(1)' }
    ],
    { duration: 190, easing: 'ease-out' }
  )
}

/** 圆弧采样：用于四个角的圆角顶点 */
function arc(cx, cy, a0, a1, steps = 4) {
  const out = []
  for (let i = 0; i <= steps; i += 1) {
    const a = a0 + ((a1 - a0) * i) / steps
    out.push([cx + Math.cos(a) * 24, cy + Math.sin(a) * 24])
  }
  return out
}

/** 把盒子切成 4×4 块共享顶点的四边形，每块裁切同一份渐变 → 真实"盒子碎片" */
function shards() {
  const host = shardsEl.value
  if (!host) return
  host.innerHTML = ''
  const rnd = mulberry32(0x5eed2026)
  const COLS = 5
  const ROWS = 5
  const cw = BOX / COLS
  const ch = BOX / ROWS

  const grid = []
  for (let r = 0; r <= ROWS; r += 1) {
    const row = []
    for (let c = 0; c <= COLS; c += 1) {
      const jx = c === 0 || c === COLS ? 0 : (rnd() - 0.5) * cw * 0.32
      const jy = r === 0 || r === ROWS ? 0 : (rnd() - 0.5) * ch * 0.32
      row.push([c * cw + jx, r * ch + jy])
    }
    grid.push(row)
  }

  const frag = document.createDocumentFragment()
  for (let r = 0; r < ROWS; r += 1) {
    for (let c = 0; c < COLS; c += 1) {
      const p1 = grid[r][c]
      const p2 = grid[r][c + 1]
      const p3 = grid[r + 1][c + 1]
      const p4 = grid[r + 1][c]
      const cx = (p1[0] + p2[0] + p3[0] + p4[0]) / 4
      const cy = (p1[1] + p2[1] + p3[1] + p4[1]) / 4

      const el = document.createElement('i')
      el.className = 'rb-shard'
      // 四个角按盒子的 24px 圆角取弧线顶点，爆开瞬间不会从圆角突然变成直角
      const poly = []
      if (r === 0 && c === 0) poly.push(...arc(24, 24, Math.PI, Math.PI * 1.5))
      else poly.push(p1)
      if (r === 0 && c === COLS - 1) poly.push(...arc(BOX - 24, 24, Math.PI * 1.5, Math.PI * 2))
      else poly.push(p2)
      if (r === ROWS - 1 && c === COLS - 1) poly.push(...arc(BOX - 24, BOX - 24, 0, Math.PI * 0.5))
      else poly.push(p3)
      if (r === ROWS - 1 && c === 0) poly.push(...arc(24, BOX - 24, Math.PI * 0.5, Math.PI))
      else poly.push(p4)
      el.style.clipPath = `polygon(${poly.map(([x, y]) => `${x.toFixed(1)}px ${y.toFixed(1)}px`).join(', ')})`
      el.style.transformOrigin = `${cx.toFixed(1)}px ${cy.toFixed(1)}px`
      el.style.filter = `brightness(${(0.82 + rnd() * 0.34).toFixed(2)})`

      const ox = cx - BOX / 2
      const oy = cy - BOX / 2
      const len = Math.hypot(ox, oy) || 1
      const dist = 62 + rnd() * 172
      const ux = (ox / len) * (0.55 + rnd() * 0.9) + (rnd() - 0.5) * 0.7
      const uy = (oy / len) * (0.55 + rnd() * 0.9) + (rnd() - 0.5) * 0.7
      const norm = Math.hypot(ux, uy) || 1
      const dx = (ux / norm) * dist
      const dy = (uy / norm) * dist - 26
      const rot = (rnd() - 0.5) * 220
      const dur = 900 + rnd() * 240
      const delay = Math.min(46, (len / 165) * 36)

      frag.appendChild(el)

      el.animate(
        [
          { transform: 'translate3d(0,0,0) rotate(0deg) scale(1)', opacity: 1, offset: 0, easing: 'cubic-bezier(.14,.8,.3,1)' },
          {
            transform: `translate3d(${(dx * 0.12).toFixed(1)}px, ${(dy * 0.12).toFixed(1)}px, 0) rotate(${(rot * 0.08).toFixed(1)}deg) scale(1.015)`,
            opacity: 1,
            offset: 0.18,
            easing: 'cubic-bezier(.2,.9,.35,1)'
          },
          {
            transform: `translate3d(${(dx * 0.78).toFixed(1)}px, ${(dy * 0.78 + 16).toFixed(1)}px, 0) rotate(${(rot * 0.72).toFixed(1)}deg) scale(0.995)`,
            opacity: 1,
            offset: 0.56,
            easing: 'cubic-bezier(.34,0,.76,.5)'
          },
          {
            transform: `translate3d(${dx.toFixed(1)}px, ${(dy + 92).toFixed(1)}px, 0) rotate(${rot.toFixed(1)}deg) scale(0.96)`,
            opacity: 1,
            offset: 0.82,
            easing: 'linear'
          },
          {
            transform: `translate3d(${(dx * 1.03).toFixed(1)}px, ${(dy + 250).toFixed(1)}px, 0) rotate(${(rot * 1.18).toFixed(1)}deg) scale(0.9)`,
            opacity: 0,
            offset: 1
          }
        ],
        { duration: dur, delay, easing: 'linear', fill: 'forwards' }
      )
    }
  }
  host.appendChild(frag)
  window.setTimeout(() => {
    if (host) host.innerHTML = ''
  }, 1100)
}

/** 纸屑与细尘：慢、飘、先升后落 */
function dust() {
  const host = dustEl.value
  if (!host) return
  host.innerHTML = ''
  const rnd = mulberry32(0x1a2b3c4d)
  const frag = document.createDocumentFragment()
  for (let i = 0; i < 20; i += 1) {
    const el = document.createElement('i')
    el.className = 'rb-speck'
    const size = 3 + rnd() * 4
    el.style.width = `${size}px`
    el.style.height = `${size * (0.6 + rnd() * 0.9)}px`
    el.style.left = `${110 + (rnd() - 0.5) * 60}px`
    el.style.top = `${110 + (rnd() - 0.5) * 60}px`
    el.style.opacity = '0'
    frag.appendChild(el)
    const ang = rnd() * Math.PI * 2
    const dist = 60 + rnd() * 190
    const dx = Math.cos(ang) * dist
    const dy = Math.sin(ang) * dist
    el.animate(
      [
        { transform: 'translate3d(0,0,0) rotate(0deg)', opacity: 0, offset: 0 },
        { transform: `translate3d(${(dx * 0.5).toFixed(1)}px, ${(dy * 0.5 - 40).toFixed(1)}px, 0) scale(1)`, opacity: 0.9, offset: 0.22 },
        { transform: `translate3d(${dx.toFixed(1)}px, ${(dy + 120).toFixed(1)}px, 0) rotate(${(rnd() * 320).toFixed(0)}deg)`, opacity: 0, offset: 1 }
      ],
      { duration: 900 + rnd() * 420, delay: rnd() * 90, easing: 'cubic-bezier(.2,.6,.4,1)', fill: 'forwards' }
    )
  }
  host.appendChild(frag)
  window.setTimeout(() => {
    if (host) host.innerHTML = ''
  }, 1500)
}

onBeforeUnmount(() => {
  cancelled = true
  cancelAnimationFrame(raf)
  detachRelease()
  window.clearTimeout(freezeTimer)
  window.clearTimeout(goneTimer)
  window.clearTimeout(nudgeTimer)
  sfx.riserStop()
  haptics.stop()
})

defineExpose({ isBusy: () => phase.value !== 'idle' })
</script>

<style scoped>
.rb-scene {
  position: relative;
  width: 230px;
  height: 230px;
  display: grid;
  place-items: center;
}

/* ---------------- 礼盒本体 ---------------- */

.rb-box {
  position: absolute;
  inset: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 12px;
  border-radius: var(--bb-r-shell);
  color: #fff;
  cursor: pointer;
  touch-action: none;
  -webkit-user-select: none;
  user-select: none;
  -webkit-touch-callout: none;
  will-change: transform;
  background:
    radial-gradient(150px 120px at 22% 12%, rgba(255, 255, 255, 0.3), rgba(255, 255, 255, 0) 70%),
    linear-gradient(148deg, #9b7bf8 0%, #7b58f2 46%, #5b4fe7 100%);
  box-shadow: var(--bb-shadow-violet);
  transition: box-shadow 0.3s ease;
  outline: none;
}

.rb-box:hover {
  box-shadow: 0 18px 34px rgba(112, 85, 235, 0.34);
}

.rb-box:focus-visible {
  box-shadow: 0 0 0 3px rgba(137, 96, 245, 0.42), var(--bb-shadow-violet);
}

.rb-body {
  position: absolute;
  inset: 0;
  border-radius: inherit;
  background: linear-gradient(180deg, rgba(255, 255, 255, 0.16) 0 26%, rgba(0, 0, 0, 0.06) 26%, rgba(0, 0, 0, 0.16) 100%);
  pointer-events: none;
}

/* 顶盖：一条亮边把"盖子"和"盒身"分开 */
.rb-lid {
  position: absolute;
  left: 0;
  right: 0;
  top: 0;
  height: 26%;
  border-radius: var(--bb-r-shell) var(--bb-r-shell) 6px 6px;
  background: linear-gradient(180deg, rgba(255, 255, 255, 0.24), rgba(255, 255, 255, 0.05));
  box-shadow: inset 0 -1px 0 rgba(255, 255, 255, 0.34);
  pointer-events: none;
}

.rb-tape {
  position: absolute;
  left: 50%;
  top: 0;
  width: 34px;
  height: 100%;
  transform: translateX(-50%);
  background: linear-gradient(90deg, rgba(255, 255, 255, 0.06), rgba(255, 255, 255, 0.34) 26%, rgba(255, 255, 255, 0.5) 50%, rgba(255, 255, 255, 0.34) 74%, rgba(255, 255, 255, 0.06));
  pointer-events: none;
}

.rb-seam {
  position: absolute;
  left: 8%;
  right: 8%;
  top: 26%;
  height: 2px;
  border-radius: 2px;
  background: #fff;
  box-shadow: 0 0 14px 3px rgba(255, 236, 168, 0.9), 0 0 30px 8px rgba(255, 180, 90, 0.45);
  transform-origin: center;
  will-change: opacity, transform;
  pointer-events: none;
}

.rb-cracks {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  pointer-events: none;
  filter: drop-shadow(0 0 4px rgba(255, 255, 255, 0.85));
}

.rb-halo {
  position: absolute;
  inset: -22%;
  border-radius: 50%;
  background: radial-gradient(circle, rgba(255, 244, 200, 0.55) 0%, rgba(255, 196, 110, 0.24) 38%, rgba(255, 180, 90, 0) 68%);
  pointer-events: none;
}

.is-charging .rb-icon {
  opacity: 0.4;
  transform: scale(0.92);
}

.rb-icon {
  position: relative;
  transition: opacity 0.25s ease, transform 0.25s ease;
  width: 76px;
  height: 76px;
  display: grid;
  place-items: center;
  border-radius: 22px;
  background: rgba(255, 255, 255, 0.18);
  pointer-events: none;
}

.rb-icon :deep(svg) {
  width: 42px;
  height: 42px;
}

.rb-label {
  position: relative;
  font-size: 15px;
  font-weight: 600;
  letter-spacing: 0.5px;
  pointer-events: none;
}

/* 点一下就松手时的提示抖动 */
.is-nudge {
  animation: rbNudge 0.42s cubic-bezier(0.36, 0.07, 0.19, 0.97) 1;
}

@keyframes rbNudge {
  0%, 100% { transform: translate3d(0, 0, 0); }
  22% { transform: translate3d(-7px, 0, 0) rotate(-1.2deg); }
  50% { transform: translate3d(6px, 0, 0) rotate(1deg); }
  76% { transform: translate3d(-3px, 0, 0); }
}

/* 蓄力进度环：画在盒面内侧，浅底上也能看清 */
.rb-arc {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  pointer-events: none;
  transition: opacity 0.18s ease;
}

/* ---------------- 碎片与尘屑 ---------------- */

.rb-shards,
.rb-dust {
  position: absolute;
  inset: 0;
  pointer-events: none;
}

/* 碎片与尘屑是 JS 动态创建的，必须用 :deep() 才能吃到 scoped 样式 */
.rb-shards :deep(.rb-shard) {
  position: absolute;
  inset: 0;
  background:
    radial-gradient(150px 120px at 22% 12%, rgba(255, 255, 255, 0.3), rgba(255, 255, 255, 0) 70%),
    linear-gradient(168deg, rgba(255, 255, 255, 0.2) 0 26%, rgba(0, 0, 0, 0.08) 26%, rgba(0, 0, 0, 0.2) 100%),
    linear-gradient(148deg, #9b7bf8 0%, #7b58f2 46%, #5b4fe7 100%);
  will-change: transform, opacity;
}

.rb-dust :deep(.rb-speck) {
  position: absolute;
  border-radius: 1px;
  background: linear-gradient(180deg, #d9cdfb, #7c5bf2);
  will-change: transform, opacity;
}

/* ---------------- 冲击帧 ---------------- */

.rb-flash {
  position: absolute;
  inset: -60%;
  border-radius: 50%;
  background: radial-gradient(circle, #ffffff 0%, rgba(196, 176, 255, 0.92) 26%, rgba(124, 91, 242, 0.55) 46%, rgba(124, 91, 242, 0) 68%);
  opacity: 0;
  pointer-events: none;
}

.rb-rays {
  position: absolute;
  left: 50%;
  top: 50%;
  width: 420px;
  height: 420px;
  margin: -210px 0 0 -210px;
  opacity: 0;
  pointer-events: none;
  background: repeating-conic-gradient(from 0deg, rgba(124, 91, 242, 0.92) 0deg 1.1deg, rgba(124, 91, 242, 0) 1.1deg 5.6deg);
  -webkit-mask-image: radial-gradient(circle, rgba(0, 0, 0, 0) 18%, rgba(0, 0, 0, 0.95) 44%, rgba(0, 0, 0, 0) 78%);
  mask-image: radial-gradient(circle, rgba(0, 0, 0, 0) 18%, rgba(0, 0, 0, 0.95) 44%, rgba(0, 0, 0, 0) 78%);
}

.rb-wave {
  position: absolute;
  left: 50%;
  top: 50%;
  width: 260px;
  height: 260px;
  margin: -130px 0 0 -130px;
  border-radius: 50%;
  border: 7px solid rgba(124, 91, 242, 0.92);
  box-shadow: 0 0 30px rgba(150, 116, 255, 0.95), inset 0 0 26px rgba(196, 178, 255, 0.9);
  opacity: 0;
  pointer-events: none;
}

.rb-wave--lag {
  border-color: rgba(178, 150, 255, 0.7);
}

/* ---------------- 等待接口的占位 ---------------- */

.rb-scanning {
  position: absolute;
  left: 50%;
  top: 50%;
  width: 180px;
  transform: translate(-50%, -50%);
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 10px;
}

.rb-scanning-bar {
  width: 120px;
  height: 3px;
  border-radius: 3px;
  background: linear-gradient(90deg, rgba(137, 96, 245, 0) 0%, var(--bb-violet) 50%, rgba(137, 96, 245, 0) 100%);
  background-size: 200% 100%;
  animation: rbScan 1.1s linear infinite;
}

.rb-scanning-text {
  font-size: 12px;
  color: var(--bb-muted);
}

@keyframes rbScan {
  from {
    background-position: -100% 0;
  }
  to {
    background-position: 100% 0;
  }
}

.is-gone {
  min-height: 230px;
}

/* 炸开的瞬间本体让位给碎片，否则碎片飞走后会露出一个完整的盒子 */
.is-burst .rb-box,
.is-gone .rb-box {
  visibility: hidden;
}

@media (prefers-reduced-motion: reduce) {
  .rb-scanning-bar {
    animation: none;
  }
}
</style>
