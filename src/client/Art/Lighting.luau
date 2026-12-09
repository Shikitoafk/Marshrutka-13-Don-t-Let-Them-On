--!strict

local LightingService = game:GetService("Lighting")

local Lighting = {}

function Lighting.applyBase(): BloomEffect
	LightingService.ClockTime = 0.3
	LightingService.Brightness = 1.4
	-- Lift the shadow fill while leaving exposure headroom for the flashlight.
	LightingService.Ambient = Color3.fromRGB(44, 48, 66)
	LightingService.OutdoorAmbient = Color3.fromRGB(25, 30, 45)
	LightingService.FogColor = Color3.fromRGB(10, 12, 20)
	LightingService.FogStart = 38
	LightingService.FogEnd = 165
	LightingService.ExposureCompensation = 0.18

	local atmosphere = LightingService:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Color = Color3.fromRGB(38, 48, 70)
	atmosphere.Decay = LightingService.FogColor
	atmosphere.Density = 0.37
	atmosphere.Haze = 1.3
	atmosphere.Glare = 0
	atmosphere.Offset = 0.12
	atmosphere.Parent = LightingService

	local sky = LightingService:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.CelestialBodiesShown = false
	sky.StarCount = 180
	sky.Parent = LightingService

	local correction = LightingService:FindFirstChild("MarshrutkaNightGrade")
	local grade = if correction and correction:IsA("ColorCorrectionEffect") then correction else Instance.new("ColorCorrectionEffect")
	grade.Name = "MarshrutkaNightGrade"
	grade.Brightness = 0.025
	grade.Contrast = 0.02
	grade.Saturation = -0.15
	grade.TintColor = Color3.fromRGB(225, 238, 255)
	grade.Parent = LightingService

	local existingBloom = LightingService:FindFirstChild("MarshrutkaStreetBloom")
	local bloom = if existingBloom and existingBloom:IsA("BloomEffect") then existingBloom else Instance.new("BloomEffect")
	bloom.Name = "MarshrutkaStreetBloom"
	bloom.Intensity = 0.16
	bloom.Size = 17
	bloom.Threshold = 1.1
	bloom.Parent = LightingService
	return bloom
end

return Lighting
