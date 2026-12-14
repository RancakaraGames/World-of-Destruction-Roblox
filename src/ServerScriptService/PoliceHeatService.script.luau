--!strict
-- PoliceHeatService: grounded, server-validated player-to-player police roleplay.
-- No AI pursuit waves, arcade wanted stars, or automatic police combat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local notification = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notification")
local spendCash = ServerStorage:WaitForChild("SpendCashFunction", 20)

local INTERACTION_DISTANCE = 12
local CITATION_AMOUNT = 250
local CITATION_COOLDOWN = 25
local lastCitationAt: {[number]: number} = {}

type DetainedState = {
	walkSpeed: number,
	jumpPower: number,
	jumpHeight: number,
	autoRotate: boolean,
	officerUserId: number,
}
local detainedStates: {[number]: DetainedState} = {}

local function notify(player: Player, title: string, message: string, category: string?)
	if notification:IsA("RemoteEvent") then
		(notification :: RemoteEvent):FireClient(player, {
			Title = title,
			Message = message,
			Category = category or "Info",
			Duration = 4,
		})
	end
end

local function getLivingCharacter(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	if not character then return nil, nil, nil end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return character, nil, nil
	end
	return character, humanoid, root
end

local function releaseTarget(target: Player, messageOfficer: boolean?)
	local state = detainedStates[target.UserId]
	if not state then return end
	local _, humanoid = getLivingCharacter(target)
	if humanoid then
		humanoid.WalkSpeed = state.walkSpeed
		humanoid.JumpPower = state.jumpPower
		humanoid.JumpHeight = state.jumpHeight
		humanoid.AutoRotate = state.autoRotate
		humanoid.Jump = false
	end
	target:SetAttribute("IsDetained", false)
	target:SetAttribute("DetainedByUserId", nil)
	detainedStates[target.UserId] = nil
	notify(target, "POLICE", "You have been released.", "Success")
	if messageOfficer then
		local officer = Players:GetPlayerByUserId(state.officerUserId)
		if officer then notify(officer, "POLICE", "Detained person released.", "Success") end
	end
end

local function bindPlayerCharacter(target: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	local actions = {
		{ name = "PoliceDetainPrompt", action = "Detain", key = Enum.KeyCode.E, gamepad = Enum.KeyCode.ButtonX, hold = 1.0, kind = "Detain" },
		{ name = "PoliceReleasePrompt", action = "Release", key = Enum.KeyCode.R, gamepad = Enum.KeyCode.ButtonY, hold = 0.5, kind = "Release" },
		{ name = "PoliceCitationPrompt", action = "Issue $250 Citation", key = Enum.KeyCode.T, gamepad = Enum.KeyCode.ButtonB, hold = 1.2, kind = "Citation" },
	}
	for _, spec in ipairs(actions) do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = spec.name
		prompt.ActionText = spec.action
		prompt.ObjectText = target.DisplayName
		prompt.KeyboardKeyCode = spec.key
		prompt.GamepadKeyCode = spec.gamepad
		prompt.HoldDuration = spec.hold
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("PoliceAction", spec.kind)
		prompt.Parent = root
		prompt.Triggered:Connect(function(officer: Player)
			if officer == target then return end
			if officer.Parent ~= Players or officer:GetAttribute("DataLoaded") ~= true or officer:GetAttribute("Role") ~= "Police Officer" then
				notify(officer, "POLICE ACCESS ONLY", "Choose the Police Officer role to use these interactions.", "Warning")
				return
			end
			local _, officerHumanoid, officerRoot = getLivingCharacter(officer)
			local _, targetHumanoid, targetRoot = getLivingCharacter(target)
			if not officerHumanoid or not officerRoot or officerHumanoid.SeatPart then
				notify(officer, "POLICE", "Exit your vehicle and remain on foot.", "Warning")
				return
			end
			if not targetHumanoid or not targetRoot or targetHumanoid.SeatPart then
				notify(officer, "POLICE", "The person must be alive and on foot.", "Warning")
				return
			end
			if (officerRoot.Position - targetRoot.Position).Magnitude > INTERACTION_DISTANCE then return end

			local action = prompt:GetAttribute("PoliceAction")
			if action == "Detain" then
				if detainedStates[target.UserId] then
					notify(officer, "POLICE", "This person is already detained.", "Warning")
					return
				end
				detainedStates[target.UserId] = {
					walkSpeed = targetHumanoid.WalkSpeed,
					jumpPower = targetHumanoid.JumpPower,
					jumpHeight = targetHumanoid.JumpHeight,
					autoRotate = targetHumanoid.AutoRotate,
					officerUserId = officer.UserId,
				}
				target:SetAttribute("IsDetained", true)
				target:SetAttribute("DetainedByUserId", officer.UserId)
				targetHumanoid.WalkSpeed = 0
				targetHumanoid.JumpPower = 0
				targetHumanoid.JumpHeight = 0
				targetHumanoid.AutoRotate = false
				targetHumanoid.Jump = false
				notify(target, "POLICE", "You have been detained. Follow officer instructions.", "Warning")
				notify(officer, "POLICE", "Person detained. Use Release when finished.", "Success")
			elseif action == "Release" then
				if not detainedStates[target.UserId] then
					notify(officer, "POLICE", "This person is not detained.", "Warning")
					return
				end
				releaseTarget(target, true)
			elseif action == "Citation" then
				local now = os.clock()
				if now - (lastCitationAt[target.UserId] or 0) < CITATION_COOLDOWN then
					notify(officer, "POLICE", "A citation was issued to this person recently.", "Warning")
					return
				end
				if not (spendCash and spendCash:IsA("BindableFunction")) then
					notify(officer, "POLICE", "Citation payment is unavailable.", "Warning")
					return
				end
				local ok, paid = pcall(function()
					return (spendCash :: BindableFunction):Invoke(target, CITATION_AMOUNT, "Police citation")
				end)
				if not ok or paid ~= true then
					notify(officer, "CITATION FAILED", "The person does not have enough wallet cash.", "Warning")
					return
				end
				lastCitationAt[target.UserId] = now
				notify(target, "TRAFFIC CITATION", "A $" .. tostring(CITATION_AMOUNT) .. " citation was issued by " .. officer.DisplayName .. ".", "Warning")
				notify(officer, "CITATION ISSUED", "$" .. tostring(CITATION_AMOUNT) .. " fine collected.", "Success")
			end
		end)
	end

	humanoid.Died:Connect(function()
		if detainedStates[target.UserId] then
			detainedStates[target.UserId] = nil
			target:SetAttribute("IsDetained", false)
			target:SetAttribute("DetainedByUserId", nil)
		end
	end)
end

local function initializePlayer(player: Player)
	player:SetAttribute("PoliceHeat", 0)
	player:SetAttribute("WantedStars", 0)
	player:SetAttribute("PolicePursuitActive", false)
	player:SetAttribute("IsDetained", false)
	player.CharacterAdded:Connect(function(character)
		if detainedStates[player.UserId] then
			detainedStates[player.UserId] = nil
			player:SetAttribute("IsDetained", false)
			player:SetAttribute("DetainedByUserId", nil)
		end
		task.spawn(bindPlayerCharacter, player, character)
	end)
	if player.Character then task.spawn(bindPlayerCharacter, player, player.Character) end
end

Players.PlayerAdded:Connect(initializePlayer)
for _, player in ipairs(Players:GetPlayers()) do initializePlayer(player) end

Players.PlayerRemoving:Connect(function(player)
	releaseTarget(player, false)
	lastCitationAt[player.UserId] = nil
	for _, target in ipairs(Players:GetPlayers()) do
		local state = detainedStates[target.UserId]
		if state and state.officerUserId == player.UserId then
			releaseTarget(target, false)
		end
	end
end)

print("[RoleplayPoliceService] On-foot detain, release, and citation interactions are ready.")
