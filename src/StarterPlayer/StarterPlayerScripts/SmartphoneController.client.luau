--!strict
-- SmartphoneController.client.luau
-- Mobile-first in-game smartphone for Rancakara City RP.
-- Uses existing replicated player attributes and the existing Jobs UI; no client-side economy writes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local EmergencyCallRequest = remotes:WaitForChild("EmergencyCallRequest") :: RemoteEvent
local EmergencyDispatchAction = remotes:WaitForChild("EmergencyDispatchAction") :: RemoteEvent
local EmergencyDispatchUpdate = remotes:WaitForChild("EmergencyDispatchUpdate") :: RemoteEvent
local emergencyCalls: {any} = {}
local emergencyAssignedId: string? = nil
local playerGui = player:WaitForChild("PlayerGui")

local COLORS = {
	navy = Color3.fromRGB(12, 20, 34),
	panel = Color3.fromRGB(21, 32, 51),
	card = Color3.fromRGB(31, 46, 68),
	gold = Color3.fromRGB(235, 185, 82),
	text = Color3.fromRGB(240, 244, 250),
	muted = Color3.fromRGB(155, 171, 193),
	green = Color3.fromRGB(76, 190, 133),
	red = Color3.fromRGB(222, 102, 96),
}

local function make(className: string, props: {[string]: any}, parent: Instance): Instance
	local object = Instance.new(className)
	for key, value in pairs(props) do
		(object :: any)[key] = value
	end
	object.Parent = parent
	return object
end

local function corner(parent: Instance, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function stroke(parent: Instance, color: Color3, transparency: number?)
	make("UIStroke", {
		Color = color,
		Transparency = transparency or 0,
		Thickness = 1,
	}, parent)
end

local function money(value: any): string
	local amount = math.max(0, math.floor(tonumber(value) or 0))
	local formatted = tostring(amount):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. formatted
end

local gui = make("ScreenGui", {
	Name = "RancakaraSmartphone",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	DisplayOrder = 35,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui) :: ScreenGui

local scale = make("UIScale", { Scale = 1 }, gui) :: UIScale
local phoneButton = make("TextButton", {
	Name = "PhoneButton",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -22, 1, -118),
	Size = UDim2.fromOffset(58, 58),
	BackgroundColor3 = COLORS.navy,
	Text = "PHONE",
	TextColor3 = COLORS.gold,
	TextSize = 12,
	Font = Enum.Font.GothamBold,
	AutoButtonColor = true,
}, gui) :: TextButton
corner(phoneButton, 18)
stroke(phoneButton, COLORS.gold, 0.15)

local shell = make("Frame", {
	Name = "PhoneShell",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -18, 1, -18),
	Size = UDim2.fromOffset(330, 535),
	BackgroundColor3 = COLORS.navy,
	Visible = false,
}, gui) :: Frame
corner(shell, 28)
stroke(shell, COLORS.gold, 0.2)
make("UIPadding", {
	PaddingTop = UDim.new(0, 12),
	PaddingBottom = UDim.new(0, 12),
	PaddingLeft = UDim.new(0, 12),
	PaddingRight = UDim.new(0, 12),
}, shell)

local header = make("Frame", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 44),
}, shell)
local brand = make("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(4, 0),
	Size = UDim2.new(1, -54, 1, 0),
	Text = "RANCAKARA  •  CITY PHONE",
	TextColor3 = COLORS.gold,
	TextSize = 14,
	Font = Enum.Font.GothamBold,
	TextXAlignment = Enum.TextXAlignment.Left,
}, header)
local closeButton = make("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, 0),
	Size = UDim2.fromOffset(38, 34),
	BackgroundColor3 = COLORS.card,
	Text = "×",
	TextColor3 = COLORS.text,
	TextSize = 24,
	Font = Enum.Font.Gotham,
}, header) :: TextButton
corner(closeButton, 12)

