/**
 * 轻量 Web Audio 合成音效
 * 不依赖任何音频素材文件：噪声缓冲 + 振荡器 + 滤波器实时合成，
 * 体积为 0，参数可调，随蓄力进度连续变化。
 *
 * 浏览器策略：AudioContext 必须在用户手势里创建/恢复，
 * 调用方在 pointerdown / keydown 时先调 unlock()。
 */

let ctx = null
let master = null
let noiseBuf = null
let enabled = true
let riser = null

/** 确定性噪声（不用 Math.random，保证每次听感一致） */
function fillNoise(data) {
  let seed = 20261125
  for (let i = 0; i < data.length; i += 1) {
    seed = (seed * 1664525 + 1013904223) >>> 0
    data[i] = (seed / 4294967296) * 2 - 1
  }
}

function ensure() {
  if (typeof window === 'undefined') return null
  if (!ctx) {
    const AC = window.AudioContext || window.webkitAudioContext
    if (!AC) return null
    try {
      ctx = new AC()
    } catch (e) {
      return null
    }
    master = ctx.createGain()
    master.gain.value = 0.85
    master.connect(ctx.destination)

    const len = Math.floor(ctx.sampleRate * 1.5)
    noiseBuf = ctx.createBuffer(1, len, ctx.sampleRate)
    fillNoise(noiseBuf.getChannelData(0))
  }
  if (ctx.state === 'suspended') ctx.resume()
  return ctx
}

function noiseSource(c) {
  const src = c.createBufferSource()
  src.buffer = noiseBuf
  src.loop = true
  return src
}

/** 在用户手势里调用一次，解锁音频 */
export function unlock() {
  ensure()
}

export function setEnabled(v) {
  enabled = !!v
  if (!enabled) riserStop()
}

export function isEnabled() {
  return enabled
}

/* ---------------- 蓄力 riser：音高与亮度随进度上行 ---------------- */

export function riserStart() {
  const c = ensure()
  if (!c || !enabled) return
  riserStop()
  const osc = c.createOscillator()
  const sub = c.createOscillator()
  const lp = c.createBiquadFilter()
  const g = c.createGain()

  osc.type = 'sawtooth'
  sub.type = 'square'
  osc.frequency.value = 88
  sub.frequency.value = 44
  lp.type = 'lowpass'
  lp.frequency.value = 300
  lp.Q.value = 7
  g.gain.value = 0.0001

  osc.connect(lp)
  sub.connect(lp)
  lp.connect(g)
  g.connect(master)
  osc.start()
  sub.start()
  g.gain.exponentialRampToValueAtTime(0.05, c.currentTime + 0.2)
  riser = { osc, sub, lp, g }
}

export function riserUpdate(p) {
  if (!ctx || !riser || !enabled) return
  const t = ctx.currentTime
  const f = 88 + 420 * p * p
  try {
    riser.osc.frequency.setTargetAtTime(f, t, 0.04)
    riser.sub.frequency.setTargetAtTime(f * 0.5, t, 0.04)
    riser.lp.frequency.setTargetAtTime(300 + 2600 * p, t, 0.05)
    riser.g.gain.setTargetAtTime(0.04 + 0.11 * p, t, 0.05)
  } catch (e) {
    /* 节点已被回收，忽略 */
  }
}

export function riserStop() {
  if (!ctx || !riser) return
  const node = riser
  riser = null
  const t = ctx.currentTime
  try {
    node.g.gain.cancelScheduledValues(t)
    node.g.gain.setTargetAtTime(0.0001, t, 0.03)
    node.osc.stop(t + 0.16)
    node.sub.stop(t + 0.16)
  } catch (e) {
    /* ignore */
  }
}

/* ---------------- 撕裂：带通噪声 + 快速包络 ---------------- */

export function tear(intensity = 0.6) {
  const c = ensure()
  if (!c || !enabled) return
  const t = c.currentTime
  const src = noiseSource(c)
  const bp = c.createBiquadFilter()
  const g = c.createGain()
  bp.type = 'bandpass'
  bp.frequency.value = 1500 + 1400 * intensity
  bp.Q.value = 1.1
  g.gain.value = 0.0001
  src.connect(bp)
  bp.connect(g)
  g.connect(master)
  const peak = 0.10 + 0.22 * intensity
  g.gain.exponentialRampToValueAtTime(peak, t + 0.012)
  g.gain.exponentialRampToValueAtTime(0.0001, t + 0.18 + 0.16 * intensity)
  src.start(t)
  src.stop(t + 0.42)
}

