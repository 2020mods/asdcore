--!strict
-- Compatibility entry point: keep this LocalScript in StarterCharacterScripts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local modules = ReplicatedStorage:WaitForChild("Modules"):WaitForChild("Client")
local Controller = require(modules:WaitForChild("HelmetCameraController"))
local Config = require(modules:WaitForChild("HelmetCameraConfig"))
local CameraMath = require(modules:WaitForChild("HelmetCameraMath"))
local handle = Controller.Start(script, Config, CameraMath)
script.Destroying:Once(function()
 handle.Destroy()
end)
