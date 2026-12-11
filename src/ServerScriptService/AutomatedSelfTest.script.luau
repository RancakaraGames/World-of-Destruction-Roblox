--!strict
-- AutomatedSelfTest.script.luau
-- Rancakara City RP: validate the roleplay build, not retired arcade systems.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

type Check = { category: string, name: string, passed: boolean, details: string }

local function runDiagnostics()
	task.wait(3)

	local checks: { Check } = {}
	local passed = 0
	local function check(category: string, name: string, ok: boolean, details: string)
		table.insert(checks, { category = category, name = name, passed = ok, details = details })
		if ok then passed += 1 end
	end

	local shared = ReplicatedStorage:FindFirstChild("Shared")
	check("SHARED", "Shared modules", shared ~= nil, shared and "Shared folder found" or "Missing ReplicatedStorage.Shared")
	for _, name in ipairs({ "GameConfig", "Remotes", "Types", "VehicleCatalog", "AvatarCatalog" }) do
		local module = shared and shared:FindFirstChild(name)
		local ok, result = false, "ModuleScript missing"
		if module and module:IsA("ModuleScript") then
			ok, result = pcall(require, module)
			if ok then result = "Loaded" end
		end
		check("SHARED", name, ok, tostring(result))
	end

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local requiredRemotes = { "SelectRole", "StartRoleJob", "StopRoleJob", "CompleteRoleJob", "SpawnVehicle", "VehicleEntered", "VehicleExited", "Notification" }
	local found = 0
	for _, name in ipairs(requiredRemotes) do
		if remotes and remotes:FindFirstChild(name) then found += 1 end
	end
	check("RP REMOTES", "Roleplay and vehicle remotes", found == #requiredRemotes, string.format("%d/%d required remotes available", found, #requiredRemotes))

	local city = Workspace:FindFirstChild("RancakaraCity")
	local cityCount = if city then #city:GetDescendants() else 0
	check("WORLD", "City map", city ~= nil and cityCount > 25, string.format("%d city instances", cityCount))

	local vehicles = Workspace:FindFirstChild("Vehicles")
	local parked = Workspace:FindFirstChild("ParkedVehicles")
	check("VEHICLES", "Vehicle containers", vehicles ~= nil and parked ~= nil, string.format("Vehicles=%s, ParkedVehicles=%s", tostring(vehicles ~= nil), tostring(parked ~= nil)))

	local roleService = ServerScriptService:FindFirstChild("RoleplayJobsService")
	check("JOBS", "Roleplay job service", roleService ~= nil, roleService and "RoleplayJobsService is packaged" or "RoleplayJobsService missing")

	local serverCount = 0
	for _, child in ipairs(ServerScriptService:GetChildren()) do
		if child:IsA("Script") then serverCount += 1 end
	end
	check("SERVICES", "Server service scripts", serverCount >= 10, string.format("%d server scripts", serverCount))

	local playerScripts = StarterPlayer:FindFirstChild("StarterPlayerScripts")
	local clientCount = if playerScripts then #playerScripts:GetChildren() else 0
	local guiCount = #StarterGui:GetChildren()
	check("CLIENT", "Mobile and RP interface", clientCount >= 4 and guiCount >= 3, string.format("%d player controllers, %d GUI scripts", clientCount, guiCount))

	local hasAtmosphere = Lighting:FindFirstChildOfClass("Atmosphere") ~= nil
	check("GRAPHICS", "Atmosphere", hasAtmosphere, hasAtmosphere and "Atmosphere enabled" or "Atmosphere effect not found")

	local summary = string.format("%d/%d checks passed", passed, #checks)
	local lines = {
		"",
		"==============================================================",
		"=== RANCAKARA CITY RP — STARTUP DIAGNOSTICS ===",
		"==============================================================",
	}
	for _, item in ipairs(checks) do
		table.insert(lines, string.format("%s [%-10s] %-30s | %s", item.passed and "[PASS]" or "[WARN]", item.category, item.name, item.details))
	end
	table.insert(lines, "--------------------------------------------------------------")
	table.insert(lines, "SUMMARY: " .. summary)
	table.insert(lines, "==============================================================")
	print(table.concat(lines, "\n"))

	Workspace:SetAttribute("SelfTestPassed", passed == #checks)
	Workspace:SetAttribute("SelfTestSummary", summary)
end

task.spawn(runDiagnostics)