local status = make("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(4, 42),
	Size = UDim2.new(1, -8, 0, 22),
	Text = "CITY NETWORK  •  CONNECTED",
	TextColor3 = COLORS.muted,
	TextSize = 10,
	Font = Enum.Font.GothamMedium,
	TextXAlignment = Enum.TextXAlignment.Left,
}, shell)

local content = make("Frame", {
	Name = "Content",
	Position = UDim2.fromOffset(0, 70),
	Size = UDim2.new(1, 0, 1, -116),
	BackgroundTransparency = 1,
}, shell)

local footer = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -2),
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundTransparency = 1,
	Text = "RANCAKARA CITY RP",
	TextColor3 = COLORS.muted,
	TextSize = 9,
	Font = Enum.Font.GothamMedium,
}, shell)

local currentPage = "Home"
local pageTitle = "HOME"

local function clearContent()
	for _, child in ipairs(content:GetChildren()) do
		child:Destroy()
	end
end

local function makePageTitle(titleText: string, subtitle: string?)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 32),
		Text = titleText,
		TextColor3 = COLORS.text,
		TextSize = 22,
		Font = Enum.Font.GothamBold,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, content)
	if subtitle then
		make("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 32),
			Size = UDim2.new(1, 0, 0, 28),
			Text = subtitle,
			TextColor3 = COLORS.muted,
			TextSize = 11,
			Font = Enum.Font.Gotham,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
		}, content)
	end
end

local function makeAction(textValue: string, y: number, callback: () -> (), accent: Color3?)
	local button = make("TextButton", {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundColor3 = COLORS.card,
		Text = textValue,
		TextColor3 = accent or COLORS.text,
		TextSize = 13,
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = true,
	}, content) :: TextButton
	corner(button, 13)
	make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 10) }, button)
	button.Activated:Connect(callback)
	return button
end

