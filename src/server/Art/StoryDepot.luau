--!strict

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StoryAssets = require(Shared:WaitForChild("StoryAssets"))

local StoryDepot = {}
local DARK_METAL = Color3.fromRGB(45, 51, 48)
local PAPER = Color3.fromRGB(202, 181, 127)
local LOCKERS = {
	{ name = "С. КИМ", color = Color3.fromRGB(103, 112, 68) },
	{ name = "А. ТОКТАРОВ", color = Color3.fromRGB(105, 115, 76) },
	{ name = "М. БЕКОВА", color = Color3.fromRGB(117, 114, 72) },
	{ name = "И. ОРЛОВ", color = Color3.fromRGB(93, 105, 72) },
	{ name = "", color = Color3.fromRGB(99, 109, 80) },
}

local function prop(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame, part.Color = name, size, frame, color
	part.Material = material or Enum.Material.Metal
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Anchored, part.CastShadow = true, false
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Parent = parent
	return part
end

local function surface(part: BasePart, distance: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face = "Artwork", Enum.NormalId.Front
	gui.LightInfluence, gui.MaxDistance = .35, distance
	gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 100
	gui.Parent = part
	return gui
end

local function printImage(parent: Instance, name: string, imageId: string, size: Vector3, frame: CFrame)
	local mount = prop(parent, name, size, frame, DARK_METAL, Enum.Material.Wood)
	local image = Instance.new("ImageLabel")
	image.Name = "StoryImage"
	image.BackgroundTransparency = 1
	image.Position, image.Size = UDim2.fromScale(.025, .025), UDim2.fromScale(.95, .95)
	image.Image, image.ScaleType = imageId, Enum.ScaleType.Fit
	image.Parent = surface(mount, 62)
end

local function nameplate(parent: Instance, frame: CFrame, name: string, index: number)
	local labelPart = prop(parent, "Nameplate", Vector3.new(1.28, .46, .042), frame, PAPER, Enum.Material.SmoothPlastic)
	local gui = surface(labelPart, 34)
	local label = Instance.new("TextLabel")
	label.Size, label.Position = UDim2.fromScale(.92, .84), UDim2.fromScale(.04, .08)
	label.BackgroundTransparency, label.TextScaled = 1, true
	label.Font, label.TextColor3 = Enum.Font.SpecialElite, Color3.fromRGB(66, 48, 29)
	label.Text = name
	label.Parent = gui
	if name ~= "" then
		local stroke = Instance.new("Frame")
		stroke.Size, stroke.Position = UDim2.fromScale(.86, .075), UDim2.fromScale(.07, .53)
		stroke.BorderSizePixel, stroke.Rotation = 0, -8 + index
		stroke.BackgroundColor3 = Color3.fromRGB(112, 52, 40)
		stroke.Parent = gui
	end
end

local function locker(parent: Instance, frame: CFrame, index: number)
	local data = LOCKERS[index]
	prop(parent, "LockerCabinet", Vector3.new(1.65, 5.96, 1.21), frame * CFrame.new(0, 3.08, 0), DARK_METAL)
	prop(parent, "LockerDoor", Vector3.new(1.52, 5.69, .105), frame * CFrame.new(0, 3.09, -.635), data.color)
	nameplate(parent, frame * CFrame.new(0, 4.55, -.71), data.name, index)
	for _, height in { .88, 5.13 } do
		for slot = 0, 2 do
			prop(parent, "LockerVent", Vector3.new(.91, .054, .022), frame * CFrame.new(0, height + slot * .15, -.70), DARK_METAL)
		end
	end
	prop(parent, "LockerHandle", Vector3.new(.12, .48, .11), frame * CFrame.new(.50, 2.89, -.73), Color3.fromRGB(88, 75, 55))
end

function StoryDepot:Start()
	local depot = Workspace:FindFirstChild("Depot")
	if not depot or depot:FindFirstChild("StoryCorner") then return end
	local floor = depot:FindFirstChild("Floor")
	if not (floor and floor:IsA("BasePart")) or floor.Size.X < 44 or floor.Size.Z < 58 then return end

	local art = Instance.new("Folder")
	art.Name = "StoryCorner"
	local frame = floor.CFrame * CFrame.new(floor.Size.X / 2 - 3.7, floor.Size.Y / 2, 18) * CFrame.Angles(0, math.pi / 2, 0)
	prop(art, "StaffWall", Vector3.new(21.4, 8.0, .28), frame * CFrame.new(0, 4, .78),
		Color3.fromRGB(103, 111, 101), Enum.Material.Concrete)
	prop(art, "StaffWallTrim", Vector3.new(21, 2.2, .095), frame * CFrame.new(0, 1.12, .60),
		Color3.fromRGB(62, 82, 74), Enum.Material.SmoothPlastic)
	printImage(art, "ConductorWanted", StoryAssets.JobPoster, Vector3.new(4.28, 4.28, .14),
		frame * CFrame.new(-7.9, 4.29, .53) * CFrame.Angles(0, 0, math.rad(-2)))
	for index in LOCKERS do
		locker(art, frame * CFrame.new(-4.78 + index * 1.68, 0, 0), index)
	end
	printImage(art, "LockerPhoto", StoryAssets.Lockers, Vector3.new(4.55, 2.96, .12),
		frame * CFrame.new(7.94, 4.39, .53) * CFrame.Angles(0, 0, math.rad(2)))

	prop(art, "StaffLampHousing", Vector3.new(4.4, .35, 1.07), frame * CFrame.new(-1.85, 7.76, -2.10), DARK_METAL)
	local lens = prop(art, "StaffLampLens", Vector3.new(3.95, .13, .88), frame * CFrame.new(-1.85, 7.55, -2.10),
		Color3.fromRGB(217, 161, 100), Enum.Material.Neon)
	local light = Instance.new("SurfaceLight")
	light.Face, light.Angle, light.Range = Enum.NormalId.Bottom, 153, 18
	light.Color, light.Brightness, light.Shadows = Color3.fromRGB(248, 190, 128), 1.15, false
	light.Parent = lens
	art.Parent = depot
end

return StoryDepot
