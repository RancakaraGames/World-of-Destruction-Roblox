--!strict
-- RoleplayJobsUI.client.luau
-- Compact mobile-friendly role and job panel; interactions happen at world checkpoints.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local SelectRole = remotes:WaitForChild("SelectRole") :: RemoteEvent
local StartRoleJob = remotes:WaitForChild("StartRoleJob") :: RemoteEvent
local StopRoleJob = remotes:WaitForChild("StopRoleJob") :: RemoteEvent

local previous = playerGui:FindFirstChild("RancakaraJobsGui")
if previous then previous:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name = "RancakaraJobsGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 30
gui.Parent = playerGui

local responsiveScale = Instance.new("UIScale")
responsiveScale.Name = "ResponsiveScale"
responsiveScale.Parent = gui

local function updateResponsiveScale()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local viewport = camera.ViewportSize
	if viewport.X > 0 and viewport.Y > 0 then
		responsiveScale.Scale = math.clamp(math.min(viewport.X / 900, viewport.Y / 650), 0.72, 1)
	end
end

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(updateResponsiveScale)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
end
updateResponsiveScale()

local panel = Instance.new("Frame")
panel.Name = "JobsPanel"
panel.Size = UDim2.fromOffset(350, 310)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.BackgroundColor3 = Color3.fromRGB(13, 19, 31)
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 14)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(210, 175, 75)
stroke.Thickness = 1.5
stroke.Parent = panel

local function label(name: string, text: string, position: UDim2, size: UDim2, fontSize: number): TextLabel
	local item = Instance.new("TextLabel")
	item.Name = name
	item.Position = position
	item.Size = size
	item.BackgroundTransparency = 1
	item.Font = Enum.Font.GothamBold
	item.Text = text
	item.TextSize = fontSize
	item.TextColor3 = Color3.fromRGB(235, 241, 250)
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.Parent = panel
	return item
end

local title = label("Title", "CITY ROLEPLAY", UDim2.fromOffset(16, 12), UDim2.new(1, -70, 0, 28), 20)
title.Font = Enum.Font.GothamBlack
title.TextColor3 = Color3.fromRGB(255, 215, 115)
local close = Instance.new("TextButton")
close.Name = "Close"
close.Size = UDim2.fromOffset(34, 30)
close.Position = UDim2.new(1, -48, 0, 10)
close.BackgroundColor3 = Color3.fromRGB(55, 65, 82)
close.Text = "X"
close.TextColor3 = Color3.new(1, 1, 1)
close.Font = Enum.Font.GothamBlack
close.TextSize = 15
close.Parent = panel
Instance.new("UICorner", close).CornerRadius = UDim.new(0, 7)
close.MouseButton1Click:Connect(function() player:SetAttribute("ToggleJobsUI", false) end)

label("RoleCaption", "PILIH PERAN KOTA", UDim2.fromOffset(16, 48), UDim2.new(1, -32, 0, 18), 11).TextColor3 = Color3.fromRGB(155, 175, 205)
local roles = { "Citizen", "Police Officer", "Paramedic", "Delivery Driver", "Mechanic" }
local roleButtons: { TextButton } = {}
for index, role in ipairs(roles) do
	local button = Instance.new("TextButton")
	button.Name = "Role_" .. string.gsub(role, " ", "")
	button.Size = UDim2.fromOffset(100, 38)
	local column = (index - 1) % 3
	local row = math.floor((index - 1) / 3)
	button.Position = UDim2.fromOffset(16 + column * 106, 72 + row * 44)
	button.BackgroundColor3 = Color3.fromRGB(31, 43, 63)
	button.BorderSizePixel = 0
	button.Text = role
	button.TextColor3 = Color3.fromRGB(235, 241, 250)
	button.TextSize = 10
	button.TextWrapped = true
	button.Font = Enum.Font.GothamBold
	button.Parent = panel
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
	button.MouseButton1Click:Connect(function() SelectRole:FireServer(role) end)
	table.insert(roleButtons, button)
end

local currentRole = label("CurrentRole", "ROLE: CITIZEN", UDim2.fromOffset(16, 164), UDim2.new(1, -32, 0, 20), 12)
local targetLabel = label("Target", "DESTINATION: NONE", UDim2.fromOffset(16, 188), UDim2.new(1, -32, 0, 34), 11)
targetLabel.TextWrapped = true
local status = label("Status", "Pilih peran dan mulai aktivitas kota.", UDim2.fromOffset(16, 224), UDim2.new(1, -32, 0, 30), 10)
status.TextWrapped = true
status.TextColor3 = Color3.fromRGB(175, 195, 220)

local function makeActionButton(name: string, text: string, x: number, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.fromOffset(150, 38)
	button.Position = UDim2.fromOffset(x, 262)
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.TextSize = 12
	button.Font = Enum.Font.GothamBlack
	button.Parent = panel
	Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
	return button
end
local startButton = makeActionButton("StartShift", "START SHIFT", 16, Color3.fromRGB(32, 145, 92))
local stopButton = makeActionButton("StopShift", "END SHIFT", 182, Color3.fromRGB(150, 68, 68))
startButton.MouseButton1Click:Connect(function() StartRoleJob:FireServer() end)
stopButton.MouseButton1Click:Connect(function() StopRoleJob:FireServer() end)

local function refresh()
	local role = tostring(player:GetAttribute("Role") or "Citizen")
	currentRole.Text = "ROLE: " .. string.upper(role)
	local targetName = tostring(player:GetAttribute("JobTargetName") or "")
	targetLabel.Text = if targetName == "" then "DESTINATION: NONE" else "DESTINATION: " .. targetName
	status.Text = tostring(player:GetAttribute("JobMessage") or "Choose a role to get started.")
	local active = player:GetAttribute("JobActive") == true
	startButton.Text = if active then "SHIFT ACTIVE" else "START SHIFT"
	startButton.Active = not active
	startButton.AutoButtonColor = not active
	startButton.BackgroundColor3 = if active then Color3.fromRGB(65, 75, 90) else Color3.fromRGB(32, 145, 92)
	stopButton.Active = active
	stopButton.AutoButtonColor = active
	stopButton.BackgroundColor3 = if active then Color3.fromRGB(150, 68, 68) else Color3.fromRGB(65, 75, 90)
	for _, button in ipairs(roleButtons) do
		local selected = string.gsub(button.Text, " ", "") == string.gsub(role, " ", "")
		button.BackgroundColor3 = if selected then Color3.fromRGB(145, 112, 42) else Color3.fromRGB(31, 43, 63)
	end
end

player.AttributeChanged:Connect(function(attributeName: string)
	if attributeName == "ToggleJobsUI" then
		panel.Visible = player:GetAttribute("ToggleJobsUI") == true
	end
	refresh()
end)
panel.Visible = player:GetAttribute("ToggleJobsUI") == true
refresh()