local function showEmergencyPage()
	local dispatchReady = player:GetAttribute("Role") == "Paramedic" and player:GetAttribute("JobActive") == true and player:GetAttribute("JobStage") == 0
	currentPage = "Emergency"
	clearContent()
	makePageTitle("Emergency Services", "Request help or respond to a city emergency.")
	local description = make("TextBox", {
		Position = UDim2.fromOffset(0, 70),
		Size = UDim2.new(1, 0, 0, 54),
		BackgroundColor3 = COLORS.card,
		Text = "",
		PlaceholderText = "Describe the emergency (max 120 characters)",
		PlaceholderColor3 = COLORS.muted,
		TextColor3 = COLORS.text,
		TextSize = 12,
		Font = Enum.Font.Gotham,
		TextWrapped = true,
		ClearTextOnFocus = false,
		MultiLine = true,
	}, content) :: TextBox
	corner(description, 12)
	local submitButton = make("TextButton", {
		Position = UDim2.fromOffset(0, 132),
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundColor3 = COLORS.red,
		Text = "SEND EMERGENCY CALL",
		TextColor3 = COLORS.text,
		TextSize = 12,
		Font = Enum.Font.GothamBold,
	}, content) :: TextButton
	submitButton.Activated:Connect(function()
		EmergencyCallRequest:FireServer(description.Text)
		description.Text = ""
	end)

	if player:GetAttribute("Role") == "Paramedic" then
		make("TextLabel", {
			Position = UDim2.fromOffset(2, 184),
			Size = UDim2.new(1, -4, 0, 24),
			BackgroundTransparency = 1,
			Text = "EMS DISPATCH BOARD",
			TextColor3 = COLORS.gold,
			TextSize = 12,
			Font = Enum.Font.GothamBold,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, content)
		local list = make("ScrollingFrame", {
			Position = UDim2.fromOffset(0, 212),
			Size = UDim2.new(1, 0, 1, -212),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
		}, content)
		make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, list)
		local found = false
		for _, call in ipairs(emergencyCalls) do
			found = true
			local card = make("Frame", {
				Size = UDim2.new(1, -5, 0, 82),
				BackgroundColor3 = COLORS.card,
			}, list)
			corner(card, 11)
			make("TextLabel", {
				Position = UDim2.fromOffset(9, 5),
				Size = UDim2.new(1, -18, 0, 34),
				BackgroundTransparency = 1,
				Text = tostring(call.CallerName) .. "  •  " .. tostring(call.Description),
				TextColor3 = COLORS.text,
				TextSize = 10,
				Font = Enum.Font.Gotham,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
			}, card)
			local assigned = call.Status == "Assigned" and call.AssignedUserId == player.UserId
			local buttonText = if assigned then "MARK ARRIVED" else if call.Status == "Open" then "ACCEPT CALL" else "ASSIGNED"
			local action = make("TextButton", {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -7, 1, -6),
				Size = UDim2.fromOffset(126, 29),
				BackgroundColor3 = if assigned then COLORS.green else COLORS.gold,
				Text = buttonText,
				TextColor3 = COLORS.navy,
				TextSize = 10,
				Font = Enum.Font.GothamBold,
				Active = dispatchReady and (call.Status == "Open" or assigned),
				AutoButtonColor = dispatchReady and (call.Status == "Open" or assigned),
			}, card) :: TextButton
			corner(action, 8)
			action.Activated:Connect(function()
				if not dispatchReady then return end
				if assigned then
					EmergencyDispatchAction:FireServer("Arrive", call.Id)
				elseif call.Status == "Open" then
					EmergencyDispatchAction:FireServer("Accept", call.Id)
				end
			end)
		end
		if not found then
			make("TextLabel", {
				Position = UDim2.fromOffset(4, 218),
				Size = UDim2.new(1, -8, 0, 48),
				BackgroundTransparency = 1,
				Text = "No active emergency calls.",
				TextColor3 = COLORS.muted,
				TextSize = 11,
				Font = Enum.Font.Gotham,
				TextXAlignment = Enum.TextXAlignment.Left,
			}, content)
		end
	else
		make("TextLabel", {
			Position = UDim2.fromOffset(4, 190),
			Size = UDim2.new(1, -8, 0, 54),
			BackgroundTransparency = 1,
			Text = "Your location is shared with on-duty Paramedics when you send a call. Please do not use this for roleplay spam.",
			TextColor3 = COLORS.muted,
			TextSize = 10,
			Font = Enum.Font.Gotham,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
		}, content)
	end
end

EmergencyDispatchUpdate.OnClientEvent:Connect(function(calls, assignedId)
	if typeof(calls) == "table" then emergencyCalls = calls end
	emergencyAssignedId = if typeof(assignedId) == "string" then assignedId else nil
	if currentPage == "Emergency" and shell.Visible then showEmergencyPage() end
end)

