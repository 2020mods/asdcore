--!strict
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end
local client = game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("Client")
local session = require(client:WaitForChild("SessionDiagnostics"))
session.start()
script.Destroying:Once(session.stop)
