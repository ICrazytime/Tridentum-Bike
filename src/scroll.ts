import gsap from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'

gsap.registerPlugin(ScrollTrigger)

export function bindScroll(onChange: (progress: number) => void) {
  return ScrollTrigger.create({
    trigger: '.chapters',
    start: 'top top',
    end: 'bottom bottom',
    invalidateOnRefresh: true,
    onUpdate: self => onChange(self.progress),
    onRefresh: self => onChange(self.progress),
  })
}
