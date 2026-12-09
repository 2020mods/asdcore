--!strict
-- Adapted from 2020mods/godlike/src/shared/diagnostics/PlaceDump.luau.
-- ASDC adaptation: Output diagnostics, R6 state; no GoldSrc assumptions or source export.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LogService = game:GetService("LogService")
local StarterPlayer = game:GetService("StarterPlayer")

local PlaceDump = {}

-- How much of the tree to walk before summarising.
local MAX_TREE_NODES = 2000
local MAX_LOG_LINES = 120
local MAX_ATTR_ITEMS = 14
local CHUNK_LINES = 4

local function round(value: number?, places: number?): string
	if value == nil then
		return "nil"
	end
	local p = places or 2
	local mult = 10 ^ p
	local rounded = math.floor(value * mult + 0.5) / mult
	if rounded == math.floor(rounded) then
		return string.format("%d", rounded)
	end
	return string.format("%." .. tostring(p) .. "f", rounded)
end

local function vec3(v: Vector3): string
	return string.format("(%s, %s, %s)", round(v.X), round(v.Y), round(v.Z))
end

function PlaceDump.value(v: any): string
	local t = typeof(v)
	if t == "nil" then
		return "nil"
	elseif t == "boolean" then
		return if v then "true" else "false"
	elseif t == "number" then
		return round(v, 4)
	elseif t == "string" then
		return string.format("%q", v)
	elseif t == "Vector3" then
		return vec3(v)
	elseif t == "Vector2" then
		return string.format("(%s, %s)", round(v.X), round(v.Y))
	elseif t == "CFrame" then
		return string.format("pos%s", vec3(v.Position))
	elseif t == "Color3" then
		return string.format("rgb(%d, %d, %d)", v.R * 255, v.G * 255, v.B * 255)
	elseif t == "BrickColor" then
		return tostring(v)
	elseif t == "EnumItem" then
		return tostring(v)
	elseif t == "Instance" then
		if v.Parent then
			return "Instance(" .. v:GetFullName() .. ")"
		end
		return "Instance(" .. v.Name .. ", unparented)"
	elseif t == "table" then
		local parts = {}
		local count = 0
		for k, item in v do
			count += 1
			if count > 6 then
				parts[#parts + 1] = "..."
				break
			end
			parts[#parts + 1] = string.format("%s=%s", tostring(k), PlaceDump.value(item))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return "<" .. t .. ">"
end

local function attributeClause(instance: Instance): string
	local attrs = instance:GetAttributes()
	local names = {}
	for name in attrs do
		names[#names + 1] = name
	end
	if #names == 0 then
		return ""
	end
	table.sort(names)
	local parts = {}
	for i = 1, math.min(#names, MAX_ATTR_ITEMS) do
		parts[#parts + 1] = string.format("%s=%s", names[i], PlaceDump.value(attrs[names[i]]))
	end
	if #names > MAX_ATTR_ITEMS then
		parts[#parts + 1] = string.format("+%d more", #names - MAX_ATTR_ITEMS)
	end
	return " [attrs: " .. table.concat(parts, " ") .. "]"
end

local function partClause(part: BasePart): string
	-- Every property is read through a default, because a rig in a half-built
	-- state can genuinely lack them (a part still being configured has no
	-- Transparency yet) and a dump that dies on one weird part loses the rest
	-- of the page.
	local bits = {
		string.format("size=%s", vec3(part.Size)),
		string.format("pos=%s", vec3(part.Position)),
	}
	bits[#bits + 1] = string.format("anchored=%s", if part.Anchored then "Y" else "n")
	bits[#bits + 1] = string.format("collide=%s", if part.CanCollide then "Y" else "n")
	bits[#bits + 1] = string.format("query=%s", if part.CanQuery then "Y" else "n")
	local alpha = tonumber(part.Transparency)
	if alpha and alpha > 0 then
		bits[#bits + 1] = string.format("alpha=%s", round(alpha))
	end
	local ok, _, ry = pcall(function()
		return part.CFrame:ToOrientation()
	end)
	if ok and ry and math.abs(ry) > 1e-4 then
		bits[#bits + 1] = string.format("yaw=%s deg", round(math.deg(ry), 1))
	end
	return table.concat(bits, " ")
end

local function isIdentityOriented(part: BasePart): boolean
	local r = part.CFrame.Rotation
	return math.abs(r.UpVector.Y - 1) < 1e-4
end

local function nodeLine(instance: Instance, depth: number): string
	local indent = string.rep("  ", math.min(depth, 20))
	local line = string.format("%s%s : %s", indent, instance.Name, instance.ClassName)
	if instance:IsA("BasePart") then
		line ..= "  " .. partClause(instance)
	end
	line ..= attributeClause(instance)
	return line
end

local function walkTree(
	root: Instance,
	depth: number,
	out: { string },
	stats: { [string]: number },
	state: { nodes: number }
): ()
	if state.nodes >= MAX_TREE_NODES then
		return
	end
	state.nodes += 1
 if state.nodes % 100 == 0 then task.wait() end
	stats[root.ClassName] = (stats[root.ClassName] or 0) + 1
	local ok, line = pcall(nodeLine, root, depth)
 out[#out + 1] = if ok then line else "[node unavailable] " .. tostring(line)

	local children = root:GetChildren()
	if #children == 0 then
		return
	end
	table.sort(children, function(a, b)
		return a.Name < b.Name
	end)
	for _, child in children do
		if state.nodes >= MAX_TREE_NODES then
			out[#out + 1] = string.rep("  ", depth + 1)
				.. "... tree truncated at "
				.. tostring(MAX_TREE_NODES)
				.. " nodes"
			return
		end
		walkTree(child, depth + 1, out, stats, state)
	end
end

local function headerSection(context: any): { string }
	local lines = {}
	local function add(label: string, value: any)
		lines[#lines + 1] = string.format("  %-22s %s", label, tostring(value))
	end

	add("generated", os.date("%Y-%m-%d %H:%M:%S"))
	add("elapsed since load", string.format("%s s", round(os.clock(), 2)))
	add("run context", if RunService:IsServer() then "SERVER" else "CLIENT")
	add("isStudio", tostring(RunService:IsStudio()))
	if RunService:IsClient() then
		add("local player", tostring(Players.LocalPlayer and Players.LocalPlayer.Name))
	end
	add(
		"place",
		string.format("Id=%d Name=%q", game.PlaceId, pcall(function()
			return game.Name
		end) and game.Name or "?")
	)
	pcall(function()
		add("jobId", game.JobId ~= "" and game.JobId or "(studio)")
	end)
	pcall(function()
		add("creator", tostring(game.CreatorId))
	end)
	if context and context.Extra then
		for label, value in context.Extra do
			add(tostring(label), value)
		end
	end
	return lines
end

local function environmentSection(): { string }
	local lines = {}
	local function add(label: string, value: any)
		lines[#lines + 1] = string.format("  %-26s %s", label, tostring(value))
	end

		local function safe(label: string, read: () -> any)
		local ok, value = pcall(read)
		add(label, if ok then tostring(value) else "(restricted)")
	end

	safe("Workspace.Gravity", function()
		return workspace.Gravity
	end)
	local stepOk, stepping = pcall(function()
		return (workspace :: any).PhysicsSteppingMethod
	end)
	add(
		"PhysicsSteppingMethod",
		if stepOk then tostring(stepping) else "not available in this build"
	)
	safe("StreamingEnabled", function()
		return workspace.StreamingEnabled
	end)
	safe("FallenPartsDestroyHeight", function()
		return workspace.FallenPartsDestroyHeight
	end)
	safe("workspace descendants", function()
		return #workspace:GetDescendants()
	end)
	safe("ReplicatedStorage descendants", function()
		return #game:GetService("ReplicatedStorage"):GetDescendants()
	end)
	safe("Lighting.Technology", function()
		return game:GetService("Lighting").Technology
	end)
	safe("SoundService.RespectFilteringEnabled", function()
		return game:GetService("SoundService").RespectFilteringEnabled
	end)
	return lines
end

local function treeSection(name: string, root: Instance?): { string }
	if not root then
		return { "  (missing)" }
	end
	local lines = {}
	local stats: { [string]: number } = {}
	local state = { nodes = 0 }
	walkTree(root, 0, lines, stats, state)

	local classNames = {}
	for className in stats do
		classNames[#classNames + 1] = className
	end
	table.sort(classNames, function(a, b)
		return stats[a] > stats[b]
	end)
	local summary = {}
	for _, className in classNames do
		summary[#summary + 1] = string.format("%s x%d", className, stats[className])
	end
	table.insert(lines, 1, string.format("  [%s] %s", name, table.concat(summary, ", ")))
	return lines
end

local function playersSection(): { string }
	local lines = {}
	for _, player in Players:GetPlayers() do
		lines[#lines + 1] = string.format("  %s (userId %d)", player.Name, player.UserId)
		local character = player.Character
		if not character then
			lines[#lines + 1] = "    no character"
			continue
		end
		lines[#lines + 1] = string.format(
			"    character %s, parent %s, parts %d",
			character.Name,
			character.Parent and character.Parent:GetFullName() or "nil",
			#character:GetDescendants()
		)
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			lines[#lines + 1] = "    HumanoidRootPart " .. partClause(root)
			lines[#lines + 1] = "    root attrs" .. attributeClause(root)
			local body = root.Position.Y
			lines[#lines + 1] = string.format(
				"    body centre Y=%s, soles Y=%s, top Y=%s",
				round(body),
				round(body - root.Size.Y * 0.5),
				round(body + root.Size.Y * 0.5)
			)
		else
			lines[#lines + 1] = "    NO HumanoidRootPart"
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			-- GetState is the one Humanoid member that can be absent: it exists
			-- on a live Humanoid only, and a dump taken during a respawn can see
			-- the class before the state machine exists.
			local stateOk, humanoidState = pcall(function()
				return humanoid:GetState()
			end)
			lines[#lines + 1] = string.format(
				"    Humanoid: state=%s walkSpeed=%s jumpPower=%s jumpHeight=%s eval=%s platformStand=%s health=%s",
				if stateOk then tostring(humanoidState) else "(unavailable)",
				round(humanoid.WalkSpeed),
				round(humanoid.JumpPower),
				round(humanoid.JumpHeight),
				tostring(humanoid.EvaluateStateMachine),
				tostring(humanoid.PlatformStand),
				round(humanoid.Health, 1)
			)
		else
			lines[#lines + 1] = "    NO Humanoid"
		end

		local counts: { [string]: number } = {}
		local colliding = 0
		for _, d in character:GetDescendants() do
			counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
			if d:IsA("BasePart") and d.CanCollide then
				colliding += 1
			end
		end
		local classNames = {}
		for className in counts do
			classNames[#classNames + 1] = className
		end
		table.sort(classNames)
		local summary = {}
		for _, className in classNames do
			summary[#summary + 1] = string.format("%s x%d", className, counts[className])
		end
		lines[#lines + 1] = "    contents: " .. table.concat(summary, ", ")
		lines[#lines + 1] = string.format("    colliding parts: %d", colliding)
	end
	if #lines == 0 then
		lines[1] = "  (no players)"
	end
	return lines
end

local function cameraSection(): { string }
	local lines = {}
	local camera = workspace.CurrentCamera
	if not camera then
		return { "  NO CurrentCamera" }
	end
	local function add(label: string, value: any)
		lines[#lines + 1] = string.format("  %-20s %s", label, tostring(value))
	end
	add("CameraType", camera.CameraType)
	add("FieldOfView", camera.FieldOfView)
	add("position", vec3(camera.CFrame.Position))
	add("lookVector", vec3(camera.CFrame.LookVector))
	local pitch = math.asin(math.clamp(camera.CFrame.LookVector.Y, -1, 1))
	add("pitch (derived)", string.format("%s deg", round(math.deg(pitch), 1)))
	add("subject", camera.CameraSubject and camera.CameraSubject:GetFullName() or "nil")
	pcall(function()
		add("ViewportSize", vec3(Vector3.new(camera.ViewportSize.X, camera.ViewportSize.Y, 0)))
	end)
	pcall(function()
		add("screenGui count", #game:GetService("CoreGui"):GetChildren())
	end)
	if Players.LocalPlayer then
		local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if gui then
			add("PlayerGui children", #gui:GetChildren())
		end
	end
	add("MouseBehavior", tostring(UserInputService.MouseBehavior))
	add("MouseIconEnabled", tostring(UserInputService.MouseIconEnabled))
	return lines
end

local function screenSection(): { string }
	local lines = {}
	local player = Players.LocalPlayer
	if not player then
		return { "  (no local player)" }
	end
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return { "  (no PlayerGui)" }
	end
	for _, child in gui:GetChildren() do
		if child:IsA("ScreenGui") then
			local enabled = child.Enabled
			lines[#lines + 1] = string.format(
				"  %s : ScreenGui enabled=%s children=%d%s",
				child.Name,
				tostring(enabled),
				#child:GetChildren(),
				attributeClause(child)
			)
			local shown = 0
			for _, d in child:GetDescendants() do
				if d:IsA("GuiObject") and d.Visible then
					shown += 1
					if shown <= 12 then
						lines[#lines + 1] = string.format("      %s : %s", d.Name, d.ClassName)
					end
				end
			end
			if shown > 12 then
				lines[#lines + 1] = string.format("      +%d more visible objects", shown - 12)
			end
		end
	end
	if #lines == 0 then
		lines[1] = "  (no ScreenGui in PlayerGui)"
	end
	return lines
end

local function scriptsSection(): { string }
		local lines = {}
	local root = game
	local counted = 0
 local visited = 0
	local function visit(instance: Instance, depth: number)
		if depth > 12 or counted >= 200 or visited >= 10000 then
			return
		end
		visited += 1
  if visited % 100 == 0 then task.wait() end
		if
			instance:IsA("Script")
			or instance:IsA("LocalScript")
			or instance:IsA("ModuleScript")
		then
			counted += 1
			local flags = {}
			if instance:IsA("BaseScript") then
				flags[#flags + 1] = if instance.Disabled then "DISABLED" else "enabled"
				if instance.RunContext ~= Enum.RunContext.Legacy then
					flags[#flags + 1] = tostring(instance.RunContext)
				end
			end
			if instance:IsA("ModuleScript") then
				flags[#flags + 1] = "module"
			end
			lines[#lines + 1] = string.format(
				"  %s : %s [%s]",
				instance:GetFullName(),
				instance.ClassName,
				table.concat(flags, ", ")
			)
		end
		for _, child in instance:GetChildren() do
			visit(child, depth + 1)
		end
	end
	visit(workspace, 0)
	visit(game:GetService("ReplicatedStorage"), 0)
	visit(game:GetService("ServerScriptService"), 0)
	visit(game:GetService("ServerStorage"), 0)
	visit(StarterPlayer, 0)
	visit(game:GetService("StarterGui"), 0)
 table.insert(lines, "  [coverage] script index: up to 200 scripts / 10000 nodes / depth 12; may be partial")
	table.sort(lines)
	if #lines == 0 then
		lines[1] = "  (no scripts visible from here)"
	end
	return lines
end

local function actionsSection(_context: any): { string }
 return { "  ASDC does not currently record an action-history ring; no history is inferred" }
end

local function inputSection(_context: any): { string }
 if not RunService:IsClient() then return { "  (input is client-only)" } end
 local pressed = {}
 for _, input in UserInputService:GetKeysPressed() do
  table.insert(pressed, input.KeyCode.Name)
 end
 table.sort(pressed)
 return {
  "  keys down: " .. table.concat(pressed, ", "),
  "  MouseBehavior: " .. tostring(UserInputService.MouseBehavior),
  "  TextBox focused: " .. tostring(UserInputService:GetFocusedTextBox() ~= nil),
 }
end

local function movementSection(context: any): { string }
 local player = Players.LocalPlayer
 local character = (context and context.Character) or (player and player.Character)
 if not character then return { "  (no character in this context)" } end
 local lines = { "  scope: R6; jumping disabled; crouch/vault not implemented" }
 local humanoid = character:FindFirstChildOfClass("Humanoid")
 local root = character:FindFirstChild("HumanoidRootPart")
 if humanoid then
  for _, name in { "RigType", "Health", "WalkSpeed", "AutoRotate", "FloorMaterial", "MoveDirection", "JumpPower" } do
   local ok, value = pcall(function() return (humanoid :: any)[name] end)
   table.insert(lines, "  " .. name .. " = " .. (if ok then PlaceDump.value(value) else "unavailable"))
  end
 end
 if root and root:IsA("BasePart") then
  table.insert(lines, "  root velocity = " .. PlaceDump.value(root.AssemblyLinearVelocity))
 end
 for _, name in { "MovementState", "IsSprinting", "PointShooting", "HelmetCamActive", "AimPitch", "AimYaw", "CameraShoulderSide", "BodyLeanAngle" } do
  table.insert(lines, "  character." .. name .. " = " .. PlaceDump.value(character:GetAttribute(name)))
 end
 if player then
  for _, name in { "CanMove", "InCutscene", "SceneCameraTaken", "UIOverlayOpen", "CustomFOV", "CustomSensitivity", "CameraShakeScale", "BobScale" } do
   table.insert(lines, "  player." .. name .. " = " .. PlaceDump.value(player:GetAttribute(name)))
  end
 end
 return lines
end

local function logSection(): { string }
	local lines = {}
	local ok, history = pcall(function()
		return LogService:GetLogHistory()
	end)
	if not ok or not history then
		return { "  (log history unavailable from this context)" }
	end
	local start = math.max(1, #history - MAX_LOG_LINES + 1)
	for i = start, #history do
		local entry = history[i]
		local level = "INFO"
		if entry.messageType == Enum.MessageType.MessageError then
			level = "ERROR"
		elseif entry.messageType == Enum.MessageType.MessageWarning then
			level = "WARN"
		end
		lines[#lines + 1] = string.format("  [%s] %s", level, entry.message)
	end
	if #lines == 0 then
		lines[1] = "  (empty)"
	end
	return lines
end

local function attributeIndexSection(): { string }
	local lines = {}
	local found = 0
 local visited = 0
	local function visit(instance: Instance, depth: number)
		if depth > 12 or found >= 120 or visited >= 10000 then
			return
		end
		visited += 1
  if visited % 100 == 0 then task.wait() end
		local attrs = instance:GetAttributes()
		local names = {}
		for name in attrs do
			names[#names + 1] = name
		end
		if #names > 0 then
			found += 1
			table.sort(names)
			local parts = {}
			for _, name in names do
				parts[#parts + 1] = string.format("%s=%s", name, PlaceDump.value(attrs[name]))
			end
			lines[#lines + 1] =
				string.format("  %s :: %s", instance:GetFullName(), table.concat(parts, " "))
		end
		for _, child in instance:GetChildren() do
			visit(child, depth + 1)
		end
	end
	visit(workspace, 0)
	visit(game:GetService("ReplicatedStorage"), 0)
 table.insert(lines, "  [coverage] attribute index: up to 120 attributed objects / 10000 nodes / depth 12; may be partial")
	table.sort(lines)
	if #lines == 0 then
		lines[1] = "  (no attributes anywhere)"
	end
	return lines
end

-- Read-only diagnostics: never repair gameplay state or load arbitrary modules/assets.
local function selfCheckSection(context: any): { string }
 local lines = {}
 local function check(label: string, test: () -> (string, string))
  local ok, status, detail = pcall(test)
  table.insert(lines, string.format("  [%s] %s: %s", if ok then status else "UNAVAILABLE", label, tostring(if ok then detail else status)))
 end
 local function path(root: Instance, names: {string}): Instance?
  local current: Instance? = root
  for _, name in ipairs(names) do current = if current then current:FindFirstChild(name) else nil end
  return current
 end
 for _, name in { "CameraManager", "HelmetCameraController", "HelmetCameraConfig", "HelmetCameraMath", "PlaceDump", "MovementSystem", "GameplayController", "HUDManager", "SceneManager" } do
  check("Modules.Client." .. name, function()
   local object = path(game, {"ReplicatedStorage", "Modules", "Client", name})
   return if object and object:IsA("ModuleScript") then "PASS" else "FAIL", "ModuleScript required; present=" .. tostring(object ~= nil)
  end)
 end
 for _, names in { {"ReplicatedStorage", "Modules", "Shared", "Config"}, {"ReplicatedStorage", "Events", "InteractEvent"}, {"ReplicatedStorage", "ViewModel"} } do
  check(table.concat(names, "."), function()
   local object = path(game, names)
   local expected = if names[#names] == "Config" then "ModuleScript" elseif names[#names] == "InteractEvent" then "RemoteEvent" else "Model"
   return if object and object:IsA(expected) then "PASS" else "FAIL", "expected " .. expected
  end)
 end
 local player = Players.LocalPlayer
 local character = (context and context.Character) or (player and player.Character)
 check("R6 character", function()
  if not character then return "PENDING", "no character supplied" end
  local humanoid = character:FindFirstChildOfClass("Humanoid")
  return if humanoid and humanoid.RigType == Enum.HumanoidRigType.R6 then "PASS" else "FAIL", "R6 required"
 end)
 check("jump disabled", function()
  local humanoid = character and character:FindFirstChildOfClass("Humanoid")
  if not humanoid then return "PENDING", "no Humanoid" end
  local disabled = if humanoid.UseJumpPower then humanoid.JumpPower == 0 else humanoid.JumpHeight == 0
  return if disabled then "PASS" else "FAIL", "active jump strength must be zero"
 end)
 check("camera ownership", function()
  if not character or not player then return "PENDING", "client character unavailable" end
  if player:GetAttribute("InCutscene") or player:GetAttribute("SceneCameraTaken") then return "INFO", "scene owns camera" end
  local camera = workspace.CurrentCamera
  local active = character:GetAttribute("HelmetCamActive") == true
  return if not active then "PENDING" elseif camera and camera.CameraType == Enum.CameraType.Scriptable then "PASS" else "FAIL", "helmet active=" .. tostring(active)
 end)
 check("duplicate helmet trackers", function()
  if not character then return "PENDING", "no character" end
  local count = 0
  for _, object in character:GetDescendants() do
   if object:IsA("LocalScript") and object.Name == "HelmetCamTracker" and object.Enabled then count += 1 end
  end
  return if count > 1 then "FAIL" elseif count == 1 then "PASS" else "PENDING", tostring(count) .. " enabled trackers"
 end)
 table.insert(lines, "  [INFO] PASS means an observed structural invariant, not verified visual behavior or asset permissions")
 table.insert(lines, "  [INFO] Client reports exclude server-only/unreplicated content; CoreScript errors do not establish ASDC as the cause")
 return lines
end

local function assetSection(): {string}
 local lines = { "  Format checks only: no asset download or permission/type validation is performed" }
 local count = 0
 local visited = 0
 local function visit(object: Instance, depth: number)
  if visited >= 10000 or depth > 40 then return end
  visited += 1
  if visited % 100 == 0 then task.wait() end
  for _, property in {"AnimationId", "SoundId", "Image", "TextureID", "MeshId"} do
   local ok, value = pcall(function() return (object :: any)[property] end)
   if ok and typeof(value) == "string" and value ~= "" then
    if count >= 500 then return end
    count += 1
    local status = if value == "rbxassetid://0" then "FAIL_ZERO_ID" else "UNCHECKED"
    table.insert(lines, string.format("  [%s] %s.%s = %s", status, object:GetFullName(), property, string.sub(value, 1, 300)))
   end
  end
  for _, child in object:GetChildren() do
   if visited >= 10000 or count >= 500 then break end
   visit(child, depth + 1)
  end
 end
 visit(game, 0)
 table.insert(lines, string.format("  scanned %d nodes; %d asset fields; limits: 10000 nodes / 500 fields / depth 40; coverage may be partial", visited, count))
 return lines
end

function PlaceDump.collectEnvironmentForTest(): { string }
	return environmentSection()
end

function PlaceDump.collect(context: any): { { title: string, lines: { string } } }
	local sections = {}
 local started = os.clock()
 local failures = 0
	local function section(title: string, produce: () -> { string })
		task.wait()
  local ok, result = pcall(produce)
		if ok and type(result) == "table" then
			sections[#sections + 1] = { title = title, lines = result }
		else
   failures += 1
			sections[#sections + 1] = {
				title = title,
				lines = { "  [section failed] " .. tostring(result) },
			}
		end
	end

	section("HEADER", function()
		return headerSection(context)
	end)
	section("SELF_CHECK", function() return selfCheckSection(context) end)
 section("ASSETS", assetSection)
	section("ENVIRONMENT", environmentSection)
	section("WORKSPACE", function()
		return treeSection("Workspace", workspace)
	end)
	section("REPLICATEDSTORAGE", function()
		return treeSection("ReplicatedStorage", game:GetService("ReplicatedStorage"))
	end)
	section("STARTERPLAYER", function()
		return treeSection("StarterPlayer", StarterPlayer)
	end)
	for _, serviceName in { "ServerScriptService", "ServerStorage", "StarterGui", "StarterPack" } do
  section(string.upper(serviceName), function()
   return treeSection(serviceName, game:GetService(serviceName))
  end)
 end
	section("PLAYERS", playersSection)
	section("CAMERA", cameraSection)
	section("SCREEN", screenSection)
	section("MOVEMENT", function()
		return movementSection(context)
	end)
	section("ACTIONS", function()
		return actionsSection(context)
	end)
	section("INPUT", function()
		return inputSection(context)
	end)
	section("SCRIPTS", scriptsSection)
	section("ATTRIBUTES", attributeIndexSection)
	section("LOG", logSection)
 table.insert(sections, {title = "SUMMARY", lines = {
  string.format("  %d sections; %d failed sections; %.3f seconds elapsed", #sections, failures, os.clock() - started),
  "  Structural self-check FAIL/PENDING/UNAVAILABLE entries must be reviewed independently of section failures",
  "  Bounded snapshot; no source export, automatic repairs, asset validation or guarantee of completeness",
 }})
	return sections
end

function PlaceDump.emit(sections: { { title: string, lines: { string } } }, prefix: string?): ()
	local tag = prefix or "[ASDC dump]"
	for _, entry in sections do
		local header = string.format("%s === %s (%d lines) ===", tag, entry.title, #entry.lines)
		print(header)
  task.wait()
		local buffer = {}
		for _, line in entry.lines do
			buffer[#buffer + 1] = string.sub(line, 1, 2000) .. (if #line > 2000 then " [line truncated]" else "")
			if #buffer >= CHUNK_LINES then
				print(table.concat(buffer, "\n"))
    task.wait()
				buffer = {}
			end
		end
		if #buffer > 0 then
			print(table.concat(buffer, "\n"))
		end
	end
end

function PlaceDump.run(context: any, prefix: string?): ()
	local ok, sections = pcall(function()
		return PlaceDump.collect(context)
	end)
	if not ok then
		warn("[ASDC dump] collection failed: " .. tostring(sections))
		return
	end
	-- Emission is guarded too. A line that is somehow not a string, or a
	-- console that refuses a chunk, must not take the caller down with it:
	-- run() is called from a key handler and from the bootstrap, where a throw
	-- becomes a broken frame or a dead script.
	local emittedOk, emitError = pcall(function()
		PlaceDump.emit(sections :: any, prefix)
	end)
	if not emittedOk then
		warn("[ASDC dump] emission failed: " .. tostring(emitError))
	end
end

return PlaceDump
