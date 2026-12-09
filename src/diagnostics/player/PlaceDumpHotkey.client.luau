--!strict
-- Legacy instance name retained for Rojo compatibility. Automatic Studio diagnostics; no hotkey.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local stopped = false
local busy = false
local reports = 0
local lastReport = -math.huge
local generation = 0
local connections: {RBXScriptConnection} = {}
local MAX_REPORTS = 4
local function schedule(character: Model?)
 generation += 1
 local token = generation
 task.delay(10, function()
  if stopped or token ~= generation or busy or reports >= MAX_REPORTS then return end
  -- Delay a respawn report rather than recursively reacting to Output messages.
  local remaining = 30 - (os.clock() - lastReport)
  if remaining > 0 then task.wait(remaining) end
  if stopped or token ~= generation or busy or reports >= MAX_REPORTS then return end
  if character and player.Character ~= character then return end
  busy = true
  reports += 1
  lastReport = os.clock()
  local ok, message = pcall(function()
   local modules = ReplicatedStorage:WaitForChild("Modules", 15)
   local client = modules and modules:WaitForChild("Client", 15)
   local dumpModule = client and client:WaitForChild("PlaceDump", 15)
   if not dumpModule or not dumpModule:IsA("ModuleScript") then
    warn("[ASDC dump] automatic diagnostics unavailable: Modules.Client.PlaceDump missing")
    return
   end
   if stopped then return end
   local dump = require(dumpModule)
   dump.run({ Character = character or player.Character, Extra = {
    trigger = "automatic startup/character", report = reports, maxReports = MAX_REPORTS,
   } })
  end)
  busy = false
  if not ok then warn("[ASDC dump] automatic collection failed: " .. tostring(message)) end
 end)
end
schedule(player.Character)
table.insert(connections, player.CharacterAdded:Connect(schedule))
script.Destroying:Once(function()
 stopped = true
 generation += 1
 for _, connection in ipairs(connections) do connection:Disconnect() end
 table.clear(connections)
end)
