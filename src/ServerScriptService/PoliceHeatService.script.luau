--!strict
-- Roleplay police service: legacy wanted-heat, pursuit waves, roadblocks,
-- spike strips, helicopters, takedown scoring and arcade bounty loops are retired.
-- The Police Officer role remains available through RoleplayJobsService.
-- This intentionally lightweight service maintains neutral player state only.

local Players = game:GetService("Players")

local function initializePlayer(player: Player)
	player:SetAttribute("PoliceHeat", 0)
	player:SetAttribute("WantedStars", 0)
	player:SetAttribute("PolicePursuitActive", false)
end

Players.PlayerAdded:Connect(initializePlayer)
for _, player in ipairs(Players:GetPlayers()) do
	initializePlayer(player)
end

print("[RoleplayPoliceService] Legacy pursuit and event systems disabled; police roleplay job remains active.")
