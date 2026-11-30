import { Group, IcosahedronGeometry, Mesh, SphereGeometry, Vector3 } from 'three'
import { connect, iron, pipe, silver, white } from './meshes'
import { twoBone } from './ik'

const v = (x = 0, y = 0, z = 0) => new Vector3(x, y, z)

export function createRider(group: Group) {
  const torso = pipe(group, white)
  const shoulders = pipe(group, silver)
  const neck = pipe(group, iron)
  const head = new Mesh(new IcosahedronGeometry(.104, 1), white)
  head.scale.set(.84, 1.06, 1.29)
  group.add(head)
  const jointGeometry = new SphereGeometry(1, 8, 5)
  function limb() {
    const hinge = new Mesh(jointGeometry, iron)
    hinge.scale.setScalar(.042)
    group.add(hinge)
    return { a: pipe(group, silver), b: pipe(group, white), hinge }
  }
  const sides = [-1, 1].map(() => ({ arm: limb(), leg: limb(), foot: pipe(group, white), hand: new Mesh(jointGeometry, white) }))
  for (const { hand } of sides) { hand.scale.setScalar(.035); group.add(hand) }
  const pelvis = v(), chest = v(), hip = v(), shoulder = v(), joint = v(), footEnd = v()
  const kneeDirection = v(.02, -.03, 1)
  const elbowDirection = v(0, -.9, -.45)
  const collar = v(), shoulderRight = v()
  return (feet: Vector3[], hands: Vector3[], grade: number, roll: number, bob: number, coast: number) => {
    pelvis.set(roll * .29, .988 + bob + coast * .035, -.21 + grade * .32)
    chest.set(roll * .40, 1.287 + bob - coast * .045, .16 + grade * .19)
    collar.copy(chest).add(v(0, .045, .051))
    head.position.copy(collar).add(v(0, .118, .063))
    head.rotation.set(-.24 - grade * .4, roll * .28, 0)
    connect(torso, pelvis, chest, .061)
    connect(neck, chest, head.position, .037)
    shoulderRight.copy(chest).x += .149
    collar.copy(chest).x -= .149
    connect(shoulders, collar, shoulderRight, .033)
    sides.forEach(({ arm, leg, foot, hand }, i) => {
      const side = i * 2 - 1
      hip.copy(pelvis).x += side * .092
      shoulder.copy(chest).x += side * .147
      kneeDirection.x = side * .14
      elbowDirection.x = side * .58
      twoBone(hip, feet[i], kneeDirection, .428, .467, joint)
      connect(leg.a, hip, joint, .036)
      connect(leg.b, joint, feet[i], .029)
      leg.hinge.position.copy(joint)
      twoBone(shoulder, hands[i], elbowDirection, .31, .33, joint)
      connect(arm.a, shoulder, joint, .031)
      connect(arm.b, joint, hands[i], .023)
      arm.hinge.position.copy(joint)
      hand.position.copy(hands[i])
      footEnd.copy(feet[i]).z += .115
      connect(foot, feet[i], footEnd, .029)
    })
  }
}
