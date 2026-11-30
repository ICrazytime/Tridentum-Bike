import { Vector3 } from 'three'

const axis = new Vector3()
const plane = new Vector3()

export function twoBone(start: Vector3, end: Vector3, pole: Vector3, upper: number, lower: number, joint: Vector3) {
  axis.subVectors(end, start)
  const reach = Math.max(.00001, axis.length())
  axis.multiplyScalar(1 / reach)
  const distance = Math.min(upper + lower - .00001, Math.max(Math.abs(upper - lower) + .00001, reach))
  const along = (upper * upper - lower * lower + distance * distance) / (2 * distance)
  const offset = Math.sqrt(Math.max(0, upper * upper - along * along))
  plane.copy(pole).addScaledVector(axis, -pole.dot(axis)).normalize()
  return joint.copy(start).addScaledVector(axis, along).addScaledVector(plane, offset)
}
