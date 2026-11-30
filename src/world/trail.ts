import { BoxGeometry, BufferGeometry, DoubleSide, Float32BufferAttribute, Group, InstancedMesh, Line, LineBasicMaterial, MathUtils, Mesh, MeshBasicMaterial, MeshLambertMaterial, Object3D, Vector3 } from 'three'
import { bridgeEnd, bridgeStart, pointAt, route, samples, stations, tunnelEnd, tunnelStart } from './route'
import { cubeGeometry, iron, pipe, stone } from './meshes'

const up = new Vector3(0, 1, 0)
export function lateralAt(at: number) {
  return new Vector3().crossVectors(up, route.getTangentAt(at)).normalize()
}

export function createTrail() {
  const group = new Group()
  const ground = new MeshLambertMaterial({ color: '#454545', side: DoubleSide })
  const vertices: Vector3[] = []
  const trace: Vector3[] = []
  const borders: Vector3[][] = [[], []]
  for (let index = 0; index < samples.length; index++) {
    const at = index / (samples.length - 1)
    const center = samples[index]
    const side = lateralAt(at)
    vertices.push(center.clone().addScaledVector(side, -1.46), center.clone().addScaledVector(side, 1.46))
    trace.push(center.clone().add(new Vector3(0, .052, 0)))
    borders[0].push(vertices.at(-2)!.clone().add(new Vector3(0, .032, 0)))
    borders[1].push(vertices.at(-1)!.clone().add(new Vector3(0, .032, 0)))
  }
  const indices: number[] = []
  for (let i = 0; i < vertices.length - 2; i += 2) indices.push(i, i + 1, i + 2, i + 1, i + 3, i + 2)
  const geometry = new BufferGeometry().setFromPoints(vertices)
  geometry.setIndex(indices)
  geometry.computeVertexNormals()
  group.add(new Mesh(geometry, ground))
  const edgeMaterial = new LineBasicMaterial({ color: '#8c8c8c', transparent: true, opacity: .64 })
  for (const border of borders) group.add(new Line(new BufferGeometry().setFromPoints(border), edgeMaterial))
  const traceMaterial = new LineBasicMaterial({ color: '#fff', transparent: true, depthWrite: false, opacity: .4 })
  const traceLine = new Line(new BufferGeometry().setFromPoints(trace), traceMaterial)
  group.add(traceLine)
  const overviewMaterial = new LineBasicMaterial({ color: '#ffffff', fog: false, transparent: true, depthTest: false, depthWrite: false, opacity: 0 })
  const overviewTrace = new Line(traceLine.geometry, overviewMaterial)
  overviewTrace.renderOrder = 4
  overviewTrace.visible = false
  group.add(overviewTrace)
  group.add(createBridge(), createTunnel())
  return { group, traceMaterial, overviewTrace, overviewMaterial }
}

function createBridge() {
  const group = new Group()
  const deck = new InstancedMesh(cubeGeometry, iron, 58)
  const transform = new Object3D()
  for (let i = 0; i < deck.count; i++) {
    const at = MathUtils.lerp(bridgeStart, bridgeEnd, i / (deck.count - 1))
    const center = pointAt(at)
    const direction = route.getTangentAt(at)
    transform.position.copy(center).y -= .09
    transform.rotation.set(0, Math.atan2(direction.x, direction.z), 0)
    transform.scale.set(3.15, .17, .30)
    transform.updateMatrix()
    deck.setMatrixAt(i, transform.matrix)
  }
  group.add(deck)
  for (const sign of [-1, 1]) {
    const side = (at: number, y: number) => pointAt(at).addScaledVector(lateralAt(at), sign * 1.64).addScaledVector(up, y)
    const cable: Vector3[] = []
    const beam: Vector3[] = []
    for (let index = 0; index <= 28; index++) {
      const t = index / 28
      const at = MathUtils.lerp(bridgeStart, bridgeEnd, t)
      const sag = .85 + 2.1 * (2 * t - 1) ** 2
      cable.push(side(at, sag))
      beam.push(side(at, -.19))
      if (index % 3 === 0) pipe(group, iron, side(at, -.17), side(at, sag), .035)
    }
    const cables = new LineBasicMaterial({ color: '#b1b1b1' })
    group.add(new Line(new BufferGeometry().setFromPoints(cable), cables), new Line(new BufferGeometry().setFromPoints(beam), cables))
    for (const end of [bridgeStart, bridgeEnd]) pipe(group, iron, side(end, -.95), side(end, 3.12), .145)
  }
  return group
}

