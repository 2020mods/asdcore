--!strict
-- Studio-only singleton. Client observations are not server-authoritative facts.
local RunService = game:GetService("RunService")
local Journal = require(script.Parent.Parent.Shared:WaitForChild("SessionJournal"))
local Session = {}
local journal = Journal.new(128)
local connections: {RBXScriptConnection} = {}
local characterConnections: {RBXScriptConnection} = {}
local running = false
local dwell: {[string]: number} = {}
local accumulator = 0
local function disconnect(list: {RBXScriptConnection})
 for _, connection in ipairs(list) do connection:Disconnect() end
 table.clear(list)
end
function Session.record(kind: string, detail: string?)
 if RunService:IsStudio() then journal.record(kind, detail) end
end
function Session.snapshot(): any
 local snapshot = journal.snapshot()
 snapshot.dwell = table.clone(dwell)
 return snapshot
end
function Session.run()
 local lines = string.split(journal.report(), "\n")
 for first=1,#lines,8 do
  print("[ASDC session CLIENT observations]\n" .. table.concat(lines, "\n", first, math.min(first+7, #lines)))
 end
 local keys = {}
 for key in pairs(dwell) do table.insert(keys, key) end
 table.sort(keys)
 for _, key in ipairs(keys) do print(string.format("[ASDC aim dwell] %s=%.2fs", key, dwell[key])) end
end
function Session.stop()
 running = false
 disconnect(connections)
 disconnect(characterConnections)
end
function Session.start()
 if running or not RunService:IsStudio() then return end
 running = true
 local player = game:GetService("Players").LocalPlayer
 local function watch(signal: RBXScriptSignal, callback: (...any) -> ())
  table.insert(connections, signal:Connect(callback))
 end
 local function characterAdded(character: Model)
  disconnect(characterConnections)
  Session.record("character.spawn", character.Name)
  local function childAdded(child: Instance)
   if child:IsA("Tool") then Session.record("tool.equipped", child.Name) end
   if child:IsA("Humanoid") then
    table.insert(characterConnections, child.Died:Connect(function() Session.record("character.died") end))
   end
  end
  for _, child in ipairs(character:GetChildren()) do childAdded(child) end
  table.insert(characterConnections, character.ChildAdded:Connect(childAdded))
  table.insert(characterConnections, character.ChildRemoved:Connect(function(child)
   if child:IsA("Tool") then Session.record("tool.unequipped", child.Name) end
  end))
  table.insert(characterConnections, character:GetAttributeChangedSignal("HelmetCamActive"):Connect(function()
   Session.record("camera.helmet", tostring(character:GetAttribute("HelmetCamActive")))
  end))
 end
 watch(player.CharacterAdded, characterAdded)
 if player.Character then characterAdded(player.Character) end
 for _, name in ipairs({"ASDCPhase", "InCutscene", "SceneCameraTaken", "ASDCServer_shots", "ASDCServer_hits", "ASDCServer_kills", "ASDCServer_interactions", "ASDCServer_shotRejects", "ASDCServer_interactionRejects", "ASDCServer_meleeHits", "ASDCServer_meleeKills"}) do
  watch(player:GetAttributeChangedSignal(name), function()
   Session.record("state." .. name, tostring(player:GetAttribute(name)))
  end)
 end
 watch(game:GetService("LogService").MessageOut, function(message: string, messageType: Enum.MessageType)
  if messageType ~= Enum.MessageType.MessageOutput and not string.find(message, "[ASDC", 1, true) then
   Session.record("log.warningOrError", message)
  end
 end)
 local params = RaycastParams.new()
 params.FilterType = Enum.RaycastFilterType.Exclude
 watch(RunService.Heartbeat, function(dt: number)
  accumulator += dt
  if accumulator < 0.25 then return end
  local elapsed = math.min(accumulator, 0.5)
  accumulator = 0
  if player:GetAttribute("ASDCPhase") ~= "Playing" then return end
  local camera = workspace.CurrentCamera
  if not camera then return end
  params.FilterDescendantsInstances = if player.Character then {player.Character} else {}
  local hit = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 100, params)
  if not hit then return end
  -- Aggregate only semantically interesting targets; never retain instance references.
  local target: Instance? = hit.Instance
  while target and target ~= workspace do
   if target:GetAttribute("Interactable") == true or (target:IsA("Model") and target:FindFirstChildOfClass("Humanoid")) then break end
   target = target.Parent
  end
  if not target or target == workspace then return end
  local key = string.sub(target:GetFullName(), 1, 160)
  local count = 0
  for _ in pairs(dwell) do count += 1 end
  if dwell[key] == nil and count >= 32 then key = "other" end
  dwell[key] = (dwell[key] or 0) + elapsed
 end)
 Session.record("session.started", "Studio; no persistence; aim is not eye tracking")
end
return Session
