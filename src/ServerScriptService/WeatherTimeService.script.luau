--!strict
-- WeatherTimeService.script.luau
-- Clean, static daytime environment for the lightweight city RP build.
-- No seasonal presets, live weather events, snow emitters, or weather cycling.
-- This service is intentionally static to keep the RP map clean and predictable.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

-- Stable clear daytime lighting.
Lighting.ClockTime = 13.5
Lighting.Brightness = 2
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.35
Lighting.EnvironmentDiffuseScale = 0.35
Lighting.EnvironmentSpecularScale = 0.25
Lighting.Ambient = Color3.fromRGB(115, 120, 130)
Lighting.OutdoorAmbient = Color3.fromRGB(145, 150, 160)
Lighting.ColorShift_Top = Color3.fromRGB(0, 0, 0)
Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
Lighting.FogColor = Color3.fromRGB(190, 205, 220)
Lighting.FogStart = 700
Lighting.FogEnd = 1800

-- Remove effects left by previous seasonal/expensive lighting versions.
for _, child in ipairs(Lighting:GetChildren()) do
	if child:IsA("BloomEffect")
		or child:IsA("SunRaysEffect")
		or child:IsA("BlurEffect")
		or child:IsA("ColorCorrectionEffect")
	then
		child:Destroy()
	end
end

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
if atmosphere then
	atmosphere.Density = 0.12
	atmosphere.Offset = 0.05
	atmosphere.Color = Color3.fromRGB(205, 215, 230)
	atmosphere.Decay = Color3.fromRGB(120, 135, 155)
	atmosphere.Glare = 0
	atmosphere.Haze = 0.5
end

-- No volumetric cloud or precipitation simulation in the mobile baseline.
local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
if clouds then
	clouds.Enabled = false
end

local oldCanopy = Workspace:FindFirstChild("NYCPrecipitationCanopy")
if oldCanopy then
	oldCanopy:Destroy()
end

local oldSnow = Workspace:FindFirstChild("SnowParticles")
if oldSnow then
	oldSnow:Destroy()
end

print("[WeatherTimeService] Static clear daytime environment active; seasonal weather disabled.")
