--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

local ArtConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ArtConfig"))
local Outfit = require(script.Parent.Parent.Outfit)

local skinTones = {
	Color3.fromRGB(234, 192, 158),
	Color3.fromRGB(198, 145, 105),
	Color3.fromRGB(141, 95, 64),
	Color3.fromRGB(255, 220, 190),
}

local existing = ServerStorage:FindFirstChild("PassengerRigs")
if existing and (not existing:IsA("Folder") or #existing:GetChildren() > 0) then return end
local rigs = existing or Instance.new("Folder")
rigs.Name = "PassengerRigs"
rigs.Parent = ServerStorage

-- Готовим шаблоны вне игрового потока. Пустая папка даёт PassengerService обычный R15.
for _, wardrobe in ArtConfig.PassengerWardrobes do
	task.spawn(function()
		local variant = 0
		for _, shirt in wardrobe.Shirts do
			for _, pants in wardrobe.Pants do
				for _, styled in { true, false } do
					variant += 1
					local model, problem = Outfit.createPassenger({
						Shirt = shirt,
						Pants = pants,
						Hat = if styled then wardrobe.Hat else nil,
						Hair = if styled then wardrobe.Hair else nil,
						Skin = skinTones[math.ceil(variant / 2)],
						Color = wardrobe.Color,
					})
					if model then
						model.Name = `{wardrobe.Name}{variant}`
						model.Parent = rigs
					elseif RunService:IsStudio() then
						warn(`[PassengerWardrobe] {wardrobe.Name}{variant}: {problem}`)
					end
				end
			end
		end
	end)
end
