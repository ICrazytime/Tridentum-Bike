import '@fontsource-variable/manrope/wght.css'
import '@fontsource/ibm-plex-mono/latin-400.css'
import { bindNavigation, clearActiveChapter, renderInterface, setProfile } from './interface'
import './style.css'
import type { mountScene } from './world/scene'

const reduced = matchMedia('(prefers-reduced-motion: reduce)')
const canvas = document.querySelector<HTMLCanvasElement>('#terrain')!
bindNavigation(reduced)

async function start() {
  let testContext: WebGL2RenderingContext | null = null
  try {
    testContext = canvas.getContext('webgl2', { alpha: false, antialias: false, powerPreference: 'high-performance' })
  } catch {
    return
  }
  if (!testContext) return
  const [{ mountScene, samples }, { bindScroll }, { journeyPosition }] = await Promise.all([
    import('./world/scene'), import('./scroll'), import('./world/route'),
  ])
  const scene: ReturnType<typeof mountScene> = mountScene(canvas, () => stop())
  if (!scene) return
  setProfile(samples.filter((_, i) => i % 8 === 0))
  let target = 0
  let progress = 0
  let request = 0
  let last = 0
  let intro = 0
  let trigger: ReturnType<typeof bindScroll> | undefined
  let jump = true

  function tick(time: number) {
    request = 0
    const interval = last ? time - last : 0
    const dt = Math.min(.15, interval / 1000 || 1 / 60)
    last = time
    const snap = jump || reduced.matches
    jump = false
    progress = snap ? target : target + (progress - target) * Math.exp(-dt * 12)
    if (Math.abs(target - progress) < .00018) progress = target
    intro = reduced.matches || progress > .066 ? 1 : Math.min(1, intro + dt / 1.8)
    const elevation = scene!.render(reduced.matches ? 0 : progress, intro, reduced.matches, interval)
    if (!reduced.matches) renderInterface(progress, journeyPosition(progress), elevation)
    if (progress !== target || intro < 1) wake()
    else last = 0
  }

  function wake() {
    if (!request && !document.hidden) request = requestAnimationFrame(tick)
  }
  function resume() {
    if (document.hidden) {
      cancelAnimationFrame(request)
      request = 0
      last = 0
    } else wake()
  }
  function resize() {
    scene!.resize()
    wake()
  }
  function layout() {
    const anchor = document.elementFromPoint(innerWidth * .5, innerHeight * .5)?.closest('section')?.id
    const targetId = location.hash.slice(1) || anchor
    trigger?.kill()
    trigger = undefined
    document.body.classList.toggle('immersive', !reduced.matches)
    if (!reduced.matches) {
      trigger = bindScroll(value => { target = value; wake() })
      document.getElementById(targetId ?? '')?.scrollIntoView()
      trigger.refresh()
      target = trigger.progress
    } else {
      clearActiveChapter()
      target = 0
      document.getElementById(targetId ?? '')?.scrollIntoView()
    }
    jump = true
    wake()
  }
  function jumpToScroll() {
    trigger?.update()
    if (trigger) target = trigger.progress
    jump = true
    wake()
  }
  function stop() {
    cancelAnimationFrame(request)
    trigger?.kill()
    scene!.dispose()
    window.removeEventListener('resize', resize)
    window.removeEventListener('journeyjump', jumpToScroll)
    document.removeEventListener('visibilitychange', resume)
    reduced.removeEventListener('change', layout)
    document.body.classList.remove('immersive')
    const anchor = location.hash.slice(1) || document.querySelector('.chapter.active')?.id
    clearActiveChapter()
    document.getElementById(anchor ?? '')?.scrollIntoView()
  }

  window.addEventListener('resize', resize, { passive: true })
  document.addEventListener('visibilitychange', resume)
  reduced.addEventListener('change', layout)
  window.addEventListener('journeyjump', jumpToScroll)
  layout()
}

requestAnimationFrame(() => setTimeout(() => {
  start().catch(error => console.warn('The 3D scene could not be loaded.', error))
}, 0))
