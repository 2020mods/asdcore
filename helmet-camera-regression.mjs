// Tests execute math extracted from the actual tracker, not a copied implementation.
// This is not a Roblox Studio integration test or a static type check.
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
const specifier = process.env.LUAU_WEB_MODULE;
const { LuauState } = await import(specifier ? pathToFileURL(path.resolve(specifier)).href : 'luau-web');
const source = fs.readFileSync('src/camera/client/HelmetCameraController.luau', 'utf8');
const mathSource = fs.readFileSync('src/camera/client/HelmetCameraMath.luau', 'utf8');
const configSource = fs.readFileSync('src/camera/client/HelmetCameraConfig.luau', 'utf8');
const math = `local CameraMath = (function()\n${mathSource}\nend)()\nlocal stepCritical = CameraMath.stepCritical\nlocal softBob = CameraMath.softBob`;
const config = `local HELMET_CAM_CONFIG = (function()\n${configSource}\nend)()`;
const settings = source.slice(source.indexOf('local function readSetting('), source.indexOf('local function resetHeldKeys('));
const state = await LuauState.createAsync();
try {
  const fn = state.loadstring(`
local Controller = (function()
${source}
end)()
assert(type(Controller.Start) == 'function', 'controller must export Start without engine side effects')
local Vector3 = {new = function(x, y, z) return {X=x, Y=y, Z=z} end}
${config}
${math}
local attrs = {}
local player = {}
function player:GetAttribute(k) return attrs[k] end
local activeSensitivity, activeFov, shakeScale, bobScale = 0, 0, 0, 0
${settings}
local function close(a, b) assert(math.abs(a-b) < 1e-9, tostring(a)..' ~= '..tostring(b)) end
local function simulate(frames)
 local x, v = 94, 0
 for _, dt in ipairs(frames) do x, v = stepCritical(x, v, 110, HELMET_CAM_CONFIG.Fov.Omega, dt) end
 return x, v
end
local reference, refVelocity = stepCritical(94, 0, 110, HELMET_CAM_CONFIG.Fov.Omega, 1)
for _, fps in ipairs({30, 60, 144}) do
 local frames = {}
 for i=1,fps do frames[i] = 1/fps end
 local x, v = simulate(frames)
 close(x, reference); close(v, refVelocity)
end
local x, v = simulate({0.005, 0.2, 0.3, 0.045, 0.45})
close(x, reference); close(v, refVelocity)
local unchanged, unchangedV = stepCritical(94, 3, 110, 18, 0)
close(unchanged, 94); close(unchangedV, 3)
local position, velocity = 94, 0
for i=1,600 do
 local nextPosition, nextVelocity = stepCritical(position, velocity, 110, 18, 1/60)
 assert(nextPosition >= position - 1e-10 and nextPosition <= 110 + 1e-10)
 position, velocity = nextPosition, nextVelocity
end
for i=0,1000 do assert(math.abs(softBob(i/100)) <= 1 + 1e-12) end
close(softBob(0), softBob(4*math.pi))
local epsilon = 1e-5
close((softBob(epsilon)-softBob(-epsilon))/(2*epsilon), 0)
refreshSettings()
close(activeSensitivity, 0.0022); close(activeFov, 94); close(shakeScale, 1); close(bobScale, 1)
for _, invalid in ipairs({0/0, math.huge, -math.huge, 'bad'}) do
 attrs.CustomFOV = invalid; attrs.CameraShakeScale = invalid; attrs.BobScale = invalid
 refreshSettings(); close(activeFov, 94); close(shakeScale, 1); close(bobScale, 1)
end
attrs.CustomFOV = 1000; attrs.CameraShakeScale = -4; attrs.BobScale = 9
refreshSettings(); close(activeFov, 120); close(shakeScale, 0); close(bobScale, 1.5)
attrs.CustomFOV = -10; attrs.CustomSensitivity = 10
refreshSettings(); close(activeFov, 40); close(activeSensitivity, 0.02)
return 'PASS: helmet spring 30/60/144 FPS, irregular dt/hitch, no overshoot, smooth bounded bob, settings validation'
`, 'helmet-camera-math', true);
  console.log(await fn());
} finally {
  state.destroy();
}
