--!strict
-- HELLMET-inspired shoulder camera with immediate side switching and hold-to-lean controls.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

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

local player = Players.LocalPlayer
local character = script.Parent :: Model
local head = character:WaitForChild("Head") :: BasePart
local torso = character:WaitForChild("Torso") :: BasePart
local hrp = character:WaitForChild("HumanoidRootPart") :: BasePart
local humanoid = character:WaitForChild("Humanoid") :: Humanoid
local neck = torso:WaitForChild("Neck") :: Motor6D
local rootJoint = hrp:WaitForChild("RootJoint") :: Motor6D
local camera = Workspace.CurrentCamera :: Camera
local activeSensitivity = HELMET_CAM_CONFIG.Sensitivity.Default
local activeFov = HELMET_CAM_CONFIG.Fov.Default
local running = false
local windowFocused = true
local wasSuspended = false
local savedAutoRotate = humanoid.AutoRotate
local savedCameraType = camera.CameraType
local savedFov = camera.FieldOfView
local savedMouseBehavior = UserInputService.MouseBehavior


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

local currentFov = activeFov
local fovVelocity = 0
local shakeScale = 1
local bobScale = 1
local bobWeight = 0

local HIDDEN_WORLD_PARTS: { [string]: boolean } = {
	["Head"] = true,
	["Right Arm"] = true,
	["Left Arm"] = true,
}

local currentXOffset = HELMET_CAM_CONFIG.Mount.Offset.X

local qDownTime: number? = nil
local eDownTime: number? = nil
local currentLean = 0

local pitch = 0
local bodyYaw = 0

local originalNeckC0 = neck.C0
local originalRootC0 = rootJoint.C0

local stepBobPhase = 0
local lastKickStamp = 0
local camRecoilPitch = 0
local camRecoilRoll = 0

local parts: { BasePart } = {}
local connections: { RBXScriptConnection } = {}

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude
raycastParams.IgnoreWater = true
raycastParams.RespectCanCollide = true

