--!strict
-- EmergencyDispatchService: server-authoritative player emergency calls and EMS dispatch.
-- Calls are in-game roleplay requests; no real-world emergency service is contacted.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ServerStorage = game:GetService("ServerStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local function ensureEvent(name: string): RemoteEvent
	local found = remotes:FindFirstChild(name)
	if found and found:IsA("RemoteEvent") then return found end
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = remotes
	return event
end

local EmergencyCallRequest = ensureEvent("EmergencyCallRequest")
local EmergencyDispatchAction = ensureEvent("EmergencyDispatchAction")
local EmergencyDispatchUpdate = ensureEvent("EmergencyDispatchUpdate")
local notification = remotes:WaitForChild("Notification") :: RemoteEvent
local emergencyPatientPickupEvent = ServerStorage:WaitForChild("EmergencyPatientPickupEvent", 20)
local markerFolder = Workspace:FindFirstChild("ActiveEmergencyCalls") or Instance.new("Folder")
markerFolder.Name = "ActiveEmergencyCalls"
markerFolder.Parent = Workspace

type EmergencyCall = {
	id: string,
	caller: Player,
	description: string,
	position: Vector3,
	createdAt: number,
	status: string,
	assignedTo: Player?,
	marker: Part?,
}
local calls: {[string]: EmergencyCall} = {}
local callByCaller: {[number]: string} = {}
local lastRequestAt: {[number]: number} = {}
local nextId = 0

local REQUEST_COOLDOWN = 60
local CALL_LIFETIME = 300
local ARRIVAL_DISTANCE = 18

local function notify(player: Player, title: string, message: string, category: string?)
	if player.Parent ~= Players then return end
	notification:FireClient(player, {
		Title = title,
		Message = message,
		Category = category or "Info",
		Duration = 5,
	})
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	if not character then return nil end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then return nil end
	return root
end

local function isOnDutyParamedic(player: Player): boolean
	return player.Parent == Players
		and player:GetAttribute("DataLoaded") == true
		and player:GetAttribute("Role") == "Paramedic"
		and player:GetAttribute("JobActive") == true
		and player:GetAttribute("JobStage") == 0
end

local function destroyMarker(call: EmergencyCall)
	if call.marker then
		call.marker:Destroy()
		call.marker = nil
	end
end

local function snapshotFor(player: Player): ({any}, string?)
	local result = {}
	local assignedId: string? = nil
	for _, call in pairs(calls) do
		if call.status == "Open" or (call.status == "Assigned" and call.assignedTo == player) then
			table.insert(result, {
				Id = call.id,
				CallerName = call.caller.DisplayName,
				Description = call.description,
				Position = call.position,
				Status = call.status,
				AssignedUserId = if call.assignedTo then call.assignedTo.UserId else 0,
			})
			if call.assignedTo == player then assignedId = call.id end
		end
	end
	table.sort(result, function(a, b) return tostring(a.Id) < tostring(b.Id) end)
	return result, assignedId
end

local function broadcast()
	for _, player in ipairs(Players:GetPlayers()) do
		-- Keep the dispatch board synchronized for Paramedics who just arrived and moved to patient pickup.
		if player:GetAttribute("Role") == "Paramedic" then
			local list, assignedId = snapshotFor(player)
			EmergencyDispatchUpdate:FireClient(player, list, assignedId)
		end
	end
end

local function removeCall(call: EmergencyCall, reason: string)
	calls[call.id] = nil
	callByCaller[call.caller.UserId] = nil
	destroyMarker(call)
	if call.caller.Parent == Players then
		notify(call.caller, "EMERGENCY CALL", reason, "Info")
	end
	if call.assignedTo and call.assignedTo.Parent == Players then
		call.assignedTo:SetAttribute("EmergencyCallId", nil)
		call.assignedTo:SetAttribute("EmergencyCallPosition", nil)
		notify(call.assignedTo, "EMS DISPATCH", reason, "Info")
	end
	broadcast()
end

local function releaseAssignedCalls(paramedic: Player)
	local changed = false
	for _, call in pairs(calls) do
		if call.assignedTo == paramedic then
			call.status = "Open"
			call.assignedTo = nil
			changed = true
			if call.caller.Parent == Players then
				notify(call.caller, "EMS DISPATCH", "The assigned unit became unavailable. Your call is back in the dispatch queue.", "Warning")
			end
		end
	end
	paramedic:SetAttribute("EmergencyCallId", nil)
	paramedic:SetAttribute("EmergencyCallPosition", nil)
	if changed then broadcast() end
end

local function createMarker(call: EmergencyCall)
	local marker = Instance.new("Part")
	marker.Name = "Emergency_" .. call.id
	marker.Shape = Enum.PartType.Ball
	marker.Size = Vector3.new(3.5, 3.5, 3.5)
	marker.Position = call.position + Vector3.new(0, 3, 0)
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanTouch = false
	marker.CanQuery = false
	marker.Material = Enum.Material.Neon
	marker.Color = Color3.fromRGB(235, 65, 65)
	marker.Parent = markerFolder
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(150, 36)
	billboard.StudsOffset = Vector3.new(0, 2.5, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 250
	billboard.Parent = marker
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(24, 29, 38)
	label.BackgroundTransparency = 0.15
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = "EMS CALL"
	label.Parent = billboard
	call.marker = marker
end

EmergencyCallRequest.OnServerEvent:Connect(function(player: Player, rawDescription: any)
	if player:GetAttribute("DataLoaded") ~= true then return end
	local now = os.clock()
	if now - (lastRequestAt[player.UserId] or 0) < REQUEST_COOLDOWN then
		notify(player, "EMERGENCY SERVICES", "Please wait before sending another emergency call.", "Warning")
		return
	end
	if callByCaller[player.UserId] then
		notify(player, "EMERGENCY SERVICES", "You already have an active emergency call.", "Warning")
		return
	end
	local root = rootOf(player)
	if not root then
		notify(player, "EMERGENCY SERVICES", "You must be alive to send an emergency call.", "Warning")
		return
	end
	if typeof(rawDescription) ~= "string" then return end
	local description = rawDescription:gsub("[%c]", " "):gsub("%s+", " ")
	description = string.sub(description, 1, 120)
	if description:gsub("%s", "") == "" then
		notify(player, "EMERGENCY SERVICES", "Please describe the emergency first.", "Warning")
		return
	end

	lastRequestAt[player.UserId] = now
	nextId += 1
	local id = tostring(nextId)
	local call: EmergencyCall = {
		id = id,
		caller = player,
		description = description,
		position = root.Position,
		createdAt = now,
		status = "Open",
		assignedTo = nil,
		marker = nil,
	}
	calls[id] = call
	callByCaller[player.UserId] = id
	createMarker(call)
	notify(player, "EMERGENCY CALL SENT", "Your location has been shared with on-duty Paramedics.", "Success")
	local medicCount = 0
	for _, medic in ipairs(Players:GetPlayers()) do
		if isOnDutyParamedic(medic) then
			medicCount += 1
			notify(medic, "NEW EMS CALL", player.DisplayName .. ": " .. description, "Warning")
		end
	end
	if medicCount == 0 then
		notify(player, "EMS STATUS", "No Paramedic is currently on duty. Your call remains open for 5 minutes.", "Warning")
	end
	broadcast()

	task.delay(CALL_LIFETIME, function()
		if calls[id] == call then removeCall(call, "This emergency request expired.") end
	end)
end)

EmergencyDispatchAction.OnServerEvent:Connect(function(player: Player, action: any, callId: any)
	if not isOnDutyParamedic(player) then
		notify(player, "EMS ACCESS ONLY", "Start a Paramedic shift before using dispatch.", "Warning")
		return
	end
	if typeof(action) ~= "string" or typeof(callId) ~= "string" then return end
	local call = calls[callId]
	if not call then
		notify(player, "EMS DISPATCH", "This call is no longer active.", "Warning")
		broadcast()
		return
	end

	if action == "Accept" then
		if call.status ~= "Open" or call.assignedTo ~= nil then
			notify(player, "EMS DISPATCH", "Another Paramedic has already accepted this call.", "Warning")
			broadcast()
			return
		end
		if not rootOf(player) then return end
		local callerRoot = rootOf(call.caller)
		if not callerRoot then
			notify(player, "EMS DISPATCH", "The caller is no longer available.", "Warning")
			return
		end
		call.position = callerRoot.Position
		if call.marker then call.marker.Position = call.position + Vector3.new(0, 3, 0) end
		call.status = "Assigned"
		call.assignedTo = player
		player:SetAttribute("EmergencyCallId", call.id)
		player:SetAttribute("EmergencyCallPosition", call.position)
		notify(player, "CALL ACCEPTED", "Proceed to the red EMS marker. Confirm arrival when you reach the caller.", "Success")
		notify(call.caller, "PARAMEDIC DISPATCHED", player.DisplayName .. " is responding to your location.", "Success")
		broadcast()
	elseif action == "Arrive" then
		if call.status ~= "Assigned" or call.assignedTo ~= player then
			notify(player, "EMS DISPATCH", "You are not assigned to this call.", "Warning")
			return
		end
		local medicRoot = rootOf(player)
		local callerRoot = rootOf(call.caller)
		if not medicRoot or not callerRoot then
			notify(player, "EMS DISPATCH", "The caller or your character is unavailable.", "Warning")
			return
		end
		if (medicRoot.Position - callerRoot.Position).Magnitude > ARRIVAL_DISTANCE then
			notify(player, "EMS DISPATCH", "Get within 18 studs of the caller before confirming arrival.", "Warning")
			return
		end
		if not (emergencyPatientPickupEvent and emergencyPatientPickupEvent:IsA("BindableEvent")) then
			notify(player, "EMS DISPATCH", "Patient pickup integration is unavailable. Please try again.", "Warning")
			return
		end
		(emergencyPatientPickupEvent :: BindableEvent):Fire(player, call.caller, callerRoot.Position, call.description)
		removeCall(call, "A Paramedic has arrived. Please follow the instructions from EMS.")
		notify(player, "EMS ARRIVAL CONFIRMED", "Patient pickup has been added to your active EMS shift.", "Success")
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local id = callByCaller[player.UserId]
	if id and calls[id] then removeCall(calls[id], "The caller left the server; request closed.") end
	for _, call in pairs(calls) do
		if call.assignedTo == player then
			call.status = "Open"
			call.assignedTo = nil
			player:SetAttribute("EmergencyCallId", nil)
			player:SetAttribute("EmergencyCallPosition", nil)
		end
	end
	lastRequestAt[player.UserId] = nil
	broadcast()
end)

Players.PlayerAdded:Connect(function(player)
	player:GetAttributeChangedSignal("JobActive"):Connect(function()
		if player:GetAttribute("JobActive") ~= true then releaseAssignedCalls(player) else broadcast() end
	end)
	player:GetAttributeChangedSignal("Role"):Connect(function()
		if player:GetAttribute("Role") ~= "Paramedic" then releaseAssignedCalls(player) else broadcast() end
	end)
	player:GetAttributeChangedSignal("JobStage"):Connect(broadcast)
end)
for _, player in ipairs(Players:GetPlayers()) do
	player:GetAttributeChangedSignal("JobActive"):Connect(broadcast)
	player:GetAttributeChangedSignal("Role"):Connect(broadcast)
	player:GetAttributeChangedSignal("JobStage"):Connect(broadcast)
end

print("[EmergencyDispatchService] In-game emergency calls and EMS dispatch are ready.")
