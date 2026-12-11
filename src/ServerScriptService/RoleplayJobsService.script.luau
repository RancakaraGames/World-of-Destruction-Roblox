--!strict
-- RoleplayJobsService.script.luau
-- One lightweight, server-owned job checkpoint per active player. No roaming NPC crowds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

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
local CompleteRoleJob = ensureRemote(remotes, "CompleteRoleJob") -- compatibility with older UI versions
local markerRoot = ensureFolder(Workspace, "ActiveRoleplayJobs")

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

type JobPoint = { name: string, position: Vector3, action: string, object: string }
type JobState = { active: boolean, stage: number, checkpoint: number, target: Vector3?, targetName: string, marker: Instance? }

local allowedRoles = {
	Citizen = true,
	["Taxi Driver"] = true,
	["Police Officer"] = true,
	Paramedic = true,
	["Delivery Driver"] = true,
}

local routes: { [string]: { JobPoint } } = {
	["Taxi Driver"] = {
		{ name = "Passenger pickup • City Plaza", position = Vector3.new(-36, 0, 18), action = "Pick up passenger", object = "Taxi passenger" },
		{ name = "Passenger drop-off • Bank District", position = Vector3.new(180, 0, 0), action = "Drop off passenger", object = "Taxi destination" },
	},
	Paramedic = {
		{ name = "Emergency call • Hospital District", position = Vector3.new(-180, 0, -180), action = "Assist patient", object = "Emergency patient" },
		{ name = "Return to medical center", position = Vector3.new(-132, 0, -180), action = "Check in patient", object = "Medical center" },
	},
	["Delivery Driver"] = {
		{ name = "Collect cargo • Harbor", position = Vector3.new(720, 0, 0), action = "Collect package", object = "Delivery cargo" },
		{ name = "Deliver cargo • University District", position = Vector3.new(-360, 0, 0), action = "Deliver package", object = "Delivery address" },
	},
	["Police Officer"] = {
		{ name = "Patrol checkpoint • Downtown", position = Vector3.new(0, 0, -180), action = "Check patrol point", object = "Police checkpoint" },
		{ name = "Patrol checkpoint • Bank District", position = Vector3.new(180, 0, 0), action = "Check patrol point", object = "Police checkpoint" },
		{ name = "Patrol checkpoint • Central Park", position = Vector3.new(-180, 0, 180), action = "Check patrol point", object = "Police checkpoint" },
	},
}

local rewards = { ["Taxi Driver"] = 350, Paramedic = 450, ["Delivery Driver"] = 300, ["Police Officer"] = 250 }
local states: { [number]: JobState } = {}

local function sendMessage(player: Player, value: string)
	player:SetAttribute("JobMessage", value)
end

local function pay(player: Player, amount: number, reason: string)
	if addCashEvent and addCashEvent:IsA("BindableEvent") then
		addCashEvent:Fire(player, amount, reason)
	end
end

local function removeMarker(state: JobState)
	if state.marker then
		state.marker:Destroy()
		state.marker = nil
	end
end

local function clearJob(player: Player, state: JobState, text: string)
	removeMarker(state)
	state.active = false
	state.stage = 0
	state.checkpoint = 0
	state.target = nil
	state.targetName = ""
	player:SetAttribute("JobActive", false)
	player:SetAttribute("JobTargetName", "")
	player:SetAttribute("JobTargetPosition", nil)
	player:SetAttribute("JobStage", 0)
	sendMessage(player, text)
end