local function showHome()
	currentPage = "Home"
	pageTitle = "HOME"
	clearContent()
	makePageTitle("Good day,", tostring(player.DisplayName))
	local apps = {
		{ label = "WALLET", icon = "＄", color = COLORS.green, action = function() end },
		{ label = "WORK", icon = "▣", color = COLORS.gold, action = function() end },
		{ label = "PROFILE", icon = "●", color = Color3.fromRGB(115, 165, 235), action = function() end },
		{ label = "CONTACTS", icon = "◎", color = Color3.fromRGB(188, 145, 220), action = function() end },
		{ label = "EMERGENCY", icon = "＋", color = COLORS.red, action = function() end },
		{ label = "CITY INFO", icon = "⌖", color = Color3.fromRGB(105, 190, 195), action = function() end },
	}
	local grid = make("Frame", {
		Position = UDim2.fromOffset(0, 74),
		Size = UDim2.new(1, 0, 0, 228),
		BackgroundTransparency = 1,
	}, content)
	make("UIGridLayout", {
		CellSize = UDim2.new(0.31, 0, 0, 102),
		CellPadding = UDim2.new(0.035, 0, 0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	local actions: {[string]: () -> ()} = {}
	for _, app in ipairs(apps) do
		local tile = make("TextButton", {
			BackgroundColor3 = COLORS.card,
			Text = "",
			AutoButtonColor = true,
			LayoutOrder = #grid:GetChildren() + 1,
		}, grid) :: TextButton
		corner(tile, 15)
		local glyph = make("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 0, 0, 10),
			Size = UDim2.new(1, 0, 0, 42),
			Text = app.icon,
			TextColor3 = app.color,
			TextSize = 28,
			Font = Enum.Font.GothamBold,
		}, tile)
		local label = make("TextLabel", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -12),
			Size = UDim2.new(1, -4, 0, 22),
			Text = app.label,
			TextColor3 = COLORS.text,
			TextSize = 10,
			Font = Enum.Font.GothamBold,
		}, tile)
		tile.Activated:Connect(function()
			if app.label == "WALLET" then
				currentPage = "Wallet"
				clearContent()
				makePageTitle("My Wallet", "Your live account balances")
				local cash = money(player:GetAttribute("Cash"))
				local bank = money(player:GetAttribute("BankBalance"))
				makeAction("CASH ON HAND     " .. cash, 76, function() end, COLORS.green)
				makeAction("BANK ACCOUNT     " .. bank, 134, function() end, COLORS.gold)
				make("TextLabel", {
					BackgroundTransparency = 1,
					Position = UDim2.fromOffset(4, 202),
					Size = UDim2.new(1, -8, 0, 48),
					Text = "Deposits and withdrawals are completed securely at City Bank ATMs.",
					TextColor3 = COLORS.muted,
					TextSize = 11,
					Font = Enum.Font.Gotham,
					TextWrapped = true,
					TextXAlignment = Enum.TextXAlignment.Left,
				}, content)
			elseif app.label == "WORK" then
				player:SetAttribute("ToggleJobsUI", true)
				shell.Visible = false
			elseif app.label == "PROFILE" then
				currentPage = "Profile"
				clearContent()
				makePageTitle("Player Profile", "Your current city identity")
				makeAction("ROLE     " .. string.upper(tostring(player:GetAttribute("Role") or "CITIZEN")), 76, function() end, COLORS.gold)
				makeAction("LEVEL     " .. tostring(player:GetAttribute("Level") or 1), 134, function() end)
				makeAction("EXPERIENCE     " .. tostring(player:GetAttribute("XP") or 0) .. " XP", 192, function() end)
				makeAction("VEHICLE     " .. tostring(player:GetAttribute("EquippedVehicle") or "Compact"), 250, function() end)
			elseif app.label == "CONTACTS" then
				currentPage = "Contacts"
				clearContent()
				makePageTitle("City Contacts", "Players currently in this server")
				local list = make("ScrollingFrame", {
					Position = UDim2.fromOffset(0, 68),
					Size = UDim2.new(1, 0, 1, -68),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ScrollBarThickness = 3,
					CanvasSize = UDim2.fromOffset(0, 0),
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
				}, content)
				make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.Name }, list)
				local online = Players:GetPlayers()
				table.sort(online, function(a, b) return a.DisplayName:lower() < b.DisplayName:lower() end)
				for _, other in ipairs(online) do
					local entry = make("Frame", {
						Size = UDim2.new(1, -6, 0, 48),
						BackgroundColor3 = COLORS.card,
					}, list)
					corner(entry, 11)
					make("TextLabel", {
						BackgroundTransparency = 1,
						Position = UDim2.fromOffset(12, 3),
						Size = UDim2.new(1, -20, 0, 22),
						Text = other.DisplayName,
						TextColor3 = COLORS.text,
						TextSize = 12,
						Font = Enum.Font.GothamMedium,
						TextXAlignment = Enum.TextXAlignment.Left,
					}, entry)
					make("TextLabel", {
						BackgroundTransparency = 1,
						Position = UDim2.fromOffset(12, 24),
						Size = UDim2.new(1, -20, 0, 18),
						Text = "@" .. other.Name .. (other == player and "  •  YOU" or ""),
						TextColor3 = COLORS.muted,
						TextSize = 10,
						Font = Enum.Font.Gotham,
						TextXAlignment = Enum.TextXAlignment.Left,
					}, entry)
				end
			elseif app.label == "EMERGENCY" then
				showEmergencyPage()
			elseif app.label == "CITY INFO" then
				currentPage = "City Info"
				clearContent()
				makePageTitle("City Services", "Useful places around Rancakara")
				makeAction("CITY BANK  •  ATM deposits & withdrawals", 76, function() end, COLORS.gold)
				makeAction("GENERAL HOSPITAL  •  Medical treatment", 134, function() end, COLORS.green)
				makeAction("POLICE PRECINCT  •  Custody & public safety", 192, function() end)
				makeAction("GAS STATIONS  •  Vehicle refuelling", 250, function() end)
			end
		end)
	end
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(2, 318),
		Size = UDim2.new(1, -4, 0, 42),
		Text = "Stay connected to life in the city.",
		TextColor3 = COLORS.muted,
		TextSize = 11,
		Font = Enum.Font.Gotham,
		TextWrapped = true,
	}, content)
