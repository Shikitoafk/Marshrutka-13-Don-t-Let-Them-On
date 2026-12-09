--!strict

local Players = game:GetService("Players")

local function tuneFlashlight(instance: Instance)
	if not instance:IsA("Tool") or instance:GetAttribute("ConductorFlashlight") ~= true then return end

	local lens = instance:FindFirstChild("Lens")
	if not (lens and lens:IsA("BasePart")) then return end
	local aim = lens:FindFirstChild("Aim")
	local light = if aim then aim:FindFirstChild("Lamp") else nil
	if not (light and light:IsA("SpotLight")) then return end

	-- The local viewmodel inherits this brightness, including when it pulses.
	-- Keep the cosmetic beam hue and soften the glowing lens in the foreground.
	light.Brightness = 2
	lens.Color = light.Color:Lerp(Color3.new(), 0.35)
end

local function watchCharacter(character: Model)
	character.ChildAdded:Connect(tuneFlashlight)
	for _, child in character:GetChildren() do
		tuneFlashlight(child)
	end
end

local function watchPlayer(player: Player)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then watchCharacter(player.Character) end
end

Players.PlayerAdded:Connect(watchPlayer)
for _, player in Players:GetPlayers() do
	watchPlayer(player)
end