export function tick(strength = 1) {
  const c = ensure()
  if (!c || !enabled) return
  const t = c.currentTime
  const src = noiseSource(c)
  const bp = c.createBiquadFilter()
  const g = c.createGain()
  bp.type = 'bandpass'
  bp.frequency.value = 3600
  bp.Q.value = 2.4
  g.gain.value = 0.0001
  src.connect(bp)
  bp.connect(g)
  g.connect(master)
  g.gain.exponentialRampToValueAtTime(0.045 * strength, t + 0.006)
  g.gain.exponentialRampToValueAtTime(0.0001, t + 0.05)
  src.start(t)
  src.stop(t + 0.08)
}

/* ---------------- 炸开：冲击噪声 + 低频 thud + 高频碎屑 ---------------- */

export function burst() {
  const c = ensure()
  if (!c || !enabled) return
  const t = c.currentTime

  // 1) 撕裂主体：宽噪声，低通从亮到暗扫下来
  const src = noiseSource(c)
  const hp = c.createBiquadFilter()
  const lp = c.createBiquadFilter()
  const g = c.createGain()
  hp.type = 'highpass'
  hp.frequency.value = 380
  lp.type = 'lowpass'
  lp.frequency.value = 9000
  lp.Q.value = 0.8
  g.gain.value = 0.0001
  src.connect(hp)
  hp.connect(lp)
  lp.connect(g)
  g.connect(master)
  g.gain.exponentialRampToValueAtTime(0.5, t + 0.008)
  g.gain.exponentialRampToValueAtTime(0.0001, t + 0.55)
  lp.frequency.setValueAtTime(9000, t)
  lp.frequency.exponentialRampToValueAtTime(420, t + 0.5)
  src.start(t)
  src.stop(t + 0.6)

  // 2) 低频 thud：把"重量"补上
  const osc = c.createOscillator()
  const og = c.createGain()
  osc.type = 'sine'
  osc.frequency.setValueAtTime(82, t)
  osc.frequency.exponentialRampToValueAtTime(34, t + 0.22)
  og.gain.value = 0.0001
  og.gain.exponentialRampToValueAtTime(0.55, t + 0.01)
  og.gain.exponentialRampToValueAtTime(0.0001, t + 0.34)
  osc.connect(og)
  og.connect(master)
  osc.start(t)
  osc.stop(t + 0.38)

  // 3) 碎屑 sparkle：几粒高频短音，错开 40~240ms
  const pings = [1960, 2460, 3120, 2780, 3620]
  pings.forEach((f, i) => {
    const o = c.createOscillator()
    const gg = c.createGain()
    o.type = 'triangle'
    o.frequency.value = f
    gg.gain.value = 0.0001
    const at = t + 0.04 + i * 0.045
    gg.gain.exponentialRampToValueAtTime(0.05, at + 0.008)
    gg.gain.exponentialRampToValueAtTime(0.0001, at + 0.16)
    o.connect(gg)
    gg.connect(master)
    o.start(at)
    o.stop(at + 0.2)
  })
}

/** 取消/放弃时的轻微回落音 */
export function fizzle() {
  const c = ensure()
  if (!c || !enabled) return
  const t = c.currentTime
  const osc = c.createOscillator()
  const g = c.createGain()
  osc.type = 'sine'
  osc.frequency.setValueAtTime(320, t)
  osc.frequency.exponentialRampToValueAtTime(120, t + 0.16)
  g.gain.value = 0.0001
  g.gain.exponentialRampToValueAtTime(0.06, t + 0.01)
  g.gain.exponentialRampToValueAtTime(0.0001, t + 0.2)
  osc.connect(g)
  g.connect(master)
  osc.start(t)
  osc.stop(t + 0.22)
}

/** 取餐码落定的小确认音 */
export function confirm() {
  const c = ensure()
  if (!c || !enabled) return
  const t = c.currentTime
  ;[880, 1320].forEach((f, i) => {
    const o = c.createOscillator()
    const g = c.createGain()
    o.type = 'sine'
    o.frequency.value = f
    g.gain.value = 0.0001
    const at = t + i * 0.09
    g.gain.exponentialRampToValueAtTime(0.07, at + 0.01)
    g.gain.exponentialRampToValueAtTime(0.0001, at + 0.22)
    o.connect(g)
    g.connect(master)
    o.start(at)
    o.stop(at + 0.26)
  })
}
