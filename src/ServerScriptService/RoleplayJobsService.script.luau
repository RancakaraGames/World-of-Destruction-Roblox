--!strict
-- RoleplayJobsService.script.luau
-- Lightweight server-owned RP jobs. Job characters exist only during an active shift.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local SpawnPlayerVehicleEvent = ServerStorage:WaitForChild("SpawnPlayerVehicleEvent", 20)

local function ensureFolder(parent: Instance, name: string): Folder
	local found = parent:FindFirstChild(name)
	if found and found:IsA("Folder") then return found end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function ensureRemote(parent: Instance, name: string): RemoteEvent
	local found = parent:FindFirstChild(name)
	if found and found:IsA("RemoteEvent") then return found end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = parent
	return remote
end

local remotes = ensureFolder(ReplicatedStorage, "Remotes")
local SelectRole = ensureRemote(remotes, "SelectRole")
local StartRoleJob = ensureRemote(remotes, "StartRoleJob")
local StopRoleJob = ensureRemote(remotes, "StopRoleJob")
local CompleteRoleJob = ensureRemote(remotes, "CompleteRoleJob")
local markerRoot = ensureFolder(Workspace, "ActiveRoleplayJobs")

-- Server-only bridge: emergency dispatch hands an accepted caller location to the active EMS shift.
local emergencyPatientPickupEvent = ServerStorage:FindFirstChild("EmergencyPatientPickupEvent")
if not (emergencyPatientPickupEvent and emergencyPatientPickupEvent:IsA("BindableEvent")) then
	local created = Instance.new("BindableEvent")
	created.Name = "EmergencyPatientPickupEvent"
	created.Parent = ServerStorage
	emergencyPatientPickupEvent = created
end

-- The economy service connects to this shared server-only BindableEvent.
local addCashEvent = ServerStorage:WaitForChild("AddCashEvent", 15)
if not (addCashEvent and addCashEvent:IsA("BindableEvent")) then
	local existing = ServerStorage:FindFirstChild("AddCashEvent")
	if existing and existing:IsA("BindableEvent") then
		addCashEvent = existing
	else
		local created = Instance.new("BindableEvent")
		created.Name = "AddCashEvent"
		created.Parent = ServerStorage
		addCashEvent = created
	end
end

-- Progression receives XP only after the server validates and completes a job.
local awardXPEvent = ServerStorage:FindFirstChild("AwardXPEvent")
if not (awardXPEvent and awardXPEvent:IsA("BindableEvent")) then
	local created = Instance.new("BindableEvent")
	created.Name = "AwardXPEvent"
	created.Parent = ServerStorage
	awardXPEvent = created
end

-- Wait briefly for the city builder to publish its landmark positions.
local readyDeadline = os.clock() + 30
while Workspace:GetAttribute("RancakaraCityReady") ~= true and os.clock() < readyDeadline do
	task.wait(0.25)
end
local cityRoot = Workspace:FindFirstChild("RancakaraCity")
local function landmark(attributeName: string, fallback: Vector3): Vector3
	if cityRoot then
		local value = cityRoot:GetAttribute(attributeName)
		if typeof(value) == "Vector3" then return value end
	end
	return fallback
end

type JobPoint = { name: string, position: Vector3, action: string, object: string }
type JobState = {
	active: boolean,
	stage: number,
	checkpoint: number,
	target: Vector3?,
	targetName: string,
	marker: Instance?,
	actor: Instance?,
	serviceVehicle: Model?,
	completing: boolean,
}

local allowedRoles = {
	Citizen = true,
	Mechanic = true,
	["Police Officer"] = true,
	Paramedic = true,
	["Delivery Driver"] = true,
}

local cityPlaza = landmark("CityPlazaPos", Vector3.new(-36, 0, 18))
local bankDistrict = landmark("WallStreetBankPos", Vector3.new(180, 0, 0))
local university = landmark("UniversityPos", Vector3.new(-360, 0, 0))
local hospital = landmark("HospitalPos", Vector3.new(-180, 0, -180))
local harbor = landmark("HarborPortPos", Vector3.new(720, 0, 0))
local centralPark = landmark("CentralParkMonumentPos", Vector3.new(-180, 0, 180))