local function progressJob(player: Player, state: JobState)
	if not state.active or not state.target then return end
	local role = tostring(player:GetAttribute("Role") or "Citizen")
	local route = routes[role]
	if not route then
		clearJob(player, state, "Shift ended.")
		return
	end

	if role == "Police Officer" then
		state.checkpoint = (state.checkpoint % #route) + 1
		state.stage += 1
		if state.stage % #route == 1 then
			pay(player, rewards[role], "PolicePatrol")
			sendMessage(player, "Patrol circuit complete. +$" .. tostring(rewards[role]) .. ". Keep patrolling.")
		else
			sendMessage(player, "Checkpoint verified. Continue your patrol.")
		end
		local nextPoint = route[state.checkpoint]
		state.target = nextPoint.position
		state.targetName = nextPoint.name
	else
		if state.stage < #route then
			state.stage += 1
			local nextPoint = route[state.stage]
			state.target = nextPoint.position
			state.targetName = nextPoint.name
			sendMessage(player, "Good work. Continue to the next stop.")
		else
			local amount = rewards[role] or 0
			pay(player, amount, role:gsub(" ", "") .. "Job")
			clearJob(player, state, "Shift completed. +$" .. tostring(amount) .. ". Start another shift when ready.")
			return
		end
	end

	player:SetAttribute("JobTargetName", state.targetName)
	player:SetAttribute("JobTargetPosition", state.target)
	player:SetAttribute("JobStage", state.stage)

	local point = route[state.checkpoint > 0 and state.checkpoint or state.stage]
	if role ~= "Police Officer" then point = route[state.stage] end
	if point then
		removeMarker(state)
		local marker = Instance.new("Part")
		marker.Name = "JobCheckpoint_" .. tostring(player.UserId)
		marker.Shape = Enum.PartType.Ball
		marker.Size = Vector3.new(4, 4, 4)
		marker.Position = Vector3.new(state.target.X, state.target.Y + 3, state.target.Z)
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanTouch = false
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
		prompt.Triggered:Connect(function(triggeringPlayer)
			if triggeringPlayer ~= player or not state.active or state.marker ~= marker then return end
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then return end
			if (root.Position - marker.Position).Magnitude > 16 then return end
			progressJob(player, state)
		end)
		state.marker = marker
	end
end

local function setTarget(player: Player, state: JobState, point: JobPoint)
	state.target = point.position
	state.targetName = point.name
	player:SetAttribute("JobTargetName", point.name)
	player:SetAttribute("JobTargetPosition", point.position)
	player:SetAttribute("JobStage", state.stage)
	removeMarker(state)
	local marker = Instance.new("Part")
	marker.Name = "JobCheckpoint_" .. tostring(player.UserId)
	marker.Shape = Enum.PartType.Ball
	marker.Size = Vector3.new(4, 4, 4)
	marker.Position = Vector3.new(point.position.X, point.position.Y + 3, point.position.Z)
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanTouch = false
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
	prompt.Triggered:Connect(function(triggeringPlayer)
		if triggeringPlayer ~= player or not state.active or state.marker ~= marker then return end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then return end
		if (root.Position - marker.Position).Magnitude > 16 then return end
		progressJob(player, state)
	end)
end

local function setupPlayer(player: Player)
	if states[player.UserId] then return end
	states[player.UserId] = { active = false, stage = 0, checkpoint = 0, target = nil, targetName = "", marker = nil }
	if player:GetAttribute("Role") == nil then player:SetAttribute("Role", "Citizen") end
	player:SetAttribute("JobActive", false)
	player:SetAttribute("JobTargetName", "")
	sendMessage(player, "Choose a role, then start a shift.")
end

SelectRole.OnServerEvent:Connect(function(player: Player, requestedRole: any)
	if typeof(requestedRole) ~= "string" or allowedRoles[requestedRole] ~= true then return end
	local state = states[player.UserId]
	if not state then return end
	if state.active then clearJob(player, state, "Previous shift cancelled.") end
	player:SetAttribute("Role", requestedRole)
	sendMessage(player, "Role selected: " .. requestedRole)
end)

StartRoleJob.OnServerEvent:Connect(function(player: Player)
	local state = states[player.UserId]
	if not state or state.active then return end
	local role = tostring(player:GetAttribute("Role") or "Citizen")
	local route = routes[role]
	if not route then
		sendMessage(player, "Choose Taxi, Police, Paramedic, or Delivery to start a shift.")
		return
	end
	state.active = true
	state.stage = 1
	state.checkpoint = 1
	player:SetAttribute("JobActive", true)
	setTarget(player, state, route[1])
	sendMessage(player, "Shift started. Go to the gold marker and use its interaction prompt.")
end)

StopRoleJob.OnServerEvent:Connect(function(player: Player)
	local state = states[player.UserId]
	if state and state.active then clearJob(player, state, "Shift cancelled.") end
end)

-- Older client compatibility: completion is now performed at the in-world prompt.
CompleteRoleJob.OnServerEvent:Connect(function(_player: Player) end)

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(player)
	local state = states[player.UserId]
	if state then removeMarker(state) end
	states[player.UserId] = nil
end)
for _, player in ipairs(Players:GetPlayers()) do task.spawn(setupPlayer, player) end
