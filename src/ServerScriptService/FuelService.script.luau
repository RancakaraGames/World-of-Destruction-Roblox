--!strict
-- FuelService: server-authoritative vehicle fuel and gas-station refills.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local vehiclesFolder = Workspace:WaitForChild("Vehicles")
local spendCash = ServerStorage:WaitForChild("SpendCashFunction") :: BindableFunction
local notification = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notification") :: RemoteEvent
local CAPACITY = 100
local PRICE_PER_UNIT = 8
local BURN_PER_SECOND = 0.12
local lastRefillAt: {[number]: number} = {}

local function notify(player: Player, title: string, message: string, category: string?)
	notification:FireClient(player, {Title=title, Message=message, Category=category or "Info", Duration=3})
end

local function findOwnedVehicle(player: Player, pump: Model): Model?
	local best: Model? = nil
	local bestDistance = 36
	for _, candidate in ipairs(vehiclesFolder:GetChildren()) do
		if candidate:IsA("Model") and tonumber(candidate:GetAttribute("OwnerUserId")) == player.UserId then
			local root = candidate.PrimaryPart or candidate:FindFirstChild("Chassis")
			if root and root:IsA("BasePart") then
				local distance = (root.Position - pump:GetPivot().Position).Magnitude
				if distance < bestDistance then best, bestDistance = candidate, distance end
			end
		end
	end
	return best
end

local function bindPump(instance: Instance)
	if not instance:IsA("Model") then return end
	local prompt = instance:FindFirstChild("RefuelVehiclePrompt", true)
	if not prompt or not prompt:IsA("ProximityPrompt") or prompt:GetAttribute("FuelServiceBound") then return end
	prompt:SetAttribute("FuelServiceBound", true)
	prompt.Triggered:Connect(function(player: Player)
		if player.Parent ~= Players or player:GetAttribute("DataLoaded") ~= true then return end
		local now = os.clock()
		if now - (lastRefillAt[player.UserId] or 0) < 2 then return end
		lastRefillAt[player.UserId] = now
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or humanoid.Health <= 0 or humanoid.SeatPart or not hrp then
			notify(player, "PARK YOUR VEHICLE", "Exit the vehicle before using the fuel pump.")
			return
		end
		local vehicle = findOwnedVehicle(player, instance)
		if not vehicle then
			notify(player, "NO VEHICLE", "Park your personal vehicle beside this pump.")
			return
		end
		local root = vehicle.PrimaryPart or vehicle:FindFirstChild("Chassis")
		local seat = vehicle:FindFirstChild("DriveSeat", true)
		if not root or not root:IsA("BasePart") or root.AssemblyLinearVelocity.Magnitude > 3 or (seat and seat:IsA("VehicleSeat") and seat.Occupant) then
			notify(player, "VEHICLE MUST BE PARKED", "Stop and exit your vehicle beside the pump.")
			return
		end
		local current = math.clamp(tonumber(vehicle:GetAttribute("Fuel")) or CAPACITY, 0, CAPACITY)
		local needed = math.ceil(CAPACITY - current)
		if needed <= 0 then notify(player, "TANK FULL", "Your vehicle already has a full tank."); return end
		local cost = needed * PRICE_PER_UNIT
		local ok, spent = pcall(function() return spendCash:Invoke(player, cost, "Fuel refill") end)
		if not ok or spent ~= true then
			notify(player, "NOT ENOUGH CASH", "You need $" .. tostring(cost) .. " to fill the tank.", "Warning")
			return
		end
		vehicle:SetAttribute("Fuel", CAPACITY)
		player:SetAttribute("VehicleFuel", CAPACITY)
		notify(player, "FUEL REFILLED", "100% tank • Paid $" .. tostring(cost), "Success")
	end)
end

for _, pump in ipairs(CollectionService:GetTagged("CityFuelPump")) do bindPump(pump) end
CollectionService:GetInstanceAddedSignal("CityFuelPump"):Connect(bindPump)

local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < 1 then return end
	local step = accumulator
	accumulator = 0
	for _, vehicle in ipairs(vehiclesFolder:GetChildren()) do
		if vehicle:IsA("Model") and tonumber(vehicle:GetAttribute("OwnerUserId")) then
			local seat = vehicle:FindFirstChild("DriveSeat", true)
			local root = vehicle.PrimaryPart or vehicle:FindFirstChild("Chassis")
			if seat and seat:IsA("VehicleSeat") and seat.Occupant and root and root:IsA("BasePart") then
				local fuel = math.clamp(tonumber(vehicle:GetAttribute("Fuel")) or CAPACITY, 0, CAPACITY)
				if root.AssemblyLinearVelocity.Magnitude > 4 and fuel > 0 then
					fuel = math.max(0, fuel - BURN_PER_SECOND * step)
					vehicle:SetAttribute("Fuel", fuel)
					local ownerId = tonumber(vehicle:GetAttribute("OwnerUserId"))
					local owner = ownerId and Players:GetPlayerByUserId(ownerId)
					if owner and owner:GetAttribute("DataLoaded") == true then
						local savedFuel = tonumber(owner:GetAttribute("VehicleFuel")) or CAPACITY
						if math.floor(savedFuel) ~= math.floor(fuel) then
							owner:SetAttribute("VehicleFuel", math.floor(fuel))
						end
					end
				end
				if fuel <= 0 then
					local velocity = root.AssemblyLinearVelocity
					local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
					if horizontal.Magnitude > 9 then
						local limited = horizontal.Unit * 9
						root.AssemblyLinearVelocity = Vector3.new(limited.X, velocity.Y, limited.Z)
					end
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player) lastRefillAt[player.UserId] = nil end)
print("[FuelService] Fuel use and refuelling ready.")
