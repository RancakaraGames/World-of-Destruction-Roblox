--!strict
-- RoleplayJobsUI.client.luau
-- Binds permanent StarterGui instances; runtime logic only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local SelectRole = remotes:WaitForChild("SelectRole") :: RemoteEvent
local StartRoleJob = remotes:WaitForChild("StartRoleJob") :: RemoteEvent
local StopRoleJob = remotes:WaitForChild("StopRoleJob") :: RemoteEvent

local gui = playerGui:WaitForChild("RancakaraJobsGui") :: ScreenGui
local responsiveScale = gui:WaitForChild("ResponsiveScale") :: UIScale
local panel = gui:WaitForChild("JobsPanel") :: Frame
local title = panel:WaitForChild("Title") :: TextLabel
local close = panel:WaitForChild("Close") :: TextButton
local roleCaption = panel:WaitForChild("RoleCaption") :: TextLabel
local currentRole = panel:WaitForChild("CurrentRole") :: TextLabel
local targetLabel = panel:WaitForChild("Target") :: TextLabel
local status = panel:WaitForChild("Status") :: TextLabel
local startButton = panel:WaitForChild("StartShift") :: TextButton
local stopButton = panel:WaitForChild("StopShift") :: TextButton

local roles = {
	{ name = "Citizen", button = panel:WaitForChild("Role_Citizen") :: TextButton },
	{ name = "Police Officer", button = panel:WaitForChild("Role_PoliceOfficer") :: TextButton },
	{ name = "Paramedic", button = panel:WaitForChild("Role_Paramedic") :: TextButton },
	{ name = "Delivery Driver", button = panel:WaitForChild("Role_DeliveryDriver") :: TextButton },
	{ name = "Mechanic", button = panel:WaitForChild("Role_Mechanic") :: TextButton },
}

local function updateResponsiveScale()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local viewport = camera.ViewportSize
	if viewport.X > 0 and viewport.Y > 0 then
		responsiveScale.Scale = math.clamp(math.min(viewport.X / 900, viewport.Y / 650), 0.72, 1)
	end
end

local function bindCamera(camera: Camera?)
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	end
	updateResponsiveScale()
end

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	bindCamera(workspace.CurrentCamera)
end)
bindCamera(workspace.CurrentCamera)

close.MouseButton1Click:Connect(function()
	player:SetAttribute("ToggleJobsUI", false)
end)

for _, roleInfo in ipairs(roles) do
	roleInfo.button.MouseButton1Click:Connect(function()
		SelectRole:FireServer(roleInfo.name)
	end)
end

startButton.MouseButton1Click:Connect(function()
	StartRoleJob:FireServer()
end)

stopButton.MouseButton1Click:Connect(function()
	StopRoleJob:FireServer()
end)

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
	for _, roleInfo in ipairs(roles) do
		local selected = roleInfo.name == role
		roleInfo.button.BackgroundColor3 = if selected then Color3.fromRGB(145, 112, 42) else Color3.fromRGB(31, 43, 63)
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
