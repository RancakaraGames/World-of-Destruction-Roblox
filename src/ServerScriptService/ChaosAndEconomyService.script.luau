--!strict
-- Roleplay economy: server-owned cash payouts only. Arcade combos, timed missions,
-- jackpots, demolition rewards, and rotating events have been retired.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local function ensureFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then return existing end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function ensureBindable(parent: Instance, name: string): BindableEvent
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("BindableEvent") then return existing end
	local event = Instance.new("BindableEvent")
	event.Name = name
	event.Parent = parent
	return event
end

local function ensureRemote(parent: Instance, name: string): RemoteEvent
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then return existing end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = parent
	return remote
end

local addCashEvent = ensureBindable(ServerStorage, "AddCashEvent")
local remotes = ensureFolder(ReplicatedStorage, "Remotes")
local notificationRemote = ensureRemote(remotes, "Notification")

local function addCash(playerValue: any, amountValue: any, reasonValue: any)
	if typeof(playerValue) ~= "Instance" or not playerValue:IsA("Player") then return end
	local player = playerValue :: Player
	if player.Parent ~= Players then return end
	-- Do not pay against a default or partially loaded profile.
	if player:GetAttribute("DataLoaded") ~= true then return end

	local amount = tonumber(amountValue)
	if not amount or amount ~= amount or amount == math.huge or amount == -math.huge then return end
	local multiplier = tonumber(player:GetAttribute("CashMagnetMultiplier")) or 1
	if multiplier ~= multiplier or multiplier == math.huge or multiplier == -math.huge then
		multiplier = 1
	end
	multiplier = math.clamp(multiplier, 1, 2)
	amount = math.clamp(math.floor(amount * multiplier), 0, 100000)
	if amount <= 0 then return end

	local current = math.max(0, math.floor(tonumber(player:GetAttribute("Cash")) or 500))
	local newBalance = math.min(2000000000, current + amount)
	player:SetAttribute("Cash", newBalance)

	local leaderstats = player:FindFirstChild("leaderstats")
	local cashValue = leaderstats and leaderstats:FindFirstChild("Cash")
	if cashValue and cashValue:IsA("IntValue") then
		cashValue.Value = newBalance
	end

	local reason = if typeof(reasonValue) == "string" then string.sub(reasonValue, 1, 48) else "Roleplay activity"
	notificationRemote:FireClient(player, {
		Title = "PAYMENT RECEIVED",
		Message = string.format("+$%d • %s", amount, reason),
		Category = "Success",
		Duration = 2.5,
	})
end

addCashEvent.Event:Connect(addCash)

print("[RoleplayEconomyService] Roleplay cash payouts ready; legacy arcade economy is disabled.")