local routes: { [string]: { JobPoint } } = {
	Paramedic = {
		{ name = "Emergency call • City Plaza", position = cityPlaza, action = "Load patient", object = "Emergency patient" },
		{ name = "Return to medical center • Hospital", position = hospital, action = "Check in patient", object = "Medical center" },
	},
	Mechanic = {
		{ name = "Workshop inspection • Downtown", position = cityPlaza, action = "Inspect workshop", object = "Mechanic job" },
		{ name = "Parts collection • Bank District", position = bankDistrict, action = "Collect repair parts", object = "Auto parts" },
	},
	["Delivery Driver"] = {
		{ name = "Collect cargo • Harbor", position = harbor, action = "Collect package", object = "Delivery cargo" },
		{ name = "Deliver cargo • University District", position = university, action = "Deliver package", object = "Delivery address" },
	},
	["Police Officer"] = {
		{ name = "Patrol checkpoint • Downtown", position = cityPlaza, action = "Check patrol point", object = "Police checkpoint" },
		{ name = "Patrol checkpoint • Bank District", position = bankDistrict, action = "Check patrol point", object = "Police checkpoint" },
		{ name = "Patrol checkpoint • Central Park", position = centralPark, action = "Check patrol point", object = "Police checkpoint" },
	},
}

local rewards = { Mechanic = 350, Paramedic = 450, ["Delivery Driver"] = 300, ["Police Officer"] = 250 }
local xpRewards = { Mechanic = 120, Paramedic = 180, ["Delivery Driver"] = 120, ["Police Officer"] = 100 }
local states: { [number]: JobState } = {}

local function sendMessage(player: Player, value: string)
	player:SetAttribute("JobMessage", value)
end

local function pay(player: Player, amount: number, reason: string)
	if addCashEvent and addCashEvent:IsA("BindableEvent") then
		addCashEvent:Fire(player, amount, reason)
	end
end

local function awardJobXP(player: Player, role: string)
	if awardXPEvent and awardXPEvent:IsA("BindableEvent") then
		awardXPEvent:Fire(player, xpRewards[role] or 100, "RoleplayJob:" .. role)
	end
end

local function removeInstance(instance: Instance?)
	if instance then instance:Destroy() end
end

local function removeJobMarker(state: JobState)
	removeInstance(state.marker)
	state.marker = nil
end

local function removeJobObjects(state: JobState)
	removeJobMarker(state)
	removeInstance(state.actor)
	state.actor = nil
	if state.serviceVehicle and state.serviceVehicle.Parent then
		local serviceVehicle = state.serviceVehicle
		serviceVehicle:SetAttribute("ServiceVehicle", false)
		serviceVehicle:SetAttribute("EmergencyLightsOn", false)
		serviceVehicle:SetAttribute("VehicleType", "SUV")
		serviceVehicle:SetAttribute("DisplayName", "TITAN 4x4")
		for _, name in ipairs({ "EMS_LightbarRed", "EMS_LightbarBlue", "EMS_RedCrossLeft", "EMS_RedCrossRight" }) do
			local equipment = serviceVehicle:FindFirstChild(name)
			if equipment then equipment:Destroy() end
		end
	end
	state.serviceVehicle = nil
end

