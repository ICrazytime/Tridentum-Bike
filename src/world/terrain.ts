import { BufferGeometry, Color, Float32BufferAttribute, Group, LineBasicMaterial, LineSegments, MathUtils, Mesh, MeshLambertMaterial, Vector3 } from 'three'
import { bridgeEnd, bridgeStart, routeNear } from './route.ts'

const { lerp, smoothstep } = MathUtils
const peaks = [
  [-8, -29, 72, 30, 31], [22, -35, 80, 23, 25], [47, -44, 59, 21, 26],
  [-34, -22, 53, 25, 24], [-29, 12, 43, 23, 26], [28, 6, 49, 23, 21],
  [12, 37, 22, 28, 26], [58, 4, 34, 23, 28], [-65, 7, 30, 32, 39],
  [-70, -68, 63, 54, 38], [4, -104, 72, 50, 48], [89, -70, 49, 37, 40],
  [106, 37, 39, 32, 49], [-52, 66, 21, 33, 38], [69, 89, 19, 35, 39],
]

export function random(seed: number) {
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) | 0
    return (seed >>> 0) / 4294967296
  }
}

function rawHeight(x: number, z: number) {
  let mass = 0
  for (const [px, pz, height, wx, wz] of peaks) {
    const dx = (x - px) / wx
    const dz = (z - pz) / wz
    const distance = Math.hypot(dx + dz * .25, dz)
    const angle = Math.atan2(dz, dx)
    const ridges = 1 + .19 * Math.cos(angle * 5 + px) + .12 * Math.sin(angle * 9 + pz)
    mass = Math.max(mass, height * Math.exp(-distance * ridges * (1.08 + distance * .36)))
  }
  const texture = Math.sin(x * .19 + z * .069) * Math.sin(z * .22 - x * .042) * 3.3
    + Math.cos(x * .43 + z * .52) * .95 + Math.sin(x * .93 - z * .89) * .46
  const ravine = 31 * Math.exp(-(((x - 1 + (z - 17) * .16) / 7.2) ** 2)) * Math.exp(-(((z - 20) / 24) ** 2))
  return mass + texture - ravine - 6
}

export function terrainHeight(x: number, z: number) {
  const base = rawHeight(x, z)
  const near = routeNear(x, z)
  if (near.distance >= 11) return base
  if (near.at > bridgeStart + .004 && near.at < bridgeEnd - .004) {
    const center = Math.min((near.at - bridgeStart) / .012, (bridgeEnd - near.at) / .012, 1)
    return lerp(base, Math.min(base, near.y - 2 - center * 14), 1 - smoothstep(near.distance, 2, 10))
  }
  const blend = smoothstep(near.distance, 1.4, 11)
  return lerp(near.y - .24 - Math.max(0, near.distance - 1) * .37, base, blend)
}

export function createTerrain(detail: number) {
  const group = new Group()
  const noise = random(436)
  const rows: Vector3[][] = []
  const span = 290
  const counts = Math.round(span / detail)
  for (let z = 0; z <= counts; z++) {
    const row: Vector3[] = []
    for (let x = 0; x <= counts; x++) {
      const xx = (x / counts - .5) * span + (noise() - .5) * detail * .66
      const zz = (z / counts - .5) * span + (noise() - .5) * detail * .66 - 20
      row.push(new Vector3(xx, terrainHeight(xx, zz), zz))
    }
    rows.push(row)
  }

  const positions: number[] = []
  const colors: number[] = []
  const contours: number[] = []
  const contourColors: number[] = []
  const graphite = new Color('#262626')
  const stone = new Color('#454545')
  const color = new Color()
  const lineColor = new Color()
  const pale = new Color('#838383')
  const deep = new Color('#4b4b4b')
  const normal = new Vector3()
  const edge = new Vector3()
  const interval = 1.8

  function face(a: Vector3, b: Vector3, c: Vector3) {
    normal.subVectors(b, a).cross(edge.subVectors(c, a)).normalize()
    const height = (a.y + b.y + c.y) / 3
    color.copy(graphite).lerp(stone, Math.max(0, Math.min(1, height / 83 + noise() * .24 - .08)))
    color.multiplyScalar(.83 + normal.y * .17 + noise() * .19)
    for (const vertex of [a, b, c]) {
      positions.push(vertex.x, vertex.y, vertex.z)
      colors.push(color.r, color.g, color.b)
    }
    const vertices = [a, b, c]
    const min = Math.min(a.y, b.y, c.y)
    const max = Math.max(a.y, b.y, c.y)
    if (max < -7) return
    for (let level = Math.max(-3, Math.ceil(min / interval)); level * interval < max; level++) {
      const y = level * interval
      lineColor.copy(level % 5 === 0 ? pale : deep).multiplyScalar(.6 + normal.y * .36 + Math.max(0, normal.x * .16))
      for (let index = 0; index < 3; index++) {
        const start = vertices[index]
        const end = vertices[(index + 1) % 3]
        if ((start.y <= y) === (end.y <= y)) continue
        const t = (y - start.y) / (end.y - start.y)
        contours.push(lerp(start.x, end.x, t), y + .045, lerp(start.z, end.z, t))
        contourColors.push(lineColor.r, lineColor.g, lineColor.b)
      }
    }
  }
  for (let z = 0; z < counts; z++) {
    for (let x = 0; x < counts; x++) {
      const a = rows[z][x], b = rows[z + 1][x], c = rows[z][x + 1], d = rows[z + 1][x + 1]
      if ((x + z) % 2 === 0) { face(a, b, c); face(b, d, c) }
      else { face(a, b, d); face(a, d, c) }
    }
  }
  const geometry = new BufferGeometry()
  geometry.setAttribute('position', new Float32BufferAttribute(positions, 3))
  geometry.setAttribute('color', new Float32BufferAttribute(colors, 3))
  geometry.computeVertexNormals()
  group.add(new Mesh(geometry, new MeshLambertMaterial({ vertexColors: true })))

  const lines = new BufferGeometry()
  lines.setAttribute('position', new Float32BufferAttribute(contours, 3))
  lines.setAttribute('color', new Float32BufferAttribute(contourColors, 3))
  const lineMaterial = new LineBasicMaterial({ vertexColors: true, transparent: true, opacity: .75 })
  group.add(new LineSegments(lines, lineMaterial))
  return { group, lineMaterial }
}
