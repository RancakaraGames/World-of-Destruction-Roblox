--!strict
-- MedicalService: hospital treatment and player-to-player paramedic care.
-- All healing, role checks, proximity checks, and wallet debits are server-owned.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local notification = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notification")
local spendCash = ServerStorage:WaitForChild("SpendCashFunction", 20)

local HOSPITAL_COST = 150
local MAX_DISTANCE = 12
local TREATMENT_COOLDOWN = 8
local lastTreatmentAt: {[number]: number} = {}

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

local function getLivingOnFoot(player: Player): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then return nil, nil end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") or humanoid.SeatPart then
		return nil, nil
	end
	return humanoid, root
end

local function canTreat(player: Player): boolean
	local now = os.clock()
	if now - (lastTreatmentAt[player.UserId] or 0) < TREATMENT_COOLDOWN then
		notify(player, "MEDICAL", "Please wait before requesting another treatment.", "Warning")
		return false
	end
	return true
end

local function bindReception(instance: Instance)
	if not instance:IsA("BasePart") then return end
	local prompt = instance:FindFirstChild("HospitalTreatmentPrompt")
	if not prompt or not prompt:IsA("ProximityPrompt") then return end
	prompt.Triggered:Connect(function(player: Player)
		if player:GetAttribute("DataLoaded") ~= true then return end
		local humanoid, root = getLivingOnFoot(player)
		if not humanoid or not root then
			notify(player, "HOSPITAL", "Exit your vehicle before checking in.", "Warning")
			return
		end
		if (root.Position - instance.Position).Magnitude > MAX_DISTANCE then return end
		if humanoid.Health >= humanoid.MaxHealth then
			notify(player, "HOSPITAL", "You are already in good health.")
			return
		end
		if not canTreat(player) then return end
		if not (spendCash and spendCash:IsA("BindableFunction")) then
			notify(player, "HOSPITAL", "Payment service is unavailable.", "Warning")
			return
		end
		local ok, paid = pcall(function()
			return (spendCash :: BindableFunction):Invoke(player, HOSPITAL_COST, "Hospital treatment")
		end)
		if not ok or paid ~= true then
			notify(player, "HOSPITAL", "You need $150 wallet cash for treatment.", "Warning")
			return
		end
		humanoid.Health = humanoid.MaxHealth
		lastTreatmentAt[player.UserId] = os.clock()
		notify(player, "TREATMENT COMPLETE", "Medical staff restored your health. -$150.", "Success")
	end)
end

local function bindPatient(target: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then return end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ParamedicTreatmentPrompt"
	prompt.ActionText = "Treat Patient"
	prompt.ObjectText = target.DisplayName
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 1.5
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	prompt.Triggered:Connect(function(paramedic: Player)
		if paramedic == target then return end
		if paramedic.Parent ~= Players or paramedic:GetAttribute("DataLoaded") ~= true
			or paramedic:GetAttribute("Role") ~= "Paramedic" then
			notify(paramedic, "EMS ACCESS ONLY", "Choose the Paramedic role to treat other players.", "Warning")
			return
		end
		local medicHumanoid, medicRoot = getLivingOnFoot(paramedic)
		local patientHumanoid, patientRoot = getLivingOnFoot(target)
		if not medicHumanoid or not medicRoot or not patientHumanoid or not patientRoot then
			notify(paramedic, "EMS", "Both players must be alive and on foot.", "Warning")
			return
		end
		if (medicRoot.Position - patientRoot.Position).Magnitude > MAX_DISTANCE then return end
		if patientHumanoid.Health >= patientHumanoid.MaxHealth then
			notify(paramedic, "EMS", "This person does not need treatment.")
			return
		end
		if not canTreat(paramedic) then return end
		local before = patientHumanoid.Health
		patientHumanoid.Health = math.min(patientHumanoid.MaxHealth, before + math.max(35, patientHumanoid.MaxHealth * 0.5))
		lastTreatmentAt[paramedic.UserId] = os.clock()
		notify(target, "PARAMEDIC", paramedic.DisplayName .. " treated your injuries.", "Success")
		notify(paramedic, "PATIENT TREATED", "Medical treatment delivered successfully.", "Success")
	end)
end

CollectionService:GetInstanceAddedSignal("RoleplayHospitalReception"):Connect(bindReception)
for _, instance in ipairs(CollectionService:GetTagged("RoleplayHospitalReception")) do bindReception(instance) end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character) task.spawn(bindPatient, player, character) end)
	if player.Character then task.spawn(bindPatient, player, player.Character) end
end)
for _, player in ipairs(Players:GetPlayers()) do
	if player.Character then task.spawn(bindPatient, player, player.Character) end
	player.CharacterAdded:Connect(function(character) task.spawn(bindPatient, player, character) end)
end

Players.PlayerRemoving:Connect(function(player) lastTreatmentAt[player.UserId] = nil end)
print("[MedicalService] Hospital check-in and role-gated paramedic treatment are ready.")