-- Static, low-part-count character; no Humanoid, pathfinding, or background AI.
local function spawnJobCharacter(player: Player, role: string, point: JobPoint): Model
	local model = Instance.new("Model")
	model.Name = "ActivePatient_" .. tostring(player.UserId)
	local base = point.position
	local skin = Color3.fromRGB(202, 158, 122)
	local clothing = Color3.fromRGB(224, 230, 238)

	local function part(name: string, size: Vector3, offset: Vector3, color: Color3, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Position = base + offset
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		if shape then p.Shape = shape end
		p.Parent = model
		return p
	end

	part("Torso", Vector3.new(1.35, 1.65, 0.72), Vector3.new(0, 2.25, 0), clothing, nil)
	part("Head", Vector3.new(0.9, 0.9, 0.9), Vector3.new(0, 3.55, 0), skin, Enum.PartType.Ball)
	part("LeftArm", Vector3.new(0.38, 1.45, 0.42), Vector3.new(-0.9, 2.25, 0), clothing, nil)
	part("RightArm", Vector3.new(0.38, 1.45, 0.42), Vector3.new(0.9, 2.25, 0), clothing, nil)
	part("LeftLeg", Vector3.new(0.48, 1.35, 0.5), Vector3.new(-0.34, 0.85, 0), Color3.fromRGB(38, 42, 52), nil)
	part("RightLeg", Vector3.new(0.48, 1.35, 0.5), Vector3.new(0.34, 0.85, 0), Color3.fromRGB(38, 42, 52), nil)

	local root = Instance.new("Part")
	root.Name = "VisualRoot"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Position = base + Vector3.new(0, 2, 0)
	root.Parent = model
	model.PrimaryPart = root

	-- Join the lightweight visual body to its invisible root; no Humanoid or AI.
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = descendant
			weld.Parent = root
		end
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "JobCharacterLabel"
	billboard.Size = UDim2.fromOffset(150, 34)
	billboard.StudsOffset = Vector3.new(0, 2.7, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 90
	billboard.Parent = root
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 0.25
	label.BackgroundColor3 = Color3.fromRGB(20, 27, 38)
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = "PATIENT"
	label.Parent = billboard

	model.Parent = markerRoot
	return model
end

local function attachPatientToAmbulance(player: Player, actor: Instance): (boolean, string)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seatPart = humanoid and humanoid.SeatPart
	if not seatPart or seatPart.Name ~= "DriveSeat" then
		return false, "Enter your personal vehicle and sit in the driver seat before loading the patient."
	end

	local vehicle = seatPart:FindFirstAncestorOfClass("Model")
	local chassis = vehicle and (vehicle.PrimaryPart or vehicle:FindFirstChild("Chassis"))
	if not vehicle or not chassis or not chassis:IsA("BasePart") then
		return false, "Your medical vehicle could not be found. Try again."
	end
	if tonumber(vehicle:GetAttribute("OwnerUserId")) ~= player.UserId
		or vehicle:GetAttribute("ServiceVehicle") ~= true then
		return false, "Use the assigned Rancakara EMS ambulance for patient transport."
	end

	local patientModel = actor :: Model
	local root = patientModel.PrimaryPart
	if not root then return false, "Patient model is unavailable. Restart the shift." end

	-- Temporary medical transport uses the rear cargo area of your personal vehicle until a dedicated ambulance model is added.
	patientModel:PivotTo(chassis.CFrame * CFrame.new(0, 2.0, 4.1))
	for _, descendant in ipairs(patientModel:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = false
			descendant.Massless = true
		end
	end
	local vehicleWeld = Instance.new("WeldConstraint")
	vehicleWeld.Name = "ParamedicPatientVehicleWeld"
	vehicleWeld.Part0 = chassis
	vehicleWeld.Part1 = root
	vehicleWeld.Parent = root
	return true, "Patient loaded. Drive back to the medical center."
end

local function addAmbulancePart(vehicle: Model, chassis: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = chassis.CFrame * offset
	part.Color = color
	part.Material = material
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.Parent = vehicle
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = part
	weld.Parent = part
	return part
end

local function equipAmbulance(vehicle: Model): boolean
	local chassis = vehicle.PrimaryPart or vehicle:FindFirstChild("Chassis")
	if not chassis or not chassis:IsA("BasePart") then return false end
	vehicle:SetAttribute("ServiceVehicle", true)
	vehicle:SetAttribute("EmergencyLightsOn", true)
	vehicle:SetAttribute("DisplayName", "Rancakara EMS Ambulance")
	vehicle:SetAttribute("VehicleType", "Ambulance")
	addAmbulancePart(vehicle, chassis, "EMS_LightbarRed", Vector3.new(1.15, 0.35, 0.55), CFrame.new(-0.7, chassis.Size.Y * 0.5 + 1.25, -0.25), Color3.fromRGB(245, 35, 45), Enum.Material.Neon)
	addAmbulancePart(vehicle, chassis, "EMS_LightbarBlue", Vector3.new(1.15, 0.35, 0.55), CFrame.new(0.7, chassis.Size.Y * 0.5 + 1.25, -0.25), Color3.fromRGB(35, 115, 255), Enum.Material.Neon)
	addAmbulancePart(vehicle, chassis, "EMS_RedCrossLeft", Vector3.new(0.18, 1.15, 1.15), CFrame.new(-chassis.Size.X * 0.52, 0.55, 0), Color3.fromRGB(225, 35, 45), Enum.Material.Neon)
	addAmbulancePart(vehicle, chassis, "EMS_RedCrossRight", Vector3.new(0.18, 1.15, 1.15), CFrame.new(chassis.Size.X * 0.52, 0.55, 0), Color3.fromRGB(225, 35, 45), Enum.Material.Neon)
	task.spawn(function()
		local redOn = true
		while vehicle.Parent and vehicle:GetAttribute("ServiceVehicle") == true do
			local red = vehicle:FindFirstChild("EMS_LightbarRed")
			local blue = vehicle:FindFirstChild("EMS_LightbarBlue")
			if red and red:IsA("BasePart") then red.Transparency = if redOn then 0 else 0.65 end
			if blue and blue:IsA("BasePart") then blue.Transparency = if redOn then 0.65 else 0 end
			redOn = not redOn
			task.wait(0.45)
		end
	end)
	return true
end

local function spawnParamedicAmbulance(player: Player): Model?
	if not (SpawnPlayerVehicleEvent and SpawnPlayerVehicleEvent:IsA("BindableEvent")) then
		sendMessage(player, "Ambulance dispatch is unavailable. Please try again.")
		return nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 0.05 then look = Vector3.new(0, 0, -1) else look = look.Unit end
	local spawnPosition = root.Position + look * 20 + Vector3.new(0, 2.5, 0)
	SpawnPlayerVehicleEvent:Fire(player, "SUV", CFrame.lookAt(spawnPosition, spawnPosition + look), false)
	local vehicles = Workspace:WaitForChild("Vehicles", 8)
	if not vehicles then return nil end
	local deadline = os.clock() + 8
	while os.clock() < deadline do
		for _, vehicle in ipairs(vehicles:GetChildren()) do
			if vehicle:IsA("Model") and tonumber(vehicle:GetAttribute("OwnerUserId")) == player.UserId
				and equipAmbulance(vehicle) then
				return vehicle
			end
		end
		task.wait(0.15)
	end
	return nil
end

local function isPatientSecuredForDelivery(player: Player, actor: Instance?): boolean
	if not actor or not actor:IsA("Model") or not actor.Parent then return false end
	local patientRoot = actor.PrimaryPart
	if not patientRoot then return false end

	local patientWeld = patientRoot:FindFirstChild("ParamedicPatientVehicleWeld")
	if not patientWeld or not patientWeld:IsA("WeldConstraint") then return false end
	local chassis = patientWeld.Part0
	if not chassis or not chassis:IsA("BasePart") then return false end

	local vehicle = chassis:FindFirstAncestorOfClass("Model")
	if not vehicle or not vehicle:IsDescendantOf(Workspace) then return false end
	if tonumber(vehicle:GetAttribute("OwnerUserId")) ~= player.UserId then return false end
	return patientWeld.Part1 == patientRoot
end

local function clearJob(player: Player, state: JobState, message: string)
	local restorePersonalVehicle = state.serviceVehicle ~= nil
	removeJobObjects(state)
	if restorePersonalVehicle and SpawnPlayerVehicleEvent and SpawnPlayerVehicleEvent:IsA("BindableEvent")
		and player.Parent == Players and player:GetAttribute("DataLoaded") == true then
		-- Return the player's saved/equipped vehicle after the EMS-only ambulance is dismissed.
		SpawnPlayerVehicleEvent:Fire(player, nil, nil, false)
	end
	state.active = false
	state.stage = 0
	state.checkpoint = 0
	state.target = nil
	state.targetName = ""
	state.completing = false
	player:SetAttribute("JobActive", false)
	player:SetAttribute("JobTargetName", "")
	player:SetAttribute("JobTargetPosition", nil)
	player:SetAttribute("JobStage", 0)
	sendMessage(player, message)
end

local function setTarget(player: Player, state: JobState, role: string, point: JobPoint)
	removeJobMarker(state)
	state.target = point.position
	state.targetName = point.name
	player:SetAttribute("JobTargetName", point.name)
	player:SetAttribute("JobTargetPosition", point.position)
	player:SetAttribute("JobStage", state.stage)

	local marker = Instance.new("Part")
	marker.Name = "JobCheckpoint_" .. tostring(player.UserId)
	marker.Shape = Enum.PartType.Ball
	marker.Size = Vector3.new(4, 4, 4)
	marker.Position = point.position + Vector3.new(0, 3, 0)
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanTouch = false
	marker.CanQuery = false
	marker.CastShadow = false
	marker.Material = Enum.Material.Neon
	marker.Color = Color3.fromRGB(255, 196, 70)
	marker.Transparency = 0.2
	marker.Parent = markerRoot

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "JobInteraction"
	prompt.ActionText = point.action
	prompt.ObjectText = point.object
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = marker
	state.marker = marker

	if state.stage == 1 and role == "Paramedic" then
		state.actor = spawnJobCharacter(player, role, point)
	end

	prompt.Triggered:Connect(function(triggeringPlayer)
		if triggeringPlayer ~= player or not state.active or state.marker ~= marker or state.completing then return end
		if player:GetAttribute("DataLoaded") ~= true or player:GetAttribute("Role") ~= role then
			clearJob(player, state, "Your role or player data changed. Start the shift again.")
			return
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then return end
		if (root.Position - marker.Position).Magnitude > 16 then return end

		if role == "Paramedic" and state.stage == 1 then
			if not state.actor then
				sendMessage(player, "Patient is missing. Cancel and restart the paramedic shift.")
				return
			end
			local attached, message = attachPatientToAmbulance(player, state.actor)
			if not attached then
				sendMessage(player, message)
				return
			end
			state.stage = 2
			sendMessage(player, message)
			setTarget(player, state, role, routes[role][2])
			return
		end

		if role == "Police Officer" then
			state.stage += 1
			if state.checkpoint >= #routes[role] then
				-- Pay only after the player has visited all three distinct patrol points.
				state.completing = true
				pay(player, rewards[role], "PolicePatrol")
				awardJobXP(player, role)
				state.checkpoint = 1
				state.completing = false
				sendMessage(player, "Full patrol circuit complete. +$" .. tostring(rewards[role]) .. ". Begin the next circuit.")
			else
				state.checkpoint += 1
				sendMessage(player, "Checkpoint verified. Continue your patrol.")
			end
			setTarget(player, state, role, routes[role][state.checkpoint])
			return
		end

		if state.stage < #routes[role] then
			state.stage += 1
			sendMessage(player, "Good work. Continue to the next stop.")
			setTarget(player, state, role, routes[role][state.stage])
		else
			if role == "Paramedic" and not isPatientSecuredForDelivery(player, state.actor) then
				sendMessage(player, "Patient transport could not be verified. Return to the emergency pickup and load the patient again.")
				return
			end
			local amount = rewards[role] or 0
			state.completing = true
			pay(player, amount, role:gsub(" ", "") .. "Job")
			awardJobXP(player, role)
			clearJob(player, state, "Shift completed. +$" .. tostring(amount) .. ". Start another shift when ready.")
		end
	end)
end

(emergencyPatientPickupEvent :: BindableEvent).Event:Connect(function(paramedic: Player, caller: Player, position: Vector3, description: string)
	if paramedic.Parent ~= Players or caller.Parent ~= Players or typeof(position) ~= "Vector3" then return end
	local state = states[paramedic.UserId]
	if not state or not state.active or paramedic:GetAttribute("Role") ~= "Paramedic"
		or paramedic:GetAttribute("JobActive") ~= true or not state.serviceVehicle then
		return
	end
	if state.stage ~= 0 then
		sendMessage(paramedic, "Finish or cancel your current patient transport before accepting another call.")
		return
	end
	local point: JobPoint = {
		name = "Emergency pickup • " .. caller.DisplayName,
		position = position,
		action = "Load patient",
		object = string.sub(description, 1, 48),
	}
	state.stage = 1
	state.checkpoint = 1
	setTarget(paramedic, state, "Paramedic", point)
	sendMessage(paramedic, "Emergency location received. Drive the ambulance to " .. caller.DisplayName .. " and load the patient.")
end)

local roleRequestTimes: { [number]: number } = {}
local shiftRequestTimes: { [number]: number } = {}

local function setupPlayer(player: Player)
	if states[player.UserId] then return end
	states[player.UserId] = {
		active = false,
		stage = 0,
		checkpoint = 0,
		target = nil,
		targetName = "",
		marker = nil,
		actor = nil,
		serviceVehicle = nil,
		completing = false,
	}
	if player:GetAttribute("Role") == nil then player:SetAttribute("Role", "Citizen") end
	player:SetAttribute("JobActive", false)
	player:SetAttribute("JobTargetName", "")
	sendMessage(player, "Choose a role, then start a shift.")
end

SelectRole.OnServerEvent:Connect(function(player: Player, requestedRole: any)
	if player:GetAttribute("DataLoaded") ~= true then
		sendMessage(player, "Player data is still loading. Please wait a moment.")
		return
	end
	local now = os.clock()
	if roleRequestTimes[player.UserId] and now - roleRequestTimes[player.UserId] < 0.5 then return end
	roleRequestTimes[player.UserId] = now
	if typeof(requestedRole) ~= "string" or allowedRoles[requestedRole] ~= true then return end
	local state = states[player.UserId]
	if not state then return end
	if state.active then clearJob(player, state, "Previous shift cancelled.") end
	player:SetAttribute("Role", requestedRole)
	sendMessage(player, "Role selected: " .. requestedRole)
end)

StartRoleJob.OnServerEvent:Connect(function(player: Player)
	if player:GetAttribute("DataLoaded") ~= true or player:GetAttribute("ProgressionReady") ~= true then
		sendMessage(player, "Player profile is still initializing. Please try again in a moment.")
		return
	end
	local now = os.clock()
	if shiftRequestTimes[player.UserId] and now - shiftRequestTimes[player.UserId] < 0.75 then return end
	shiftRequestTimes[player.UserId] = now
	local state = states[player.UserId]
	if not state or state.active then return end
	local role = tostring(player:GetAttribute("Role") or "Citizen")
	local route = routes[role]
	if not route then
		sendMessage(player, "Choose Police, Paramedic, Delivery, or Mechanic to start a shift.")
		return
	end
	if role == "Paramedic" then
		local ambulance = spawnParamedicAmbulance(player)
		if not ambulance then
			sendMessage(player, "Could not dispatch an ambulance. Your shift has not started.")
			return
		end
		state.serviceVehicle = ambulance
	end
	state.active = true
	player:SetAttribute("JobActive", true)
	if role == "Paramedic" then
		-- EMS shifts wait for a real player emergency call instead of a fixed scripted pickup.
		state.stage = 0
		state.checkpoint = 0
		state.target = nil
		state.targetName = "Awaiting emergency dispatch"
		player:SetAttribute("JobStage", 0)
		player:SetAttribute("JobTargetName", "Awaiting emergency dispatch")
		player:SetAttribute("JobTargetPosition", nil)
		sendMessage(player, "EMS shift started. Open the Emergency app and accept a player call to receive a pickup location.")
	else
		state.stage = 1
		state.checkpoint = 1
		setTarget(player, state, role, route[1])
		sendMessage(player, "Shift started. Go to the gold marker and use its interaction prompt.")
	end
end)

StopRoleJob.OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if shiftRequestTimes[player.UserId] and now - shiftRequestTimes[player.UserId] < 0.75 then return end
	shiftRequestTimes[player.UserId] = now
	local state = states[player.UserId]
	if state and state.active then clearJob(player, state, "Shift cancelled.") end
end)

-- Older client compatibility: completion is performed at the in-world prompt.
CompleteRoleJob.OnServerEvent:Connect(function(_player: Player) end)

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(player)
	local state = states[player.UserId]
	if state then removeJobObjects(state) end
	states[player.UserId] = nil
	roleRequestTimes[player.UserId] = nil
	shiftRequestTimes[player.UserId] = nil
end)
for _, player in ipairs(Players:GetPlayers()) do task.spawn(setupPlayer, player) end
