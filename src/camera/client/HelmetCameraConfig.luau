--!strict
-- HELMET_CONFIG_BEGIN
-- Compatibility defaults retain the existing R6 camera composition.
local HELMET_CAM_CONFIG = {
 Sensitivity = { Default = 0.0022, Min = 0.0001, Max = 0.02 },
 Fov = { Default = 94, Min = 40, Max = 120, Omega = 18 },
 Pitch = { Up = math.rad(72), Down = math.rad(82) },
 Body = { TorsoShare = 0.25, NeckShare = 0.75 },
 Mount = { Offset = Vector3.new(1.28, 0.48, -0.12) },
 Lean = { HoldDelay = 0.14, Angle = math.rad(18), Shift = 0.45, Drop = 0.06, InRate = 2.6, OutRate = 6.0 },
 Collision = { Radius = 0.18, Padding = 0.03 },
 Bob = { Frequency = 9.5, Y = 0.024, X = 0.014, SpeedReference = 10.5,
  MinSpeed = 0.6, MinScale = 0.45, MaxScale = 1.55, BlendRate = 12 },
 Recoil = { Pitch = math.rad(2.4), Roll = math.rad(1.4), MaxPitch = math.rad(9),
  AimMultiplier = 0.65, Decay = 18 },
 Accessibility = { Default = 1, Min = 0, Max = 1.5 },
 FocusDistance = 12,
}
-- HELMET_CONFIG_END
return HELMET_CAM_CONFIG
