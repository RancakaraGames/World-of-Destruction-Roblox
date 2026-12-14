--!strict
-- BankService: persistent, server-authoritative ATM deposits and withdrawals.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local bankTransfer = ServerStorage:WaitForChild("BankTransferFunction", 20)
local notification = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notification")

if not (bankTransfer and bankTransfer:IsA("BindableFunction")) then
	warn("[BankService] BankTransferFunction is unavailable; ATM transactions are disabled.")
	return
end
if not notification:IsA("RemoteEvent") then
	warn("[BankService] Notification remote is unavailable; ATM notifications are disabled.")
	return
end

local lastTransactionAt: {[number]: number} = {}
local TRANSACTION_COOLDOWN = 1.0
local MAX_INTERACTION_DISTANCE = 13

local function notify(player: Player, title: string, message: string, category: string?)
	(notification :: RemoteEvent):FireClient(player, {
		Title = title,
		Message = message,
		Category = category or "Info",
		Duration = 3,
	})
end

local function bindATM(instance: Instance)
	if not instance:IsA("Model") or instance:GetAttribute("BankServiceBound") then return end
	instance:SetAttribute("BankServiceBound", true)

	for _, child in ipairs(instance:GetDescendants()) do
		if not child:IsA("ProximityPrompt") then continue end
		local direction = child:GetAttribute("BankDirection")
		if direction ~= "Deposit" and direction ~= "Withdraw" then continue end
		child.Triggered:Connect(function(player: Player)
			if player.Parent ~= Players or player:GetAttribute("DataLoaded") ~= true then return end
			local now = os.clock()
			if now - (lastTransactionAt[player.UserId] or 0) < TRANSACTION_COOLDOWN then return end

			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local terminal = child.Parent
			if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or not root or not root:IsA("BasePart") then
				notify(player, "BANK ATM", "Exit your vehicle before using the ATM.", "Warning")
				return
			end
			if not terminal or not terminal:IsA("BasePart") or (root.Position - terminal.Position).Magnitude > MAX_INTERACTION_DISTANCE then
				return
			end

			lastTransactionAt[player.UserId] = now
			local amount = tonumber(child:GetAttribute("BankAmount")) or 100
			local ok, success, cash, bank, message = pcall(function()
				return (bankTransfer :: BindableFunction):Invoke(player, direction, amount)
			end)
			if not ok then
				warn("[BankService] ATM transaction failed: " .. tostring(success))
				notify(player, "BANK UNAVAILABLE", "Please try again in a moment.", "Warning")
				return
			end
			if success ~= true then
				notify(player, "TRANSACTION DECLINED", tostring(message or "Transaction could not be completed."), "Warning")
				return
			end

			local action = if direction == "Deposit" then "Deposited" else "Withdrew"
			notify(player, "BANK TRANSACTION", action .. " $" .. tostring(amount) .. " • Wallet $" .. tostring(cash) .. " • Bank $" .. tostring(bank), "Success")
		end)
	end
end

for _, atm in ipairs(CollectionService:GetTagged("RoleplayBankATM")) do
	bindATM(atm)
end
CollectionService:GetInstanceAddedSignal("RoleplayBankATM"):Connect(bindATM)

Players.PlayerRemoving:Connect(function(player)
	lastTransactionAt[player.UserId] = nil
end)

print("[BankService] Persistent ATM banking is ready.")
