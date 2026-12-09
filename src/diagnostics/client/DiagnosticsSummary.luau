--!strict
-- Cheap automatic diagnostics. No tree/asset scan; full PlaceDump stays a manual API.
local Summary = {}
local previous: string? = nil
function Summary.analyze(snapshot: any): {string}
 local lines = {"phase=" .. snapshot.phase .. " | CLIENT | bounded structural snapshot"}
 local function add(status: string, message: string) table.insert(lines, "[" .. status .. "] " .. message) end
 for _, name in ipairs(snapshot.missing or {}) do add("FAIL", "missing/wrong ModuleScript: " .. name) end
 if #(snapshot.missing or {}) == 0 then add("PASS", "required client modules present") end
 if snapshot.rig == nil then add("PENDING", "character/Humanoid not ready")
 elseif snapshot.rig ~= "R6" then add("FAIL", "expected R6, observed " .. snapshot.rig)
 else add("PASS", "R6 character") end
 if snapshot.jumping ~= nil then add(if snapshot.jumping then "FAIL" else "PASS", "jumping " .. (if snapshot.jumping then "enabled" else "disabled")) end
 if snapshot.phase == "Playing" then
  add(if snapshot.trackerCount == 1 and snapshot.active and snapshot.scriptable then "PASS" else "FAIL", "gameplay camera: enabled trackers=" .. tostring(snapshot.trackerCount) .. ", active=" .. tostring(snapshot.active))
 else add("INFO", "helmet may be inactive outside gameplay; camera=" .. tostring(snapshot.cameraType)) end
 for _, line in ipairs(snapshot.sessionLines or {}) do add("INFO", line) end
 local runtime = snapshot.runtime
 if runtime then
  add(if runtime.phase == "started" and #runtime.failures == 0 then "PASS" else "WARN", "provider graph=" .. runtime.phase .. ", nodes=" .. tostring(#runtime.order) .. ", failures=" .. tostring(#runtime.failures))
  for i, failure in ipairs(runtime.failures) do
   if i > 3 then add("WARN", "additional graph failures omitted"); break end
   add("FAIL", failure.name .. "/" .. failure.phase .. ": " .. string.sub(failure.message, 1, 160))
  end
 end
 for _, message in ipairs(snapshot.logs or {}) do add("WARN", "recent log: " .. string.sub(message, 1, 180)) end
 add("INFO", "client-only; asset permissions/server state unverified; full report: PlaceDump.run(nil)")
 return lines
end
function Summary.collect(context: any): any
 local Players = game:GetService("Players")
 local player = Players.LocalPlayer
 local character = player and player.Character
 local humanoid = character and character:FindFirstChildOfClass("Humanoid")
 local camera = workspace.CurrentCamera
 local gui = player and player:FindFirstChildOfClass("PlayerGui")
 local menu = gui and gui:FindFirstChild("MainMenuGui")
 local phase = if player then player:GetAttribute("ASDCPhase") else nil
 if player and (player:GetAttribute("InCutscene") or player:GetAttribute("SceneCameraTaken")) then phase = "Scene"
 elseif humanoid and humanoid.Health <= 0 then phase = "Dead" end
 if not phase then phase = if menu and menu:IsA("ScreenGui") and menu.Enabled then "Menu" else "Unknown" end
 local storage = game:GetService("ReplicatedStorage")
 local modules = storage:FindFirstChild("Modules")
 local client = modules and modules:FindFirstChild("Client")
 local missing = {}
 for _, name in ipairs({"CameraManager", "HelmetCameraController", "HelmetCameraConfig", "HelmetCameraMath", "MovementSystem", "GameplayController", "HUDManager", "MainMenu", "Setup", "SceneManager", "ClientRuntime", "ClientManifest"}) do
  local object = client and client:FindFirstChild(name)
  if not object or not object:IsA("ModuleScript") then table.insert(missing, name) end
 end
 local shared = modules and modules:FindFirstChild("Shared")
 for _, name in ipairs({"Config", "Bootstrap", "ModuleManager"}) do
  local object = shared and shared:FindFirstChild(name)
  if not object or not object:IsA("ModuleScript") then table.insert(missing, "Shared." .. name) end
 end
 local count = 0
 if character then
  for _, object in ipairs(character:GetChildren()) do
   if object.Name == "HelmetCamTracker" and object:IsA("LocalScript") and object.Enabled then count += 1 end
  end
 end
 local sessionLines = {}
 local sessionModule = client and client:FindFirstChild("SessionDiagnostics")
 if sessionModule and sessionModule:IsA("ModuleScript") then
  local session = require(sessionModule).snapshot()
  table.insert(sessionLines, string.format("session observations: %.0fs; retained events=%d/128", session.elapsed, #session.events))
  for _, name in ipairs({"shots", "hits", "kills", "interactions", "shotRejects", "interactionRejects", "meleeHits", "meleeKills"}) do
   table.insert(sessionLines, "server " .. name .. "=" .. (if player and player:GetAttribute("ASDCServerDiagnosticsReady") == true then tostring(player:GetAttribute("ASDCServer_" .. name) or 0) else "unavailable") .. " (Studio instrumented paths only)")
  end
  table.insert(sessionLines, "client requests: shots=" .. tostring(session.counts["weapon.shot.requested"] or 0) .. ", interactions=" .. tostring(session.counts["interaction.requested"] or 0))
  local targets = {}
  for path, seconds in pairs(session.dwell) do table.insert(targets, {path=path, seconds=seconds}) end
  table.sort(targets, function(a, b) return a.seconds > b.seconds end)
  for i=1,math.min(3, #targets) do
   table.insert(sessionLines, string.format("aim dwell %.1fs %s", targets[i].seconds, targets[i].path))
  end
  local first = math.max(1, #session.events - 4)
  for i=first,#session.events do
   local e = session.events[i]
   table.insert(sessionLines, string.format("+%.1f %s %s", e.time, e.kind, e.detail))
  end
 end
 local logs = {}
 local ok, history = pcall(function() return game:GetService("LogService"):GetLogHistory() end)
 local seen = {}
 if ok then
  for i = #history, math.max(1, #history - 30), -1 do
   local entry = history[i]
   local message = entry.message or ""
   if entry.messageType ~= Enum.MessageType.MessageOutput and not string.find(message, "[ASDC", 1, true) and not seen[message] then
    seen[message] = true
    table.insert(logs, message)
    if #logs == 3 then break end
   end
  end
 end
 return {phase = tostring(phase), missing = missing, rig = if humanoid then humanoid.RigType.Name else nil,
  jumping = if humanoid then (if humanoid.UseJumpPower then humanoid.JumpPower > 0 else humanoid.JumpHeight > 0) else nil,
  trackerCount = count, active = character and character:GetAttribute("HelmetCamActive") == true,
  scriptable = camera and camera.CameraType == Enum.CameraType.Scriptable, cameraType = tostring(camera and camera.CameraType),
  runtime = context and context.Runtime, logs = logs, sessionLines = sessionLines}
end
function Summary.run(context: any): boolean
 local ok, snapshot = pcall(Summary.collect, context)
 if not ok then warn("[ASDC diagnostics] summary unavailable: " .. tostring(snapshot)); return false end
 local lines = Summary.analyze(snapshot)
 local fingerprint = table.concat(lines, "\n")
 if fingerprint == previous then return false end
 previous = fingerprint
 print("[ASDC diagnostics]\n" .. fingerprint)
 return true
end
return Summary
