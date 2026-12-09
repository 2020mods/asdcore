--!strict
-- Studio-only Output dump. No network requests, source extraction or stored export objects.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local PlaceDump = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Client"):WaitForChild("PlaceDump"))
local lastDump = -math.huge
local busy = false
local connection = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
 if processed or UserInputService:GetFocusedTextBox() then return end
 if input.KeyCode ~= Enum.KeyCode.F8 or busy or os.clock() - lastDump < 3 then return end
 lastDump = os.clock()
 busy = true
 local ok, message = pcall(function()
  PlaceDump.run({ Character = Players.LocalPlayer.Character, Extra = { trigger = "F8", project = "ASDC" } })
 end)
 busy = false
 if not ok then warn("[ASDC dump] hotkey failed: " .. tostring(message)) end
end)
script.Destroying:Once(function() connection:Disconnect() end)
