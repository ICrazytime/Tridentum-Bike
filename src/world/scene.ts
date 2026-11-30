import { MathUtils, Mesh, PlaneGeometry, Scene, ShaderMaterial, WebGLRenderer } from 'three'
import { createCamera } from './camera'
import { createDetails } from './details'
import { createLighting } from './lighting'
import { createRide } from './ride'
import { journeyPosition, stations } from './route'
import { createTerrain } from './terrain'
import { createCheckpoints, createTrail } from './trail'

export { stations } from './route'
export { samples } from './route'

export function mountScene(canvas: HTMLCanvasElement, onLoss: () => void) {
  const context = canvas.getContext('webgl2', { alpha: false, antialias: false, powerPreference: 'high-performance' })
  if (!context) return null
  const renderer = new WebGLRenderer({ canvas, context, alpha: false, antialias: false })
  const mobileQuery = matchMedia('(max-width: 700px)')
  const adapterInfo = context.getExtension('WEBGL_debug_renderer_info')
  const adapter = adapterInfo ? String(context.getParameter(adapterInfo.UNMASKED_RENDERER_WEBGL)) : ''
  const software = /swiftshader|llvmpipe|software rasterizer/i.test(adapter)
  const compact = software || mobileQuery.matches || (navigator.hardwareConcurrency || 4) <= 4
  const scene = new Scene()
  const shot = createCamera()
  const terrain = createTerrain(compact ? 2.3 : 1.66)
  const trail = createTrail()
  const checkpoints = createCheckpoints()
  const ride = createRide()
  const setLight = createLighting(scene)
  const shadowMaterial = new ShaderMaterial({
    uniforms: { strength: { value: .55 } },
    vertexShader: 'varying vec2 coord; void main() { coord=uv; gl_Position=projectionMatrix * modelViewMatrix * vec4(position, 1.); }',
    fragmentShader: 'uniform float strength; varying vec2 coord; void main() { float a=1.-smoothstep(.05,.49,length(coord-.5)); gl_FragColor=vec4(0.,0.,0.,a*strength); }',
    transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -1,
  })
  const contact = new Mesh(new PlaneGeometry(1.35, 2.35).rotateX(-Math.PI / 2), shadowMaterial)
  scene.add(terrain.group, trail.group, checkpoints.group, createDetails(compact), contact, ride.group)

  let scale = software && !mobileQuery.matches ? .84 : compact ? 1.05 : 1.45
  const minimumScale = software ? .54 : .64
  let frameCount = 0
  let totalTime = 0
  let disposed = false
  function resize() {
    const width = canvas.clientWidth, height = canvas.clientHeight
    renderer.setPixelRatio(Math.min(devicePixelRatio, scale, Math.sqrt(2_450_000 / Math.max(1, width * height))))
    renderer.setSize(width, height, false)
    shot.camera.aspect = width / Math.max(1, height)
    shot.camera.updateProjectionMatrix()
  }
  const lost = (event: Event) => {
    event.preventDefault()
    onLoss()
  }
  canvas.addEventListener('webglcontextlost', lost)
  resize()

  function render(progress: number, intro: number, reduced: boolean, interval: number) {
    if (disposed) return 0
    const at = journeyPosition(progress)
    ride.update(at)
    shot.update(progress, at, mobileQuery.matches, intro, reduced)
    const bounce = setLight(at)
    bounce.position.copy(ride.group.position).y += 1.6
    contact.position.copy(ride.ground).y += .029
    contact.quaternion.copy(ride.level)
    shadowMaterial.uniforms.strength.value = MathUtils.lerp(.42, .67, .5 + .5 * Math.sin(at * 35))
    checkpoints.lights.forEach((material, index) => {
      material.opacity = .22 + .78 * (1 - MathUtils.smoothstep(Math.abs(at - stations[index]), .002, .048))
    })
    trail.traceMaterial.opacity = MathUtils.lerp(.47, .85, MathUtils.smoothstep(progress, .74, .85))
    trail.overviewMaterial.opacity = .78 * MathUtils.smoothstep(progress, .766, .85) * (1 - MathUtils.smoothstep(progress, .875, .966))
    trail.overviewTrace.visible = trail.overviewMaterial.opacity > 0
    terrain.lineMaterial.opacity = MathUtils.lerp(.62, .91, Math.max(intro * .53, MathUtils.smoothstep(progress, .65, .88)))
    if (interval > 0) {
      totalTime += Math.min(interval, 250)
      frameCount++
      if (frameCount >= 14) {
        const average = totalTime / frameCount
        const ratio = renderer.getPixelRatio()
        if (average > 25 && ratio > minimumScale) {
          scale = Math.max(minimumScale, ratio * (average > 45 ? .76 : .88))
          resize()
        }
        totalTime = frameCount = 0
      }
    }
    renderer.render(scene, shot.camera)
    return ride.ground.y
  }

  function dispose() {
    disposed = true
    canvas.removeEventListener('webglcontextlost', lost)
    const resources = new Set<{ dispose(): void }>()
    scene.traverse(object => {
      if (object instanceof Mesh || ('geometry' in object && 'material' in object)) {
        const mesh = object as Mesh
        resources.add(mesh.geometry)
        for (const material of Array.isArray(mesh.material) ? mesh.material : [mesh.material]) resources.add(material)
      }
      if ('isInstancedMesh' in object && object.isInstancedMesh && 'dispose' in object) resources.add(object as unknown as { dispose(): void })
    })
    resources.forEach(resource => resource.dispose())
    renderer.dispose()
  }
  return { render, resize, dispose }
}
