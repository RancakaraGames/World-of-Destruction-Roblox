--!strict
-- Lightweight mobile-first city RP HUD. No arcade, event, jackpot, or lobby UI.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local previous = playerGui:FindFirstChild("RancakaraCityRPHUD")
if previous then previous:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "RancakaraCityRPHUD"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 10
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local scale = Instance.new("UIScale")
scale.Name = "ResponsiveScale"
scale.Parent = gui

local function updateScale()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local viewport = camera.ViewportSize
	if viewport.X > 0 and viewport.Y > 0 then
		scale.Scale = math.clamp(math.min(viewport.X / 900, viewport.Y / 600), 0.72, 1)
	end
end

local function rounded(instance: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local function makeLabel(parent: Instance, name: string, text: string, size: UDim2, position: UDim2, textSize: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextSize = textSize
	label.TextColor3 = Color3.fromRGB(240, 245, 252)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function makeButton(parent: Instance, name: string, text: string, size: UDim2, position: UDim2, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.Font = Enum.Font.GothamBlack
	button.Text = text
	button.TextSize = 12
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Parent = parent
	rounded(button, 9)
	return button
end

local top = Instance.new("Frame")
top.Name = "PlayerInfo"
top.Size = UDim2.fromOffset(210, 58)
top.Position = UDim2.fromOffset(14, 46)
top.BackgroundColor3 = Color3.fromRGB(14, 22, 34)
top.BackgroundTransparency = 0.12
top.BorderSizePixel = 0
top.Parent = gui
rounded(top, 11)

local cashLabel = makeLabel(top, "Cash", "$500", UDim2.new(1, -18, 0, 28), UDim2.fromOffset(10, 4), 23)
cashLabel.Font = Enum.Font.GothamBlack
cashLabel.TextColor3 = Color3.fromRGB(112, 245, 160)
local roleLabel = makeLabel(top, "Role", "CITIZEN", UDim2.new(1, -18, 0, 18), UDim2.fromOffset(11, 34), 11)
roleLabel.TextColor3 = Color3.fromRGB(190, 207, 228)

local jobsButton = makeButton(gui, "JobsButton", "JOBS", UDim2.fromOffset(92, 40), UDim2.new(0, 14, 1, -62), Color3.fromRGB(30, 116, 91))
local vehicleButton = makeButton(gui, "VehicleButton", "MY CAR", UDim2.fromOffset(92, 40), UDim2.new(0, 114, 1, -62), Color3.fromRGB(42, 88, 145))
local repairButton = makeButton(gui, "RepairButton", "REPAIR", UDim2.fromOffset(82, 36), UDim2.new(1, -96, 1, -58), Color3.fromRGB(145, 83, 47))
repairButton.Visible = false

local speedPanel = Instance.new("Frame")
speedPanel.Name = "SpeedDisplay"
speedPanel.Size = UDim2.fromOffset(108, 58)
speedPanel.Position = UDim2.new(1, -14, 1, -116)
speedPanel.AnchorPoint = Vector2.new(1, 1)
speedPanel.BackgroundColor3 = Color3.fromRGB(14, 22, 34)
speedPanel.BackgroundTransparency = 0.12
speedPanel.BorderSizePixel = 0
speedPanel.Visible = false
speedPanel.Parent = gui
rounded(speedPanel, 11)

local speedLabel = makeLabel(speedPanel, "Speed", "0", UDim2.new(1, -12, 0, 34), UDim2.fromOffset(8, 2), 27)
speedLabel.Font = Enum.Font.GothamBlack
speedLabel.TextXAlignment = Enum.TextXAlignment.Center
local speedUnit = makeLabel(speedPanel, "Unit", "KM/H", UDim2.new(1, -12, 0, 15), UDim2.fromOffset(6, 37), 10)
speedUnit.TextXAlignment = Enum.TextXAlignment.Center
speedUnit.TextColor3 = Color3.fromRGB(165, 188, 215)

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

local function refreshIdentity()
	local cash = math.max(0, math.floor(tonumber(player:GetAttribute("Cash")) or 500))
	cashLabel.Text = "$" .. string.format("%d", cash):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	roleLabel.Text = string.upper(tostring(player:GetAttribute("Role") or "CITIZEN"))
end

player:GetAttributeChangedSignal("Cash"):Connect(refreshIdentity)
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