end

local function refreshWalletIfOpen()
	if currentPage ~= "Wallet" then return end
	clearContent()
	makePageTitle("My Wallet", "Your live account balances")
	makeAction("CASH ON HAND     " .. money(player:GetAttribute("Cash")), 76, function() end, COLORS.green)
	makeAction("BANK ACCOUNT     " .. money(player:GetAttribute("BankBalance")), 134, function() end, COLORS.gold)
	make("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(4, 202),
		Size = UDim2.new(1, -8, 0, 48),
		Text = "Deposits and withdrawals are completed securely at City Bank ATMs.",
		TextColor3 = COLORS.muted,
		TextSize = 11,
		Font = Enum.Font.Gotham,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, content)
end

local function updateScale()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local viewport = camera.ViewportSize
	if viewport.X <= 0 or viewport.Y <= 0 then return end
	scale.Scale = math.clamp(math.min(viewport.X / 420, viewport.Y / 650), 0.72, 1)
end

phoneButton.Activated:Connect(function()
	shell.Visible = not shell.Visible
	if shell.Visible then showHome() end
end)
closeButton.Activated:Connect(function() shell.Visible = false end)

player:GetAttributeChangedSignal("Cash"):Connect(refreshWalletIfOpen)
player:GetAttributeChangedSignal("BankBalance"):Connect(refreshWalletIfOpen)
player:GetAttributeChangedSignal("Role"):Connect(function()
	if currentPage == "Profile" and shell.Visible then
		clearContent()
		makePageTitle("Player Profile", "Your current city identity")
		makeAction("ROLE     " .. string.upper(tostring(player:GetAttribute("Role") or "CITIZEN")), 76, function() end, COLORS.gold)
		makeAction("LEVEL     " .. tostring(player:GetAttribute("Level") or 1), 134, function() end)
		makeAction("EXPERIENCE     " .. tostring(player:GetAttribute("XP") or 0) .. " XP", 192, function() end)
		makeAction("VEHICLE     " .. tostring(player:GetAttribute("EquippedVehicle") or "Compact"), 250, function() end)
	end
end)

player:GetAttributeChangedSignal("ToggleJobsUI"):Connect(function()
	if player:GetAttribute("ToggleJobsUI") == true then shell.Visible = false end
end)

Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(updateScale)
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end
updateScale()

-- Keyboard shortcut for PC testing; mobile players use the on-screen PHONE button.
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.P then
		shell.Visible = not shell.Visible
		if shell.Visible then showHome() end
	end
end)

print("[SmartphoneController] City smartphone ready.")
