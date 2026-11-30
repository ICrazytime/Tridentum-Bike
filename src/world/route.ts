import { CatmullRomCurve3, MathUtils, Vector3 } from 'three'
import chapters from '../chapters.json' with { type: 'json' }

const coordinates = [
  [8, 62, -25], [14, 60, -20], [14, 56, -10], [5, 52, -4], [-8, 49, -9],
  [-21, 46, -4], [-22, 42, 7], [-16, 39, 16], [-8, 37, 18], [1, 36.5, 17],
  [11, 36, 16], [19, 33, 12], [28, 31, 10], [37, 29, 14], [43, 26, 23],
  [36, 22, 30], [23, 19, 31], [16, 16, 38], [23, 12, 47], [38, 8, 47],
  [52, 4, 49], [59, 3, 58],
]
export const route = new CatmullRomCurve3(coordinates.map(([x, y, z]) => new Vector3(x, y, z)))
route.arcLengthDivisions = (coordinates.length - 1) * 100
const arcLengths = route.getLengths()
export const length = route.getLength()
export const stations = chapters.map(chapter => arcLengths[chapter.point * 100] / length)
export const bridgeStart = arcLengths[800] / length
export const bridgeEnd = arcLengths[1000] / length
export const tunnelStart = arcLengths[1100] / length
export const tunnelEnd = arcLengths[1300] / length
export const samples = route.getSpacedPoints(760)
const buckets = new Map<string, number[]>()
const tile = 12
for (let index = 0; index < samples.length; index++) {
  const { x, z } = samples[index]
  const key = `${Math.floor(x / tile)},${Math.floor(z / tile)}`
  const bucket = buckets.get(key) ?? []
  bucket.push(index)
  buckets.set(key, bucket)
}

export function routeNear(x: number, z: number) {
  const cx = Math.floor(x / tile)
  const cz = Math.floor(z / tile)
  let squared = Infinity
  let index = 0
  for (let a = cx - 1; a <= cx + 1; a++) {
    for (let b = cz - 1; b <= cz + 1; b++) {
      const bucket = buckets.get(`${a},${b}`)
      if (!bucket) continue
      for (const candidate of bucket) {
        const point = samples[candidate]
        const distance = (x - point.x) ** 2 + (z - point.z) ** 2
        if (distance < squared) {
          squared = distance
          index = candidate
        }
      }
    }
  }
  return { distance: Math.sqrt(squared), at: index / (samples.length - 1), y: samples[index].y }
}

export function pointAt(at: number, target = new Vector3()) {
  if (at >= 0 && at <= 1) return route.getPointAt(at, target)
  const end = at < 0 ? 0 : 1
  route.getPointAt(end, target)
  return target.addScaledVector(route.getTangentAt(end), (at - end) * length)
}

export function journeyPosition(progress: number) {
  const next = chapters.findIndex(chapter => chapter.at > progress)
  if (next < 0) return 1
  const from = Math.max(0, next - 1)
  const t = MathUtils.clamp((progress - chapters[from].at) / (chapters[next].at - chapters[from].at), 0, 1)
  return MathUtils.lerp(stations[from], stations[next], MathUtils.lerp(t * t * (3 - 2 * t), t, .22))
}
