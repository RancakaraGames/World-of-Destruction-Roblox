--!strict
-- Retired smash-tier tutorial and arcade store overlay removed.
local Players = game:GetService("Players")
local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("TutorialAndGuideGui")
if gui then gui:Destroy() end
