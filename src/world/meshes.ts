import { BoxGeometry, CylinderGeometry, Group, Material, Mesh, MeshLambertMaterial, Vector3 } from 'three'

export const pipeGeometry = new CylinderGeometry(1, 1, 1, 8)
export const cubeGeometry = new BoxGeometry(1, 1, 1)
const axis = new Vector3(0, 1, 0)
const direction = new Vector3()

export const stone = new MeshLambertMaterial({ color: '#262626' })
export const iron = new MeshLambertMaterial({ color: '#454545' })
export const dark = new MeshLambertMaterial({ color: '#171717' })
export const silver = new MeshLambertMaterial({ color: '#c5c5c5' })
export const white = new MeshLambertMaterial({ color: '#f5f5f5' })

export function connect(mesh: Mesh, a: Vector3, b: Vector3, radius: number) {
  direction.subVectors(b, a)
  const length = direction.length()
  mesh.position.copy(a).addScaledVector(direction, .5)
  mesh.scale.set(radius, length, radius)
  if (length > 0) mesh.quaternion.setFromUnitVectors(axis, direction.multiplyScalar(1 / length))
}

export function pipe(group: Group, material: Material, a?: Vector3, b?: Vector3, radius = .03) {
  const mesh = new Mesh(pipeGeometry, material)
  if (a && b) connect(mesh, a, b, radius)
  group.add(mesh)
  return mesh
}
