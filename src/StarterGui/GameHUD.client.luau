--!strict
-- Lightweight mobile-first city RP HUD. No arcade, event, jackpot, or lobby UI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local gui = playerGui:WaitForChild("RancakaraCityRPHUD")
local scale = gui:WaitForChild("ResponsiveScale") :: UIScale
local top = gui:WaitForChild("PlayerInfo") :: Frame
local cashLabel = top:WaitForChild("Cash") :: TextLabel
local roleLabel = top:WaitForChild("Role") :: TextLabel
local bankLabel = top:WaitForChild("Bank") :: TextLabel
local jobsButton = gui:WaitForChild("JobsButton") :: TextButton
local vehicleButton = gui:WaitForChild("VehicleButton") :: TextButton
local repairButton = gui:WaitForChild("RepairButton") :: TextButton
local speedPanel = gui:WaitForChild("SpeedDisplay") :: Frame
local speedLabel = speedPanel:WaitForChild("Speed") :: TextLabel
local fuelLabel = speedPanel:WaitForChild("Fuel") :: TextLabel

local function updateScale()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local viewport = camera.ViewportSize
	if viewport.X > 0 and viewport.Y > 0 then
		scale.Scale = math.clamp(math.min(viewport.X / 900, viewport.Y / 600), 0.72, 1)
	end
end

local function fireRemote(name: string, ...)
	local remote = remotes:FindFirstChild(name)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(...)
	end
end

jobsButton.Activated:Connect(function()
	player:SetAttribute("ToggleJobsUI", not (player:GetAttribute("ToggleJobsUI") == true))
end)

vehicleButton.Activated:Connect(function()
	local vehicleType = tostring(player:GetAttribute("EquippedVehicle") or player:GetAttribute("SelectedVehicle") or "Compact")
	fireRemote("SpawnVehicle", vehicleType, true)
end)

repairButton.Activated:Connect(function()
	fireRemote("RepairVehicle")
end)

local function formatMoney(value: any): string
	local amount = math.max(0, math.floor(tonumber(value) or 0))
	return "$" .. string.format("%d", amount):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local function refreshIdentity()
	cashLabel.Text = formatMoney(player:GetAttribute("Cash") or 500)
	bankLabel.Text = "BANK " .. formatMoney(player:GetAttribute("BankBalance") or 0)
	roleLabel.Text = string.upper(tostring(player:GetAttribute("Role") or "CITIZEN"))
end

player:GetAttributeChangedSignal("Cash"):Connect(refreshIdentity)
player:GetAttributeChangedSignal("BankBalance"):Connect(refreshIdentity)
player:GetAttributeChangedSignal("Role"):Connect(refreshIdentity)
refreshIdentity()

local function updateVehicleDisplay()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seated = humanoid ~= nil and humanoid.SeatPart ~= nil
	speedPanel.Visible = seated
	repairButton.Visible = seated
	if seated and humanoid and humanoid.SeatPart then
		local studsPerSecond = humanoid.SeatPart.AssemblyLinearVelocity.Magnitude
		speedLabel.Text = tostring(math.floor(studsPerSecond * 0.28 + 0.5))
		local vehicle = humanoid.SeatPart:FindFirstAncestorOfClass("Model")
		local fuel = math.clamp(tonumber(vehicle and vehicle:GetAttribute("Fuel")) or 100, 0, 100)
		fuelLabel.Text = "FUEL " .. tostring(math.floor(fuel + 0.5)) .. "%"
		fuelLabel.TextColor3 = if fuel <= 15 then Color3.fromRGB(255, 105, 95) else Color3.fromRGB(112, 215, 160)
	end
end

player.CharacterAdded:Connect(function()
	task.wait(0.5)
	updateVehicleDisplay()
end)

Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(updateScale)
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end
updateScale()

local accumulator = 0
game:GetService("RunService").Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < 0.2 then return end
	accumulator = 0
	updateVehicleDisplay()
end)

print("[CityRPHUD] Lightweight roleplay HUD loaded.")
