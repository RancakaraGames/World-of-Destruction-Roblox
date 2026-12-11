--!strict
-- RoleplayJobsService.script.luau
-- Lightweight, server-validated RP jobs for Rancakara City.
-- Job progress is distance-checked on the server; no client reward values are trusted.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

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
local CompleteRoleJob = ensureRemote(remotes, "CompleteRoleJob")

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

type JobState = {
	active: boolean,
	stage: number,
	checkpoint: number,
	target: Vector3?,
	targetName: string,
}

local allowedRoles = {
	Citizen = true,
	["Taxi Driver"] = true,
	["Police Officer"] = true,
	Paramedic = true,
	["Delivery Driver"] = true,
}

local jobRoutes = {
	["Taxi Driver"] = {
		{ name = "Passenger pickup • City Plaza", position = Vector3.new(-36, 0, 18) },
		{ name = "Passenger drop-off • Bank District", position = Vector3.new(180, 0, 0) },
	},
	Paramedic = {
		{ name = "Emergency call • Hospital District", position = Vector3.new(-180, 0, -180) },
		{ name = "Return to medical center", position = Vector3.new(-132, 0, -180) },
	},
	["Delivery Driver"] = {
		{ name = "Collect cargo • Harbor", position = Vector3.new(720, 0, 0) },
		{ name = "Deliver cargo • University District", position = Vector3.new(-360, 0, 0) },
	},
	["Police Officer"] = {
		{ name = "Patrol checkpoint • Downtown", position = Vector3.new(0, 0, -180) },
		{ name = "Patrol checkpoint • Bank District", position = Vector3.new(180, 0, 0) },
		{ name = "Patrol checkpoint • Central Park", position = Vector3.new(-180, 0, 180) },
	},
}

local rewards = {
	["Taxi Driver"] = 350,
	Paramedic = 450,
	["Delivery Driver"] = 300,
	["Police Officer"] = 250,
}

local states: { [number]: JobState } = {}

local function message(player: Player, text: string)
	player:SetAttribute("JobMessage", text)
end

local function setTarget(player: Player, state: JobState, point: { name: string, position: Vector3 })
	state.target = point.position
	state.targetName = point.name
	player:SetAttribute("JobTargetName", point.name)
	player:SetAttribute("JobTargetPosition", point.position)
	player:SetAttribute("JobStage", state.stage)
end

local function clearJob(player: Player, state: JobState, text: string)
	state.active = false
	state.stage = 0
	state.checkpoint = 0
	state.target = nil
	state.targetName = ""
	player:SetAttribute("JobActive", false)
	player:SetAttribute("JobTargetName", "")
	player:SetAttribute("JobTargetPosition", nil)
	player:SetAttribute("JobStage", 0)
	message(player, text)
end

local function setupPlayer(player: Player)
	if states[player.UserId] then return end
	states[player.UserId] = {
		active = false,
		stage = 0,
		checkpoint = 0,
		target = nil,
		targetName = "",
	}
	if player:GetAttribute("Role") == nil then player:SetAttribute("Role", "Citizen") end
	player:SetAttribute("JobActive", false)
	player:SetAttribute("JobTargetName", "")
	message(player, "Welcome to Rancakara City. Choose a role to begin.")
end

SelectRole.OnServerEvent:Connect(function(player: Player, requestedRole: any)
	if typeof(requestedRole) ~= "string" or allowedRoles[requestedRole] ~= true then return end
	local state = states[player.UserId]
	if not state then return end
	if state.active then
		clearJob(player, state, "Your previous shift was ended.")
	end
	player:SetAttribute("Role", requestedRole)
	message(player, "Role selected: " .. requestedRole)
end)

StartRoleJob.OnServerEvent:Connect(function(player: Player)
	local state = states[player.UserId]
	if not state or state.active then return end
	local role = tostring(player:GetAttribute("Role") or "Citizen")
	local route = jobRoutes[role]
	if not route then
		message(player, "Choose Taxi, Police, Paramedic, or Delivery to start a shift.")
		return
	end
	state.active = true
	state.stage = 1
	state.checkpoint = 1
	setTarget(player, state, route[1])
	player:SetAttribute("JobActive", true)
	message(player, "Shift started. Follow the destination and check in when you arrive.")
end)

CompleteRoleJob.OnServerEvent:Connect(function(player: Player)
	local state = states[player.UserId]
	if not state or not state.active or not state.target then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then return end
	if (root.Position - state.target).Magnitude > 38 then
		message(player, "You are not at the destination yet.")
		return
	end

	local role = tostring(player:GetAttribute("Role") or "Citizen")
	local route = jobRoutes[role]
	if not route then
		clearJob(player, state, "Shift ended.")
		return
	end

	if role == "Police Officer" then
		local pay = rewards[role] or 0
		if addCashEvent and addCashEvent:IsA("BindableEvent") then
			addCashEvent:Fire(player, pay, "PolicePatrol")
		end
		state.checkpoint = (state.checkpoint % #route) + 1
		state.stage += 1
		setTarget(player, state, route[state.checkpoint])
		message(player, "Patrol checkpoint cleared. +$" .. tostring(pay) .. ". Continue patrol.")
		return
	end

	if state.stage < #route then
		state.stage += 1
		setTarget(player, state, route[state.stage])
		message(player, "Pickup complete. Continue to the next destination.")
		return
	end

	local pay = rewards[role] or 0
	if addCashEvent and addCashEvent:IsA("BindableEvent") then
		addCashEvent:Fire(player, pay, role:gsub(" ", "") .. "Job")
	end
	clearJob(player, state, "Job completed. +$" .. tostring(pay) .. ". You can start another shift.")
end)

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(player)
	states[player.UserId] = nil
end)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(setupPlayer, player)
end