local function readSetting(name: string, fallback: number, minimum: number, maximum: number): number
	local value = player:GetAttribute(name)
	if typeof(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return fallback
	end
	return math.clamp(value, minimum, maximum)
end

local function refreshSettings()
	activeSensitivity = readSetting("CustomSensitivity", HELMET_CAM_CONFIG.Sensitivity.Default, HELMET_CAM_CONFIG.Sensitivity.Min, HELMET_CAM_CONFIG.Sensitivity.Max)
	activeFov = readSetting("CustomFOV", HELMET_CAM_CONFIG.Fov.Default, HELMET_CAM_CONFIG.Fov.Min, HELMET_CAM_CONFIG.Fov.Max)
	shakeScale = readSetting("CameraShakeScale", HELMET_CAM_CONFIG.Accessibility.Default, HELMET_CAM_CONFIG.Accessibility.Min, HELMET_CAM_CONFIG.Accessibility.Max)
	bobScale = readSetting("BobScale", HELMET_CAM_CONFIG.Accessibility.Default, HELMET_CAM_CONFIG.Accessibility.Min, HELMET_CAM_CONFIG.Accessibility.Max)
end

local function resetHeldKeys()
	qDownTime = nil
	eDownTime = nil
end

local function cameraSuspended(): boolean
	return player:GetAttribute("InCutscene") == true
		or player:GetAttribute("SceneCameraTaken") == true
end

local function lookBlocked(): boolean
	return cameraSuspended()
		or not windowFocused
		or player:GetAttribute("UIOverlayOpen") == true
		or UserInputService:GetFocusedTextBox() ~= nil
end

local function isHeadOrHeadAccessory(part: BasePart): boolean
	if part == head or part:GetAttribute("IsHelmetPart") == true then
		return true
	end

	local accessory = part:FindFirstAncestorOfClass("Accessory")
	if accessory then
		for _, child in ipairs(part:GetChildren()) do
			if child:IsA("Weld") or child:IsA("Motor6D") then
				if child.Part0 == head or child.Part1 == head then
					return true
				end
			end
		end

		if accessory.AccessoryType == Enum.AccessoryType.Hat
			or accessory.AccessoryType == Enum.AccessoryType.Hair
			or accessory.AccessoryType == Enum.AccessoryType.Face then
			return true
		end
	end

	return false
end

local function setupParts()
	table.clear(parts)
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	raycastParams.FilterDescendantsInstances = { character, camera }

	table.insert(connections, character.DescendantAdded:Connect(function(d: Instance)
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end))

	table.insert(connections, character.DescendantRemoving:Connect(function(d: Instance)
		if d:IsA("BasePart") then
			local idx = table.find(parts, d)
			if idx then
				table.remove(parts, idx)
			end
		end
	end))
end

local function cleanup()
	local wasRunning = running
	running = false
	resetHeldKeys()
	RunService:UnbindFromRenderStep("HelmetCamOverride")
	character:SetAttribute("HelmetCamActive", nil)
	character:SetAttribute("AimPitch", nil)
	character:SetAttribute("AimYaw", nil)
	character:SetAttribute("CameraShoulderSide", nil)
	character:SetAttribute("BodyLeanAngle", nil)

	for _, conn in ipairs(connections) do
		conn:Disconnect()
	end
	table.clear(connections)

	if wasRunning then
		humanoid.AutoRotate = savedAutoRotate
		if not cameraSuspended() then
			camera.CameraType = savedCameraType
			camera.FieldOfView = savedFov
			UserInputService.MouseBehavior = savedMouseBehavior
		end
	end

	if neck and neck.Parent then
		neck.C0 = originalNeckC0
	end
	if rootJoint and rootJoint.Parent then
		rootJoint.C0 = originalRootC0
	end

	for _, part in ipairs(parts) do
		if part and part.Parent then
			part.LocalTransparencyModifier = 0
		end
	end
end

local function moveTowards(current: number, target: number, maxDelta: number): number
	if current < target then
		return math.min(current + maxDelta, target)
	elseif current > target then
		return math.max(current - maxDelta, target)
	end
	return target
end

local function init()
	cleanup()
	if humanoid.Health <= 0 or not character.Parent then
		return
	end
	camera = Workspace.CurrentCamera :: Camera
	savedAutoRotate = humanoid.AutoRotate
	savedCameraType = camera.CameraType
	savedFov = camera.FieldOfView
	savedMouseBehavior = UserInputService.MouseBehavior
	running = true
	wasSuspended = false
	setupParts()
	refreshSettings()
	currentFov = activeFov
	fovVelocity = 0
	bobWeight = 0
	for _, attribute in ipairs({ "CustomSensitivity", "CustomFOV", "CameraShakeScale", "BobScale" }) do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(refreshSettings))
	end
	for _, attribute in ipairs({ "UIOverlayOpen", "GestureMenuOpen", "InCutscene", "SceneCameraTaken" }) do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(resetHeldKeys))
	end
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(function()
		windowFocused = false
		resetHeldKeys()
	end))
	table.insert(connections, UserInputService.WindowFocused:Connect(function()
		windowFocused = true
	end))
	table.insert(connections, Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		local replacement = Workspace.CurrentCamera
		if replacement then
			camera = replacement
			savedCameraType = camera.CameraType
			savedFov = camera.FieldOfView
			currentFov = savedFov
			fovVelocity = 0
			raycastParams.FilterDescendantsInstances = { character, camera }
		end
	end))

	originalNeckC0 = neck.C0
	originalRootC0 = rootJoint.C0

	local _, initialYaw, _ = hrp.CFrame:ToOrientation()
	bodyYaw = initialYaw
	pitch = 0
	currentXOffset = HELMET_CAM_CONFIG.Mount.Offset.X
	qDownTime = nil
	eDownTime = nil
	currentLean = 0
	stepBobPhase = 0
	lastKickStamp = (character:GetAttribute("WeaponRecoilKick") :: number?) or 0
	camRecoilPitch = 0
	camRecoilRoll = 0

	humanoid.AutoRotate = false
	character:SetAttribute("HelmetCamActive", true)
	character:SetAttribute("CameraShoulderSide", 1)
	character:SetAttribute("BodyLeanAngle", 0)

	table.insert(connections, UserInputService.InputChanged:Connect(function(input: InputObject, gpe: boolean)
		if gpe or not script.Enabled then
			return
		end
		if lookBlocked() then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseMovement then
			local activeSens = activeSensitivity
			pitch = math.clamp(pitch - (input.Delta.Y * activeSens), -HELMET_CAM_CONFIG.Pitch.Down, HELMET_CAM_CONFIG.Pitch.Up)
			bodyYaw -= input.Delta.X * activeSens
		end
	end))

	table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, gpe: boolean)
		if gpe or not script.Enabled then
			return
		end
		if lookBlocked() or player:GetAttribute("GestureMenuOpen") == true then
			return
		end

		if input.KeyCode == Enum.KeyCode.Q then
			currentXOffset = -HELMET_CAM_CONFIG.Mount.Offset.X
			qDownTime = os.clock()
		elseif input.KeyCode == Enum.KeyCode.E then
			currentXOffset = HELMET_CAM_CONFIG.Mount.Offset.X
			eDownTime = os.clock()
		end
	end))

	table.insert(connections, UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Q then
			qDownTime = nil
		elseif input.KeyCode == Enum.KeyCode.E then
			eDownTime = nil
		end
	end))

	RunService:BindToRenderStep("HelmetCamOverride", Enum.RenderPriority.Last.Value, function(dt: number)
		if not running or not script.Enabled or not character.Parent or humanoid.Health <= 0 then
			return
		end

		if cameraSuspended() then
			wasSuspended = true
			resetHeldKeys()
			return
		end
		if wasSuspended then
			-- The scene/server may have turned or teleported the character.
			local _, restoredYaw, _ = hrp.CFrame:ToOrientation()
			bodyYaw = restoredYaw
			currentLean = 0
			camRecoilPitch = 0
			camRecoilRoll = 0
			lastKickStamp = (character:GetAttribute("WeaponRecoilKick") :: number?) or 0
			wasSuspended = false
		end

		if dt ~= dt or dt < 0 or dt == math.huge then
			return
		end
		currentFov, fovVelocity = stepCritical(currentFov, fovVelocity, activeFov, HELMET_CAM_CONFIG.Fov.Omega, dt)
		camera.FieldOfView = currentFov
		camera.CameraType = Enum.CameraType.Scriptable
		if not lookBlocked() then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end

		local now = os.clock()
		local holdingQ = qDownTime ~= nil and (now - (qDownTime :: number)) >= HELMET_CAM_CONFIG.Lean.HoldDelay
		local holdingE = eDownTime ~= nil and (now - (eDownTime :: number)) >= HELMET_CAM_CONFIG.Lean.HoldDelay

		local targetLean = 0
		if lookBlocked() or player:GetAttribute("GestureMenuOpen") == true then
			targetLean = 0
		elseif holdingQ and not holdingE then
			targetLean = -1
		elseif holdingE and not holdingQ then
			targetLean = 1
		end

		local leanRate = if targetLean ~= 0 then HELMET_CAM_CONFIG.Lean.InRate else HELMET_CAM_CONFIG.Lean.OutRate
		currentLean = moveTowards(currentLean, targetLean, dt * leanRate)

		local kickStamp = (character:GetAttribute("WeaponRecoilKick") :: number?) or 0
		if kickStamp > lastKickStamp then
			lastKickStamp = kickStamp
			local isAiming = character:GetAttribute("PointShooting") == true
			local mult = if isAiming then HELMET_CAM_CONFIG.Recoil.AimMultiplier else 1.0
			camRecoilPitch = math.clamp(camRecoilPitch + HELMET_CAM_CONFIG.Recoil.Pitch * mult, 0, HELMET_CAM_CONFIG.Recoil.MaxPitch)
			camRecoilRoll += ((math.random() - 0.5) * 2) * HELMET_CAM_CONFIG.Recoil.Roll * mult
		end

		local recoilDecay = 1 - math.exp(-HELMET_CAM_CONFIG.Recoil.Decay * dt)
		camRecoilPitch += (0 - camRecoilPitch) * recoilDecay
		camRecoilRoll += (0 - camRecoilRoll) * recoilDecay

		local leanAngle = currentLean * HELMET_CAM_CONFIG.Lean.Angle
		local shoulderRatio = if currentXOffset >= 0 then 1 else -1
		character:SetAttribute("CameraShoulderSide", shoulderRatio)
		character:SetAttribute("BodyLeanAngle", leanAngle)

		local horizVel = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		local moving = grounded and horizVel > HELMET_CAM_CONFIG.Bob.MinSpeed
		local targetBobWeight = if moving then 1 else 0
		bobWeight += (targetBobWeight - bobWeight) * (1 - math.exp(-HELMET_CAM_CONFIG.Bob.BlendRate * dt))
		if moving then
			local speedScale = math.clamp(horizVel / HELMET_CAM_CONFIG.Bob.SpeedReference,
				HELMET_CAM_CONFIG.Bob.MinScale, HELMET_CAM_CONFIG.Bob.MaxScale)
			stepBobPhase = (stepBobPhase + dt * HELMET_CAM_CONFIG.Bob.Frequency * speedScale) % (4 * math.pi)
		end
		local bobOffset = Vector3.new(
			math.sin(stepBobPhase * 0.5) * HELMET_CAM_CONFIG.Bob.X,
			softBob(stepBobPhase) * -HELMET_CAM_CONFIG.Bob.Y,
			0
		) * bobWeight * bobScale * shakeScale

		hrp.CFrame = CFrame.new(hrp.Position) * CFrame.Angles(0, bodyYaw, 0)

		local torsoPitch = pitch * HELMET_CAM_CONFIG.Body.TorsoShare
		local neckPitch = pitch * HELMET_CAM_CONFIG.Body.NeckShare
		rootJoint.C0 = originalRootC0 * CFrame.Angles(-torsoPitch, leanAngle, 0)
		neck.C0 = originalNeckC0 * CFrame.Angles(-neckPitch, 0, 0)

		character:SetAttribute("AimPitch", pitch)
		character:SetAttribute("AimYaw", 0)

		local headAnchorPos = hrp.Position + Vector3.new(0, 1.5, 0)
		local headAimFrame = CFrame.new(headAnchorPos) * CFrame.fromOrientation(pitch, bodyYaw, 0)
		local leanOffset = Vector3.new(
			currentLean * HELMET_CAM_CONFIG.Lean.Shift,
			-math.abs(currentLean) * HELMET_CAM_CONFIG.Lean.Drop,
			0
		)
		local localCamOffset = Vector3.new(currentXOffset, HELMET_CAM_CONFIG.Mount.Offset.Y, HELMET_CAM_CONFIG.Mount.Offset.Z)
			+ leanOffset
			+ bobOffset
		local desiredWorldPos = (headAimFrame * CFrame.new(localCamOffset)).Position
		local rayDirection = desiredWorldPos - headAnchorPos
		local finalPos = desiredWorldPos
		if rayDirection.Magnitude > 0.001 then
			-- A volume sweep protects the near plane at door frames, not just one ray.
			local hit = Workspace:Spherecast(headAnchorPos, HELMET_CAM_CONFIG.Collision.Radius, rayDirection, raycastParams)
			if hit then
				local distance = math.max(0, hit.Distance - HELMET_CAM_CONFIG.Collision.Padding)
				finalPos = headAnchorPos + rayDirection.Unit * distance
			end
		end
		local totalPitch = pitch + camRecoilPitch * shakeScale
		local totalRoll = -leanAngle + camRecoilRoll * shakeScale
		local stabilizedRot = CFrame.fromOrientation(totalPitch, bodyYaw, totalRoll)
		camera.CFrame = CFrame.new(finalPos) * stabilizedRot
		camera.Focus = camera.CFrame * CFrame.new(0, 0, -HELMET_CAM_CONFIG.FocusDistance)
		for _, part in ipairs(parts) do
			if part == hrp then
				continue
			end
			if HIDDEN_WORLD_PARTS[part.Name]
				or isHeadOrHeadAccessory(part)
				or part:FindFirstAncestorOfClass("Tool") ~= nil then
				part.LocalTransparencyModifier = 1
			else
				part.LocalTransparencyModifier = 0
			end
		end
	end)
end
script:GetPropertyChangedSignal("Enabled"):Connect(function()
	if script.Enabled then
		init()
	else
		cleanup()
	end
end)
script.Destroying:Connect(cleanup)
character.AncestryChanged:Connect(function(_: Instance, parent: Instance?)
	if not parent then
		cleanup()
	end
end)
humanoid.Died:Connect(function()
	cleanup()
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
end)
if script.Enabled then
	init()
end
