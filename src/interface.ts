import chapters from './chapters.json'

const links = [...document.querySelectorAll<HTMLAnchorElement>('.rail a')]
const copy = [...document.querySelectorAll<HTMLElement>('.chapter')]
const percent = document.querySelector<HTMLElement>('#percent')!
const number = document.querySelector<HTMLElement>('#chapter-number')!
const altitude = document.querySelector<HTMLElement>('#altitude')!
const profile = document.querySelector<HTMLCanvasElement>('#profile')!
const context = profile.getContext('2d')!
const format = new Intl.NumberFormat('en').format
const halfway = chapters.slice(1).map((chapter, index) => (chapter.at + chapters[index].at) / 2)

export function chapterIndex(progress: number) {
  const next = halfway.findIndex(midpoint => progress < midpoint)
  return next < 0 ? chapters.length - 1 : next
}

function smooth(t: number) {
  const n = Math.min(1, Math.max(0, t))
  return n * n * (3 - 2 * n)
}

let previous = -1
let lastPercent = -1
let lastElevation = -1
let heights: number[] = []

export function setProfile(samples: { y: number }[]) {
  const maximum = Math.max(...samples.map(point => point.y))
  const minimum = Math.min(...samples.map(point => point.y))
  heights = samples.map(point => 3 + (maximum - point.y) / (maximum - minimum) * (profile.height - 6))
}

export function clearActiveChapter() {
  copy[previous]?.classList.remove('active')
  links[previous]?.removeAttribute('aria-current')
  delete document.body.dataset.side
  previous = -1
}

export function renderInterface(progress: number, at: number, height: number) {
  const index = chapterIndex(progress)
  if (index !== previous) {
    copy[previous]?.classList.remove('active')
    links[previous]?.removeAttribute('aria-current')
    copy[index].classList.add('active')
    links[index].setAttribute('aria-current', 'location')
    document.body.dataset.side = chapters[index].side
    number.textContent = String(index).padStart(2, '0')
    previous = index
  }
  const chapter = copy[index]
  const inRange = index === 0 ? 1 : smooth((progress - halfway[index - 1]) / .047)
  const outRange = index === halfway.length ? 1 : smooth((halfway[index] - progress) / .046)
  const envelope = Math.min(inRange, outRange)
  const prose = smooth((inRange - .20) / .80) * outRange
  chapter.style.setProperty('--opacity', String(envelope))
  chapter.style.setProperty('--label-shift', `${8 * (1 - inRange)}px`)
  chapter.style.setProperty('--title-shift', `${100 * (1 - inRange)}%`)
  chapter.style.setProperty('--body-shift', `${12 * (1 - inRange)}px`)
  chapter.style.setProperty('--body-opacity', String(prose))

  const rounded = Math.round(progress * 100)
  if (rounded !== lastPercent) {
    lastPercent = rounded
    percent.textContent = rounded + '%'
  }
  const elevation = Math.round((height - 3) * 20 + 1300)
  if (elevation !== lastElevation) {
    lastElevation = elevation
    altitude.textContent = format(elevation) + ' m'
  }
  if (!heights.length || !context) return
  const x = at * (profile.width - 4) + 2
  context.clearRect(0, 0, profile.width, profile.height)
  context.beginPath()
  heights.forEach((value, i) => {
    const point = 2 + i / (heights.length - 1) * (profile.width - 4)
    if (!i) context.moveTo(point, value)
    else context.lineTo(point, value)
  })
  context.lineWidth = 1.3
  context.strokeStyle = '#454545'
  context.stroke()
  context.save()
  context.beginPath()
  context.rect(0, 0, x, profile.height)
  context.clip()
  context.beginPath()
  heights.forEach((value, i) => {
    const point = 2 + i / (heights.length - 1) * (profile.width - 4)
    if (!i) context.moveTo(point, value)
    else context.lineTo(point, value)
  })
  context.strokeStyle = '#b8b8b8'
  context.stroke()
  context.restore()
  context.beginPath()
  context.arc(x, heights[Math.round(at * (heights.length - 1))], 2.5, 0, Math.PI * 2)
  context.fillStyle = '#fff'
  context.fill()
}

export function bindNavigation(reducedMotion: MediaQueryList) {
  document.addEventListener('click', event => {
    if (event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
    const link = (event.target as HTMLElement).closest<HTMLAnchorElement>('a[href^="#"]')
    if (!link) return
    const section = document.getElementById(link.hash.slice(1))
    if (!section) return
    if (location.hash !== link.hash) history.pushState(null, '', link.hash)
    event.preventDefault()
    const moveFocus = event.detail === 0 || link.classList.contains('skip')
    section.scrollIntoView({ behavior: reducedMotion.matches || moveFocus ? 'instant' : 'smooth' })
    if (moveFocus) {
      window.dispatchEvent(new Event('journeyjump'))
      requestAnimationFrame(() => requestAnimationFrame(() => {
        section.querySelector<HTMLElement>('h1,h2')?.focus({ preventScroll: true })
      }))
    }
  })
}
