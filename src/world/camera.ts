import { MathUtils, PerspectiveCamera, Vector3 } from 'three'
import chapters from '../chapters.json'
import { pointAt, route, tunnelEnd, tunnelStart } from './route'
import { terrainHeight } from './terrain'

const { clamp, lerp, smoothstep } = MathUtils
const up = new Vector3(0, 1, 0)
const summitCamera = new Vector3(67, 87, 112)
const summitFocus = new Vector3(-20, 34, 12)
const mobileCamera = new Vector3(57, 90, 112)
const mobileFocus = new Vector3(14, 29, 15)
const overviewEye = new Vector3(103, 166, 129)
const overviewAim = new Vector3(28, 29, 7)
const valleyEye = new Vector3(108, 72, 126)
const valleyAim = new Vector3(14, 26, 0)
const overviewMobileAim = new Vector3(16, 14, 15)
const valleyMobileAim = new Vector3(21, 13, 18)

export function createCamera() {
  const camera = new PerspectiveCamera(39, 1, .12, 390)
  const center = new Vector3(), direction = new Vector3(), right = new Vector3()
  const eye = new Vector3(), target = new Vector3(), screenRight = new Vector3()
  const tunnelEye = new Vector3(), tunnelAim = new Vector3()
  const detailEye = new Vector3(), detailAim = new Vector3()
  const introEye = new Vector3(), introAim = new Vector3()

  function update(progress: number, at: number, mobile: boolean, intro: number, reduced: boolean) {
    const upcoming = chapters.findIndex(chapter => chapter.at > progress)
    const to = upcoming < 0 ? chapters.length - 1 : upcoming
    const from = Math.max(0, to - 1)
    const left = chapters[from], rightChapter = chapters[to]
    const t = smoothstep(progress, left.at, rightChapter.at)
    const [a, d, e, look] = left.shot
    const [nextAngle, nextDistance, nextElevation, nextLook] = rightChapter.shot
    const angle = a + Math.atan2(Math.sin(nextAngle - a), Math.cos(nextAngle - a)) * t
    const distance = lerp(d, nextDistance, t) * (mobile ? 1.34 : 1)
    const elevation = lerp(e, nextElevation, t)

    pointAt(at, center)
    route.getTangentAt(at, direction)
    direction.y = 0
    direction.normalize()
    right.crossVectors(up, direction)
    eye.copy(center).addScaledVector(right, Math.sin(angle) * distance)
      .addScaledVector(direction, Math.cos(angle) * distance).y += Math.max(1.05, distance * elevation)
    eye.y = Math.max(eye.y, terrainHeight(eye.x, eye.z) + 1.4)
    target.copy(center).addScaledVector(direction, lerp(look, nextLook, t) * Math.min(distance, 16)).y += .95
    screenRight.subVectors(target, eye).cross(up).normalize()
    const placement = lerp(left.side === 'left' ? -1 : left.side === 'right' ? 1 : 0, rightChapter.side === 'left' ? -1 : rightChapter.side === 'right' ? 1 : 0, t)
    if (mobile) target.y -= distance * .30
    else target.addScaledVector(screenRight, placement * Math.min(distance * .21, 15))

    const detail = reduced ? 0 : smoothstep(progress, .167, .209) * (1 - smoothstep(progress, .209, .259))
    if (detail > 0) {
      detailEye.copy(center).addScaledVector(right, -2.9).addScaledVector(direction, .95)
      detailEye.y = Math.max(center.y + .62, terrainHeight(detailEye.x, detailEye.z) + .65)
      detailAim.copy(center).addScaledVector(direction, .22).y += mobile ? .29 : .63
      eye.lerp(detailEye, detail)
      target.lerp(detailAim, detail)
    }

    const tunnel = smoothstep(at, tunnelStart - .05, tunnelStart + .012) * (1 - smoothstep(at, tunnelEnd - .012, tunnelEnd + .037))
    pointAt(Math.max(0, at - .013), tunnelEye).y += 1.18
    const tunnelOffset = Math.sin(at * 38) * .35
    tunnelEye.addScaledVector(right, tunnelOffset)
    pointAt(Math.min(1, at + .016), tunnelAim).y += mobile ? .31 : .94
    if (!mobile) tunnelAim.addScaledVector(right, -1.68)
    eye.lerp(tunnelEye, tunnel)
    target.lerp(tunnelAim, tunnel)

    const start = 1 - smoothstep(progress, .012, .126)
    introEye.copy(mobile ? mobileCamera : summitCamera)
    introAim.copy(mobile ? mobileFocus : summitFocus)
    if (!reduced) introEye.lerp(center, .055 * intro)
    eye.lerp(introEye, start)
    target.lerp(introAim, start)
    const overview = smoothstep(progress, .758, .851)
    const arrival = smoothstep(progress, .866, 1)
    eye.lerp(overviewEye, overview)
    target.lerp(mobile ? overviewMobileAim : overviewAim, overview)
    eye.lerp(valleyEye, arrival)
    target.lerp(mobile ? valleyMobileAim : valleyAim, arrival)
    const fov = lerp(lerp(mobile ? 56 : 40, mobile ? 63 : 50, detail), mobile ? 61 : 55, tunnel)
    camera.fov = clamp(fov, 35, 65)
    camera.position.copy(eye)
    camera.lookAt(target)
    camera.updateProjectionMatrix()
  }
  return { camera, update }
}
