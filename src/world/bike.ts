import { BufferGeometry, Group, LineBasicMaterial, LineSegments, Mesh, TorusGeometry, Vector3 } from 'three'
import { cubeGeometry, dark, iron, pipe, silver, white } from './meshes'

export const wheelRadius = .36
export const halfBase = .56
export const crankRadius = .155
export const crankCenter = new Vector3(0, .30, -.078)
const v = (x: number, y: number, z: number) => new Vector3(x, y, z)

export function createBike() {
  const group = new Group()
  const frame = new Group()
  group.add(frame)
  const rear = v(0, wheelRadius, -halfBase)
  const front = v(0, wheelRadius, halfBase)
  const saddle = v(0, .88, -.24)
  const top = v(0, .76, .34)
  const down = v(0, .57, .39)
  pipe(frame, silver, crankCenter, saddle, .032)
  pipe(frame, white, saddle, top, .034)
  pipe(frame, silver, crankCenter, down, .044)
  pipe(frame, iron, top, down, .043)
  for (const sign of [-1, 1]) {
    const dropout = rear.clone().setX(.052 * sign)
    pipe(frame, silver, dropout, crankCenter, .019)
    pipe(frame, silver, dropout, saddle, .018)
  }
  const seat = new Mesh(cubeGeometry, dark)
  seat.scale.set(.159, .049, .26)
  seat.position.copy(saddle).add(v(0, .025, .029))
  frame.add(seat)

  const steering = new Group()
  steering.position.copy(front)
  group.add(steering)
  const forkTop = v(0, .287, -.173)
  const barBase = v(0, .47, -.091)
  const grips = [-1, 1].map(sign => v(sign * .238, .48, -.135))
  pipe(steering, iron, forkTop, v(0, .416, -.203), .039)
  pipe(steering, silver, v(0, .416, -.203), barBase, .026)
  for (let i = 0; i < grips.length; i++) {
    const dropout = v(Math.sign(grips[i].x) * .052, 0, 0)
    pipe(steering, silver, dropout, forkTop.clone().setX(dropout.x), .024)
    pipe(steering, silver, barBase, grips[i], .020)
    pipe(steering, dark, grips[i].clone().multiply(v(.74, 1, 1)), grips[i].clone().multiply(v(1.15, 1, 1)), .030)
  }

  const tire = new TorusGeometry(wheelRadius - .031, .031, 9, 38)
  const rim = new TorusGeometry(wheelRadius - .057, .011, 6, 36)
  const spokes: Vector3[] = []
  for (let spoke = 0; spoke < 12; spoke++) {
    const angle = spoke * Math.PI / 6
    spokes.push(v(0, Math.cos(angle + .8) * .034, Math.sin(angle + .8) * .034), v(0, Math.cos(angle) * .30, Math.sin(angle) * .30))
  }
  const spokeGeometry = new BufferGeometry().setFromPoints(spokes)
  const spokeMaterial = new LineBasicMaterial({ color: '#a2a2a2' })
  function wheel(parent: Group, at: Vector3) {
    const wheelGroup = new Group()
    wheelGroup.position.copy(at)
    parent.add(wheelGroup)
    for (const [geometry, material] of [[tire, dark], [rim, silver]] as const) {
      const mesh = new Mesh(geometry, material)
      mesh.rotation.y = Math.PI / 2
      wheelGroup.add(mesh)
    }
    wheelGroup.add(new LineSegments(spokeGeometry, spokeMaterial))
    pipe(wheelGroup, iron, v(-.067, 0, 0), v(.067, 0, 0), .037)
    return wheelGroup
  }
  const wheels = [wheel(group, rear), wheel(steering, v(0, 0, 0))]
  const pedalNodes = [-1, 1].map(() => {
    const arm = pipe(frame, silver)
    const pedal = new Mesh(cubeGeometry, silver)
    pedal.scale.set(.106, .025, .075)
    frame.add(pedal)
    return { arm, pedal }
  })
  const chainring = new Mesh(new TorusGeometry(.084, .009, 6, 20), iron)
  chainring.position.copy(crankCenter).x = .067
  chainring.rotation.y = Math.PI / 2
  frame.add(chainring)

  return { group, frame, steering, grips, wheels, pedalNodes }
}
