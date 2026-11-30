import { AmbientLight, Color, DirectionalLight, FogExp2, PointLight, Scene } from 'three'
import { tunnelEnd, tunnelStart } from './route'
import { MathUtils } from 'three'

export function createLighting(scene: Scene) {
  scene.background = new Color('#101010')
  const fog = new FogExp2('#101010', .0082)
  scene.fog = fog
  const ambient = new AmbientLight('#fff', .49)
  const rim = new DirectionalLight('#fff', 2.4)
  rim.position.set(-65, 92, -53)
  const fill = new DirectionalLight('#fff', .7)
  fill.position.set(39, 26, 70)
  const bounce = new PointLight('#fff', 0, 6, 2)
  scene.add(ambient, rim, fill, bounce)
  return (at: number) => {
    const enclosed = MathUtils.smoothstep(at, tunnelStart - .008, tunnelStart + .019) * (1 - MathUtils.smoothstep(at, tunnelEnd - .017, tunnelEnd + .004))
    ambient.intensity = MathUtils.lerp(.62, .14, enclosed)
    rim.intensity = MathUtils.lerp(3.0, .16, enclosed)
    fill.intensity = MathUtils.lerp(.94, .13, enclosed)
    bounce.intensity = enclosed * 7
    fog.density = MathUtils.lerp(.0058, .017, enclosed) + Math.sin(at * Math.PI * 2) * .0009
    return bounce
  }
}
