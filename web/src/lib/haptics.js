/**
 * 振动反馈（分级）
 *
 * 现实约束：navigator.vibrate 只有 Chromium 内核实现（安卓 Chrome / 微信 X5 / WebView），
 * iOS Safari 从未支持、WebKit 官方明确反对，Firefox 已在 129 版移除。
 * 因此这里把它当作"增量反馈"：不支持就静默跳过，视觉与声音必须独立成立。
 *
 * 另外：
 * - 需要 sticky user activation（必须在手势里触发，本项目在 pointerdown 里）
 * - 单次上限 10s，这里所有模式都远低于此
 * - 尊重 prefers-reduced-motion 与用户手动开关
 */

const STORAGE_KEY = 'bb_haptic_enabled'

function reduceMotion() {
  if (typeof window === 'undefined' || !window.matchMedia) return false
  return window.matchMedia('(prefers-reduced-motion: reduce)').matches
}

function supported() {
  return typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function'
}

let enabled = (() => {
  if (typeof window === 'undefined') return false
  try {
    const saved = window.localStorage.getItem(STORAGE_KEY)
    if (saved === 'off') return false
    if (saved === 'on') return true
  } catch (e) {
    /* 隐私模式可能抛错 */
  }
  // 默认跟随系统：开启减弱动效的用户默认不振动
  return !reduceMotion()
})()

export function isSupported() {
  return supported()
}

export function isEnabled() {
  return enabled && supported()
}

export function setEnabled(v) {
  enabled = !!v
  if (!enabled) stop()
  try {
    window.localStorage.setItem(STORAGE_KEY, enabled ? 'on' : 'off')
  } catch (e) {
    /* ignore */
  }
}

export function stop() {
  if (!supported()) return
  try {
    navigator.vibrate(0)
  } catch (e) {
    /* ignore */
  }
}

function fire(pattern) {
  if (!enabled || !supported()) return
  try {
    navigator.vibrate(pattern)
  } catch (e) {
    /* ignore */
  }
}

/** 蓄力心跳：轻脉冲，越接近满蓄力越强（不叠加，先停再起） */
export function chargeTick(p) {
  const dur = Math.round(6 + 10 * Math.min(1, p))
  fire(dur)
}

/** 蓄力到顶的"咬住"：短促一记 */
export function lock() {
  fire([18])
}

/** 炸开：三段式，先重后长，手先于眼知道结果 */
export function burst() {
  fire([46, 24, 130])
}

/** 取消/放弃：一次轻回弹 */
export function cancel() {
  fire([12])
}

/** 揭晓落定：两声确认 */
export function success() {
  fire([22, 60, 22])
}

/** 错误/不可开盒：三短 */
export function error() {
  fire([16, 40, 16, 40, 16])
}
