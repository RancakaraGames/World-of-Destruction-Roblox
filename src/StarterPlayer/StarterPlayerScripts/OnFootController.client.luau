--!strict
--[[
	OnFootController.client.luau
	Enhanced on-foot character movement & vehicle interaction controller
	for Rancakara City RP (Rancakara City).

	Features (inspired by OnFootController.swift & HeroCharacter.swift):
	  - Smooth Sprint (LeftShift / L3 / Touch) with speed ramp & subtle FOV boost
	  - Quick Enter nearby vehicle (F / ButtonY); E remains reserved for world interactions
	  - Request personal vehicle delivery (V / DPadUp); remain on foot until entering manually
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer

--------------------------------------------------------------------------------
-- Tuning Constants
--------------------------------------------------------------------------------
local WALK_SPEED = 18
local SPRINT_SPEED = 30
local ACCEL_RATE = 48
local DECEL_RATE = 64

-- Vehicle requests deliver a car beside the player; entering always requires a separate interaction.
local SUMMON_COOLDOWN = 1.5
local ENTER_VEHICLE_RANGE = 22

local BASE_FOV = 70
local SPRINT_FOV = 77

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------
local isSprinting = false
local currentTargetSpeed = WALK_SPEED
local smoothedSpeed = WALK_SPEED

local lastSummonAt = 0

local function getRemoteEvent(name: string): RemoteEvent?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local r = remotes:FindFirstChild(name)
		if r and r:IsA("RemoteEvent") then
			return r
		end
	end
	local root = ReplicatedStorage:FindFirstChild(name)
	if root and root:IsA("RemoteEvent") then
		return root
	end
	return nil
end

local function isPlayerSeated(): boolean
	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return (hum ~= nil and (hum.SeatPart ~= nil or hum.Sit == true))
end

local function isUiModalBlockingAction(): boolean
	if localPlayer:GetAttribute("UIModalOpen") == true or localPlayer:GetAttribute("HomeMenuActive") == true then
		return true
	end
	local lastClosed = tonumber(localPlayer:GetAttribute("LastModalClosedAt")) or 0
	if (os.clock() - lastClosed) < 0.22 then
		return true
	end
	local pGui = localPlayer:FindFirstChild("PlayerGui")
	if pGui then
		for _, modalName in ipairs({
			"HomeMenuOverlay",
			"SettingsModal",
			"GrandFinaleVictoryModal",
			"SpeedShopModal",
			"CreatorModal",
			"ModalBackdrop",
		}) do
			local found = pGui:FindFirstChild(modalName, true)
			if found and found:IsA("GuiObject") and found.Visible then
				return true
			end
		end
	end
	return false
end

--------------------------------------------------------------------------------
-- Actions: enter a nearby vehicle or summon the player's personal vehicle.
local function findNearestVehicle(origin: Vector3): Model?
	local bestModel: Model? = nil
	local bestDist = ENTER_VEHICLE_RANGE

	for _, veh in ipairs(CollectionService:GetTagged("Vehicle")) do
		if veh:IsA("Model") then
			local seat = veh:FindFirstChild("DriveSeat") :: VehicleSeat?
			local primary = seat or veh.PrimaryPart
			if primary then
				local dist = (primary.Position - origin).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestModel = veh
				end
			end
		end
	end

	return bestModel
end

local function tryEnterOrHijackNearestVehicle()
	if isPlayerSeated() or isUiModalBlockingAction() then
		return
	end
	local now = os.clock()
	local sharedLast = tonumber(localPlayer:GetAttribute("LastVehicleEnterExitAt")) or 0
	if (now - sharedLast) < 0.35 then
		return
	end
	localPlayer:SetAttribute("LastVehicleEnterExitAt", now)

	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end

	local nearest = findNearestVehicle(hrp.Position)
	if nearest then
		local enterRemote = getRemoteEvent("EnterNearestVehicle")
		if enterRemote then
			enterRemote:FireServer(nearest)
		end
	end
end

local function trySummonPersonalVehicle()
	if isUiModalBlockingAction() then
		return
	end
	local now = os.clock()
	local sharedLast = tonumber(localPlayer:GetAttribute("LastVehicleSummonAt")) or 0
	if (now - lastSummonAt) < SUMMON_COOLDOWN or (now - sharedLast) < 1.0 then
		return
	end
	lastSummonAt = now
	localPlayer:SetAttribute("LastVehicleSummonAt", now)

	local summonRemote = getRemoteEvent("SummonVehicle") or getRemoteEvent("SpawnVehicle")
	if summonRemote then
		-- Deliver the vehicle nearby; the player must walk to it and enter manually.
		summonRemote:FireServer(nil, false)
	end
end

--------------------------------------------------------------------------------
-- Input Bindings (Touch flag false so default grey buttons never clutter iPad)
--------------------------------------------------------------------------------
local function bindOnFootActions()
	-- Sprint (LeftShift / ButtonL3 / ButtonL2)
	ContextActionService:BindAction("OnFootSprint", function(_, state: Enum.UserInputState)
		if isPlayerSeated() then
			isSprinting = false
			return Enum.ContextActionResult.Pass
		end
		isSprinting = (state == Enum.UserInputState.Begin)
		localPlayer:SetAttribute("IsSprinting", isSprinting)
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3, Enum.KeyCode.ButtonL2)

	-- GTA-style vehicle entry (F / ButtonY / ButtonX); E is reserved for ProximityPrompt interactions
	ContextActionService:BindAction("OnFootEnterVehicle", function(_, state: Enum.UserInputState)
		if isPlayerSeated() or isUiModalBlockingAction() then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			tryEnterOrHijackNearestVehicle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonX)

	-- Quick-Summon Personal Vehicle (V / DPadUp)
	ContextActionService:BindAction("OnFootSummonVehicle", function(_, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin and not isUiModalBlockingAction() then
			trySummonPersonalVehicle()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.V, Enum.KeyCode.DPadUp)
end

-- Character Setup & Per-Frame Movement Smoothing
--------------------------------------------------------------------------------
local function setupCharacter(character: Model)
	local hum = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end

	if localPlayer:GetAttribute("IsDetained") == true then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
		smoothedSpeed = 0
	else
		hum.WalkSpeed = WALK_SPEED
		smoothedSpeed = WALK_SPEED
	end
end

if localPlayer.Character then
	task.spawn(setupCharacter, localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(setupCharacter)
bindOnFootActions()

RunService.RenderStepped:Connect(function(dt: number)
	if dt <= 0 or dt > 0.15 then
		return
	end
	if isPlayerSeated() then
		return
	end

	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not hrp or hum.Health <= 0 then
		return
	end
	if localPlayer:GetAttribute("IsDetained") == true then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
		hum.Jump = false
		smoothedSpeed = 0
		isSprinting = false
		localPlayer:SetAttribute("IsSprinting", false)
		return
	end

	-- Smooth acceleration/deceleration between Walk and Sprint (Keyboard LeftShift, Gamepad L2/L3, or iPad Touch)
	local kbSprint = not UserInputService:GetFocusedTextBox()
		and (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.RightShift))
	local gamepadSprint = UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL3)
		or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL2)
	if not gamepadSprint then
		local okPad, padState = pcall(function()
			return UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)
		end)
		if okPad and padState then
			for _, stateObj in ipairs(padState) do
				if stateObj.KeyCode == Enum.KeyCode.ButtonL2 and stateObj.Position.Z > 0.25 then
					gamepadSprint = true
					break
				end
			end
		end
	end
	local touchSprint = (localPlayer:GetAttribute("TouchSprint") == true)
		or (localPlayer:GetAttribute("TouchNitro") == true)

	isSprinting = kbSprint or gamepadSprint or touchSprint
	localPlayer:SetAttribute("IsSprinting", isSprinting)

	local moving = hum.MoveDirection.Magnitude > 0.05
	currentTargetSpeed = if (isSprinting and moving) then SPRINT_SPEED else WALK_SPEED

	if smoothedSpeed < currentTargetSpeed then
		smoothedSpeed = math.min(currentTargetSpeed, smoothedSpeed + ACCEL_RATE * dt)
	else
		smoothedSpeed = math.max(currentTargetSpeed, smoothedSpeed - DECEL_RATE * dt)
	end

	hum.WalkSpeed = smoothedSpeed

	-- Subtle FOV widening while sprinting on foot
	local cam = Workspace.CurrentCamera
	if cam then
		local targetFov = if (isSprinting and moving) then SPRINT_FOV else BASE_FOV
		cam.FieldOfView = cam.FieldOfView + (targetFov - cam.FieldOfView) * math.min(1, dt * 8)
	end
end)