function createTunnel() {
  const group = new Group()
  const radial = 13
  const longitudinal = 35
  const inner: number[] = [], outer: number[] = [], rim: number[] = [], indices: number[] = []
  const palette = new MeshLambertMaterial({ color: '#353535', side: DoubleSide, flatShading: true })
  const inside = new MeshLambertMaterial({ color: '#171717', side: DoubleSide, flatShading: true })
  for (let index = 0; index <= longitudinal; index++) {
    const t = index / longitudinal
    const at = MathUtils.lerp(tunnelStart, tunnelEnd, t)
    const center = pointAt(at)
    const side = lateralAt(at)
    for (let step = 0; step <= radial; step++) {
      const angle = Math.PI * step / radial
      const extent = .86 + .16 * Math.sin(angle * 13 + index * 1.13) + Math.sin(Math.PI * t) * 1.65
      const point = center.clone().addScaledVector(side, Math.cos(angle) * 2.45).addScaledVector(up, Math.sin(angle) * 2.78 - .35)
      const outside = center.clone().addScaledVector(side, Math.cos(angle) * (2.8 + extent)).addScaledVector(up, Math.sin(angle) * (2.8 + extent) - .48)
      inner.push(...point)
      outer.push(...outside)
      if (index === 0 || index === longitudinal) rim.push(...point, ...outside)
      if (index < longitudinal && step < radial) {
        const cell = index * (radial + 1) + step
        indices.push(cell, cell + 1, cell + radial + 1, cell + 1, cell + radial + 2, cell + radial + 1)
      }
    }
  }
  for (const [position, material] of [[inner, inside], [outer, palette]] as const) {
    const geometry = new BufferGeometry()
    geometry.setAttribute('position', new Float32BufferAttribute(position, 3))
    geometry.setIndex(indices)
    geometry.computeVertexNormals()
    group.add(new Mesh(geometry, material))
  }
  const caps = new BufferGeometry()
  const capIndex: number[] = []
  for (const offset of [0, (radial + 1) * 2]) {
    for (let step = 0; step < radial * 2; step += 2) {
      capIndex.push(offset + step, offset + step + 2, offset + step + 1, offset + step + 1, offset + step + 2, offset + step + 3)
    }
  }
  caps.setAttribute('position', new Float32BufferAttribute(rim, 3))
  caps.setIndex(capIndex)
  caps.computeVertexNormals()
  group.add(new Mesh(caps, palette))

  const lamps = new InstancedMesh(new BoxGeometry(.095, .075, .22), new MeshBasicMaterial({ color: '#eaeaea' }), 44)
  const lamp = new Object3D()
  for (let index = 0; index < lamps.count; index++) {
    const at = MathUtils.lerp(tunnelStart, tunnelEnd, Math.floor(index / 2) / 21)
    lamp.position.copy(pointAt(at)).addScaledVector(lateralAt(at), (index % 2 ? -1 : 1) * 1.18).y += .13
    const tangent = route.getTangentAt(at)
    lamp.rotation.y = Math.atan2(tangent.x, tangent.z)
    lamp.updateMatrix()
    lamps.setMatrixAt(index, lamp.matrix)
  }
  group.add(lamps)
  return group
}

export function createCheckpoints() {
  const group = new Group()
  const lights = stations.map((at, index) => {
    const post = new Group()
    const inTunnel = index === 4
    post.position.copy(pointAt(at)).addScaledVector(lateralAt(at), inTunnel ? 1.73 : index === 1 ? 2.08 : -2.05)
    const height = inTunnel ? .42 : 1.08
    pipe(post, stone, new Vector3(0, -.35, 0), new Vector3(0, height, 0), .073)
    const material = new MeshBasicMaterial({ color: '#f5f5f5', transparent: true, opacity: .2 })
    const light = new Mesh(cubeGeometry, material)
    light.position.y = height
    light.scale.set(.12, .20, .12)
    post.add(light)
    group.add(post)
    return material
  })
  return { group, lights }
}
