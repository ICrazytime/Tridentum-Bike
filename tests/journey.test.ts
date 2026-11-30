import assert from 'node:assert/strict'
import { test } from 'node:test'
import { Vector3 } from 'three'
import chapters from '../src/chapters.json' with { type: 'json' }
import { twoBone } from '../src/world/ik.ts'
import { bridgeEnd, bridgeStart, journeyPosition, length, pointAt, stations, tunnelEnd, tunnelStart } from '../src/world/route.ts'

test('scroll positions land precisely on stations in strictly increasing route order', () => {
  assert.equal(stations.length, 8)
  for (const [index, chapter] of chapters.entries()) {
    assert.ok(Math.abs(journeyPosition(chapter.at) - stations[index]) < 1e-7)
  }
  let previous = 0
  for (let i = 1; i <= 1000; i++) {
    const at = journeyPosition(i / 1000)
    assert.ok(at > previous)
    previous = at
  }
  assert.equal(previous, 1)
  assert.ok(bridgeStart < stations[3] && stations[3] < bridgeEnd)
  assert.ok(tunnelStart < stations[4] && stations[4] < tunnelEnd)
})

test('wheelbase sampling extends the trail tangent at the summit and valley', () => {
  const half = .56 / length
  assert.ok(Math.abs(pointAt(-half).distanceTo(pointAt(0)) - .56) < 1e-7)
  assert.ok(Math.abs(pointAt(1 + half).distanceTo(pointAt(1)) - .56) < 1e-7)
  assert.ok(pointAt(0).y > pointAt(1).y)
})

test('two-bone solver holds both lengths and bends toward the requested pole', () => {
  const hip = new Vector3(0, .98, -.2)
  const pedal = new Vector3(.14, .21, .05)
  const joint = twoBone(hip, pedal, new Vector3(.14, 0, 1), .428, .467, new Vector3())
  assert.ok(Math.abs(hip.distanceTo(joint) - .428) < 1e-7)
  assert.ok(Math.abs(pedal.distanceTo(joint) - .467) < 1e-7)
  assert.ok(joint.z > pedal.z)
})

test('terrain has finite elevations near the trail and well beyond its sampling bins', async () => {
  const { terrainHeight } = await import('../src/world/terrain.ts')
  for (let z = -140; z <= 140; z += 5) {
    for (let x = -140; x <= 140; x += 5) assert.ok(Number.isFinite(terrainHeight(x, z)))
  }
})
