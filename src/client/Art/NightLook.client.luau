--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ClientSettings = require(script.Parent.Parent.ClientSettings)
local Lighting = require(script.Parent.Lighting)

local STREET_LIGHT = Color3.fromRGB(255, 194, 97)
local SNOW_RATE = 23
local TOUCH_SNOW_RATE = 13
local SNOW_UPDATE_INTERVAL = 0.1

local bloom = Lighting.applyBase()

local function tintStreetLight(instance: Instance)
	local head = instance.Parent
	if instance:IsA("PointLight") and head and head:IsA("BasePart") and head.Name == "LampHead" then
		instance.Color = STREET_LIGHT
		head.Color = STREET_LIGHT
	end
end

task.spawn(function()
	local map = Workspace:WaitForChild("Map", 30)
	local city = if map then map:WaitForChild("City", 10) else nil
	if not city then return end
	city.DescendantAdded:Connect(tintStreetLight)
	for _, instance in city:GetDescendants() do
		tintStreetLight(instance)
	end
end)

local snowVolume = Instance.new("Part")
snowVolume.Name = "MarshrutkaSnowVolume"
snowVolume.Size = Vector3.new(50, 2, 50)
snowVolume.Anchored = true
snowVolume.Transparency = 1
snowVolume.CanCollide = false
snowVolume.CanQuery = false
snowVolume.CanTouch = false
snowVolume.CastShadow = false

local snow = Instance.new("ParticleEmitter")
snow.Name = "Flurries"
snow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
snow.EmissionDirection = Enum.NormalId.Bottom
snow.Lifetime = NumberRange.new(2.8, 3.6)
snow.Speed = NumberRange.new(5.5, 8)
snow.SpreadAngle = Vector2.new(13, 13)
snow.Acceleration = Vector3.new(1.5, 0, 0.4)
snow.Size = NumberSequence.new(0.14, 0.22)
snow.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 0.32),
	NumberSequenceKeypoint.new(0.74, 0.45),
	NumberSequenceKeypoint.new(1, 1),
})
snow.Color = ColorSequence.new(Color3.fromRGB(220, 231, 247))
snow.LightEmission = 0.24
snow.LightInfluence = 0.25
snow.Rate = if UserInputService.TouchEnabled then TOUCH_SNOW_RATE else SNOW_RATE
snow.Enabled = false
snow.Parent = snowVolume
snowVolume.Parent = Workspace

local rayParams = RaycastParams.new()
rayParams.RespectCanCollide = true
local player = Players.LocalPlayer
local function ignoreCharacter(character: Model)
	rayParams.FilterDescendantsInstances = { character }
end
if player.Character then ignoreCharacter(player.Character) end
player.CharacterAdded:Connect(ignoreCharacter)

local function updateSettings()
	local reduced = ClientSettings.get().ReducedEffects
	bloom.Enabled = not reduced
	if reduced then
		snow.Enabled = false
		snow:Clear()
	end
end
ClientSettings.Changed:Connect(updateSettings)
updateSettings()

local elapsed = SNOW_UPDATE_INTERVAL
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < SNOW_UPDATE_INTERVAL or ClientSettings.get().ReducedEffects then return end
	elapsed = 0

	local camera = Workspace.CurrentCamera
	if not camera then return end
	local position = camera.CFrame.Position
	local sheltered = Workspace:Raycast(position, Vector3.yAxis * 16, rayParams) ~= nil
	if sheltered then
		if snow.Enabled then
			snow.Enabled = false
			snow:Clear()
		end
		return
	end
	snowVolume.Position = position + Vector3.yAxis * 14
	snow.Enabled = true
end)
