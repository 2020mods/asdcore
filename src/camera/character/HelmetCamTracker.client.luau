--!strict
-- Compatibility entry point: keep this LocalScript in StarterCharacterScripts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local modules = ReplicatedStorage:WaitForChild("Modules")
local client = modules:WaitForChild("Client")
local shared = modules:WaitForChild("Shared")
local Bootstrap = require(shared:WaitForChild("Bootstrap", 10))
local Controller = Bootstrap.requireModule(client, "HelmetCameraController", {"Start"})
local Config = Bootstrap.requireModule(client, "HelmetCameraConfig")
local CameraMath = Bootstrap.requireModule(client, "HelmetCameraMath", {"stepCritical", "softBob"})
local handle = Controller.Start(script, Config, CameraMath)
script.Destroying:Once(function()
 handle.Destroy()
end)
