--!strict

local Workspace = game:GetService("Workspace")

local StoryDepot = {}
local DARK_METAL = Color3.fromRGB(45, 51, 48)
local PAPER = Color3.fromRGB(202, 181, 127)
local LOCKER_SPACING = 1.68
local LOCKERS = {
	{ name = "КИМ", color = Color3.fromRGB(103, 112, 68) },
	{ name = "ТОКТАРОВ", color = Color3.fromRGB(105, 115, 76) },
	{ name = "БЕКОВА", color = Color3.fromRGB(117, 114, 72) },
	{ name = "ОРЛОВ", color = Color3.fromRGB(93, 105, 72) },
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

local function poster(parent: Instance, frame: CFrame)
	prop(parent, "Pinboard", Vector3.new(3.42, 3.37, .17), frame, Color3.fromRGB(118, 91, 65), Enum.Material.Wood)
	local skewed = frame * CFrame.new(-.15, -.08, -.117) * CFrame.Angles(0, 0, math.rad(-9))
	local sheet = prop(parent, "ConductorWanted", Vector3.new(1.91, 2.57, .028), skewed,
		Color3.fromRGB(207, 185, 137), Enum.Material.SmoothPlastic)
	-- Folded corners and crossing creases catch the workshop light differently.
	prop(parent, "FoldedCorner", Vector3.new(.36, .20, .032),
		skewed * CFrame.new(.715, -1.15, -.031) * CFrame.Angles(math.rad(21), 0, math.rad(-12)),
		Color3.fromRGB(165, 141, 105), Enum.Material.SmoothPlastic)
	prop(parent, "Tape", Vector3.new(.54, .18, .026),
		skewed * CFrame.new(-.60, 1.27, -.03) * CFrame.Angles(0, 0, math.rad(15)),
		Color3.fromRGB(171, 146, 102), Enum.Material.SmoothPlastic)
	prop(parent, "Tape", Vector3.new(.44, .145, .026),
		skewed * CFrame.new(.71, -1.21, -.038) * CFrame.Angles(0, 0, math.rad(-18)),
		Color3.fromRGB(159, 134, 93), Enum.Material.SmoothPlastic)

	local face = surface(sheet, 35)
	face.LightInfluence = .78
	local function ink(content: string, y: number, h: number, color: Color3, font: Enum.Font)
		local label = Instance.new("TextLabel")
		label.Text, label.TextColor3, label.Font = content, color, font
		label.BackgroundTransparency, label.TextScaled = 1, true
		label.Position, label.Size = UDim2.fromScale(.08, y), UDim2.fromScale(.84, h)
		label.Parent = face
		return label
	end
	local black = Color3.fromRGB(52, 37, 24)
	ink("ТРЕБУЕТСЯ\nКОНДУКТОР", .095, .27, black, Enum.Font.GothamBlack)
	ink("Ночной маршрут №13\nОплата ежедневно\nОпыт не нужен", .41, .32, black, Enum.Font.GothamMedium)
	local aside = ink("опять?..", .78, .115, Color3.fromRGB(100, 51, 36), Enum.Font.SpecialElite)
	aside.Rotation = -8
	for _, spec in { { .18, .37, .64, -12 }, { -.07, .64, .77, 14 }, { .42, .32, .52, 67 } } do
		local crease = Instance.new("Frame")
		crease.AnchorPoint = Vector2.new(.5, .5)
		crease.Position, crease.Size = UDim2.fromScale(spec[2], spec[1] + .2), UDim2.fromScale(spec[3], .012)
		crease.BackgroundColor3, crease.BackgroundTransparency = Color3.fromRGB(103, 81, 55), .47
		crease.BorderSizePixel, crease.Rotation = 0, spec[4]
		crease.Parent = face
	end
end

local function nameplate(parent: Instance, frame: CFrame, name: string, index: number)
	local labelPart = prop(parent, "Nameplate", Vector3.new(1.46, .68, .043), frame, PAPER, Enum.Material.SmoothPlastic)
	local gui = surface(labelPart, 48)
	local label = Instance.new("TextLabel")
	label.Size, label.Position = UDim2.fromScale(.91, .78), UDim2.fromScale(.045, .08)
	label.BackgroundTransparency, label.TextScaled = 1, true
	label.Font, label.TextColor3 = Enum.Font.GothamBlack, Color3.fromRGB(44, 33, 24)
	label.Text = name
	label.Parent = gui
	if name ~= "" then
		local stroke = Instance.new("Frame")
		stroke.Size, stroke.Position = UDim2.fromScale(.93, .127), UDim2.fromScale(.035, .59)
		stroke.BorderSizePixel, stroke.Rotation = 0, -21 + index * 3
		stroke.BackgroundColor3 = Color3.fromRGB(164, 48, 37)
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
	poster(art, frame * CFrame.new(-6.76, 4.18, .55))
	local firstLocker = -4.78 + LOCKER_SPACING
	for index in LOCKERS do
		locker(art, frame * CFrame.new(firstLocker + (index - 1) * LOCKER_SPACING, 0, 0), index)
	end
	local lockerSpan = (#LOCKERS - 1) * LOCKER_SPACING
	local collider = prop(art, "LockerCollider", Vector3.new(lockerSpan + 1.65, 5.96, 1.38),
		frame * CFrame.new(firstLocker + lockerSpan / 2, 3.08, -.085), DARK_METAL)
	collider.Transparency, collider.CanCollide, collider.CanQuery = 1, true, true
	local spots = Instance.new("Folder")
	spots.Name = "NoteSpots"
	for shift = 2, 5 do
		local spot = Instance.new("CFrameValue")
		spot.Name = `Shift{shift}`
		spot.Value = frame * CFrame.new(-4.45 + (shift - 2) * 2.48, .038, -1.82 - (shift % 2) * .34)
			* CFrame.Angles(0, math.rad((shift - 3.5) * 13), 0)
		spot.Parent = spots
	end
	spots.Parent = art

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
