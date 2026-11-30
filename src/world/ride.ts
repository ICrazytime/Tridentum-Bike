import { MathUtils, Matrix4, Quaternion, Vector3 } from 'three'
import { createBike, crankCenter, crankRadius, halfBase, wheelRadius } from './bike'
import { connect } from './meshes'
import { createRider } from './rider'
import { length, pointAt, route, stations } from './route'

const axis = new Vector3(0, 0, 1)
const up = new Vector3(0, 1, 0)
const count = 720
const cadence = new Float32Array(count + 1)
const effort = new Float32Array(count + 1)
for (let i = 0; i <= count; i++) {
  const at = i / count
  const slope = -route.getTangentAt(at).y
  const nearFinish = MathUtils.smoothstep(at, .95, 1)
  const coast = MathUtils.smoothstep(slope, .28, .53) * MathUtils.smoothstep(at, .025, .14)
  effort[i] = (1 - coast) * (1 - nearFinish)
  if (i) cadence[i] = cadence[i - 1] + (effort[i] + effort[i - 1]) / 2 * length / count * 1.67
}

export function crankPhase(at: number) {
  const sample = MathUtils.clamp(at, 0, 1) * count
  const index = Math.min(count - 1, Math.floor(sample))
  return MathUtils.lerp(cadence[index], cadence[index + 1], sample - index)
}

export function createRide() {
  const bike = createBike()
  const { group, frame, steering, grips, wheels, pedalNodes } = bike
  const pose = createRider(frame)
  const rear = new Vector3(), front = new Vector3(), forward = new Vector3(), right = new Vector3(), vertical = new Vector3()
  const ahead = new Vector3(), behind = new Vector3(), turnAxis = new Vector3()
  const basis = new Matrix4()
  const bank = new Quaternion()
  const pedals = [new Vector3(), new Vector3()]
  const hands = [new Vector3(), new Vector3()]
  const attachment = new Vector3()
  const ground = new Vector3()
  const level = new Quaternion()
  const halfWheelbase = halfBase / length

  function update(at: number) {
    pointAt(at - halfWheelbase, rear)
    pointAt(at + halfWheelbase, front)
    forward.subVectors(front, rear).normalize()
    right.crossVectors(up, forward).normalize()
    vertical.crossVectors(forward, right).normalize()
    level.setFromRotationMatrix(basis.makeBasis(right, vertical, forward))
    ground.copy(front).add(rear).multiplyScalar(.5)

    route.getTangentAt(Math.max(0, at - .004), behind)
    route.getTangentAt(Math.min(1, at + .006), ahead)
    const turn = turnAxis.crossVectors(behind, ahead).y
    const envelope = MathUtils.smoothstep(at, 0, .025) * (1 - MathUtils.smoothstep(at, .975, 1))
    const lean = MathUtils.clamp(-turn * 1.26, -.30, .30) * envelope
    bank.setFromAxisAngle(axis, lean)
    group.quaternion.copy(level).multiply(bank)
    group.position.copy(ground).addScaledVector(vertical, wheelRadius * (1 - Math.cos(lean)) + .009)

    steering.rotation.y = MathUtils.clamp(turn * .91, -.29, .29)
    const spin = at * length / wheelRadius
    for (const wheel of wheels) wheel.rotation.x = spin
    const angle = crankPhase(at)
    const coast = 1 - effort[Math.round(at * count)]
    const suspension = Math.sin(at * length * 7.2) * .012 * envelope * (1 - coast * .45)
    frame.position.y = suspension
    steering.updateMatrix()
    pedalNodes.forEach(({ pedal, arm }, index) => {
      const side = index * 2 - 1
      const phase = angle + index * Math.PI
      attachment.copy(crankCenter).x = side * .064
      pedal.position.set(side * .14, crankCenter.y + Math.cos(phase) * crankRadius, crankCenter.z + Math.sin(phase) * crankRadius)
      connect(arm, attachment, pedal.position, .016)
      pedals[index].copy(pedal.position).y += .025
      hands[index].copy(grips[index]).applyMatrix4(steering.matrix).y -= suspension
    })
    pose(pedals, hands, forward.y, lean, Math.sin(angle * 2) * .014 * (1 - coast) * envelope, coast)
  }
  update(stations[0])
  return { group, ground, level, update }
}
