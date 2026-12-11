--!strict
-- Legacy home lobby removed. Players spawn directly into the RP city.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
player:SetAttribute("HomeMenuActive", false)
player:SetAttribute("HomeMenuCameraActive", false)
local gui = player:WaitForChild("PlayerGui"):FindFirstChild("RancakaraCityRPHomeMenuGui")
if gui then gui:Destroy() end
