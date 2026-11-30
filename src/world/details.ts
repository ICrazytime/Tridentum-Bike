import { Color, ConeGeometry, CylinderGeometry, DodecahedronGeometry, Group, InstancedMesh, MeshLambertMaterial, Object3D, Vector3 } from 'three'
import { pointAt, route, routeNear, stations } from './route'
import { random, terrainHeight } from './terrain'

export function createDetails(compact: boolean) {
  const group = new Group()
  const rng = random(9211)
  const colors = new Color()
  const transform = new Object3D()
  const forest = pointAt(stations[2])
  const trees: { position: Vector3; size: number; turn: number; shade: number }[] = []
  const treeCount = compact ? 240 : 490
  const side = new Vector3()
  for (let row = 0; row < 3; row++) {
    for (let i = 0; i < 15; i++) {
      const at = stations[2] + (i - 7) * .0104 + rng() * .005
      const atTrail = pointAt(at)
      side.crossVectors(new Vector3(0, 1, 0), route.getTangentAt(at)).normalize()
      const offset = (3.2 + row * 2.7 + rng() * 1.2) * ((i + row) % 2 ? 1 : -1)
      atTrail.addScaledVector(side, offset)
      if (routeNear(atTrail.x, atTrail.z).distance < 2.65) continue
      atTrail.y = terrainHeight(atTrail.x, atTrail.z) - .18
      trees.push({ position: atTrail, size: 4.3 + rng() * 4.2, turn: rng() * Math.PI, shade: .75 + rng() * .42 })
    }
  }
  for (let tries = 0; tries < treeCount * 6 && trees.length < treeCount; tries++) {
    const dense = tries % 3 !== 0
    const x = (rng() - .5) * (dense ? 53 : 185) + (dense ? forest.x : 3)
    const z = (rng() - .5) * (dense ? 52 : 165) + (dense ? forest.z : 17)
    const near = routeNear(x, z)
    const y = terrainHeight(x, z)
    if (near.distance < 2.4 || y < 1 || y > 50 || (z > 4 && z < 27 && x > -10 && x < 13)) continue
    if (near.at > .44 && near.at < .65 && near.distance < 5.4) continue
    trees.push({ position: new Vector3(x, y - .12, z), size: 1.45 + 5 * rng() ** 1.45, turn: rng() * Math.PI, shade: .75 + rng() * .5 })
  }

  const material = new MeshLambertMaterial({ color: '#fff', flatShading: true })
  const foliage = new InstancedMesh(new ConeGeometry(1, 1, 5), material, trees.length * 3)
  const trunks = new InstancedMesh(new CylinderGeometry(.55, 1, 1, 5), material, trees.length)
  trees.forEach((tree, index) => {
    const { position, size, turn, shade } = tree
    transform.position.copy(position).y += size * .28
    transform.rotation.set(0, turn, 0)
    transform.scale.set(size * .035, size * .62, size * .035)
    transform.updateMatrix()
    trunks.setMatrixAt(index, transform.matrix)
    trunks.setColorAt(index, colors.set('#292929').multiplyScalar(shade))
    for (let layer = 0; layer < 3; layer++) {
      const width = size * (.235 - layer * .054)
      transform.position.copy(position).y += size * (.43 + layer * .185)
      transform.scale.set(width, size * .41, width)
      transform.updateMatrix()
      foliage.setMatrixAt(index * 3 + layer, transform.matrix)
      foliage.setColorAt(index * 3 + layer, colors.set('#313131').multiplyScalar(shade + layer * .12))
    }
  })
  group.add(foliage, trunks)

  const rocks = new InstancedMesh(new DodecahedronGeometry(1), material, compact ? 200 : 410)
  let count = 0
  for (let attempt = 0; attempt < rocks.count * 4 && count < rocks.count; attempt++) {
    const x = (rng() - .5) * 210
    const z = (rng() - .5) * 204 - 12
    if (routeNear(x, z).distance < 3.25) continue
    const y = terrainHeight(x, z)
    const size = .25 + 3 * rng() ** 3
    transform.position.set(x, y - size * .23, z)
    transform.scale.set(size, size * (.48 + rng() * .8), size * (.54 + rng() * 1.1))
    transform.rotation.set(rng(), rng() * 6.28, rng())
    transform.updateMatrix()
    rocks.setMatrixAt(count, transform.matrix)
    rocks.setColorAt(count++, colors.set('#454545').multiplyScalar(.45 + rng() * .55))
  }
  rocks.count = count
  group.add(rocks)
  return group
}
