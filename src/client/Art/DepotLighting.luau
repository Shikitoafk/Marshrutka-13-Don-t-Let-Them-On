--!strict

local Lighting = game:GetService("Lighting")
local DepotLighting = {}

function DepotLighting.applyBase(): BloomEffect
	Lighting.ClockTime = .65
	Lighting.Brightness = 1.65
	Lighting.Ambient = Color3.fromRGB(105, 111, 126)
	Lighting.OutdoorAmbient = Color3.fromRGB(56, 69, 94)
	Lighting.ExposureCompensation = .28
	Lighting.FogColor = Color3.fromRGB(32, 43, 66)
	Lighting.FogStart, Lighting.FogEnd = 82, 205

	local air = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	air.Color = Color3.fromRGB(69, 87, 116)
	air.Decay = Color3.fromRGB(34, 42, 66)
	air.Density, air.Haze, air.Glare, air.Offset = .30, 1.04, 0, .14
	air.Parent = Lighting

	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.CelestialBodiesShown = false
	sky.StarCount = 140
	sky.Parent = Lighting

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "DepotGrade"
	grade.Contrast, grade.Saturation = .06, -.10
	grade.TintColor = Color3.fromRGB(239, 241, 255)
	grade.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "DepotBloom"
	bloom.Intensity, bloom.Size, bloom.Threshold = .19, 19, 1.05
	bloom.Parent = Lighting
	return bloom
end

return DepotLighting
