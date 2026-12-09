--!strict
-- HELMET_MATH_BEGIN
-- Exact critically damped spring for a target held constant during this frame.
-- Consume elapsed time rather than truncating every frame to 1/30 second.
local function stepCritical(position: number, velocity: number, target: number, omega: number, dt: number): (number, number)
 local offset = position - target
 local coupled = velocity + omega * offset
 local decay = math.exp(-omega * dt)
 return target + (offset + coupled * dt) * decay,
  (velocity - omega * coupled * dt) * decay
end

local function softBob(phase: number): number
 -- Smooth, bounded harmonics instead of the cusp in abs(cos(phase)).
 return (math.cos(phase) + 0.25 * math.cos(2 * phase)) / 1.25
end
-- HELMET_MATH_END
return { stepCritical = stepCritical, softBob = softBob }
