--!strict
-- Retired arcade mission map and floating smash waypoint removed.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("WODMissionMapAndVisualGuideGui")
if gui then gui:Destroy() end
local arrow = Workspace:FindFirstChild("WODKidGuideArrow3D")
if arrow then arrow:Destroy() end
