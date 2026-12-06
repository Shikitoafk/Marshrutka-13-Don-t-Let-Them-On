--!strict

local Building = {}
local STEEL = Color3.fromRGB(55, 67, 70)
local WALL = Color3.fromRGB(97, 110, 113)
local LOWER_WALL = Color3.fromRGB(47, 77, 76)
local MARKING = Color3.fromRGB(170, 136, 78)
local SNOW = Color3.fromRGB(184, 209, 231)
local AMBER = Color3.fromRGB(236, 186, 125)

function Building.part(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material, solid: boolean?): Part
	local piece = Instance.new("Part")
	piece.Name, piece.Size, piece.CFrame = name, size, frame
	piece.Color, piece.Material = color, material
	piece.TopSurface, piece.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	piece.Anchored, piece.CastShadow = true, false
	piece.CanCollide, piece.CanTouch, piece.CanQuery = solid == true, false, solid == true
	piece.Parent = parent
	return piece
end

local function lamp(parent: Instance, frame: CFrame, length: number, range: number, brightness: number, tint: Color3): BasePart
	local housing = Building.part(parent, "LampHousing", Vector3.new(length + .34, .25, .64), frame, STEEL, Enum.Material.Metal)
	local lens = Building.part(parent, "LampTube", Vector3.new(length, .14, .34), frame * CFrame.new(0, -.18, 0),
		tint:Lerp(Color3.fromRGB(142, 114, 87), .25), Enum.Material.Neon)
	local light = Instance.new("SurfaceLight")
	light.Face, light.Brightness, light.Range = Enum.NormalId.Bottom, brightness, range
	light.Color, light.Angle, light.Shadows = tint, 145, false
	light.Parent = lens
	return housing
end

function Building.bay(parent: Instance, depotFrame: CFrame, center: Vector3, index: number)
	local x = depotFrame:PointToObjectSpace(center).X
	for _, side in { -1, 1 } do
		Building.part(parent, "BayStripe", Vector3.new(.16, .018, 22), depotFrame * CFrame.new(x + side * 5.5, .016, -4), MARKING, Enum.Material.SmoothPlastic)
	end
	Building.part(parent, "WheelStop", Vector3.new(5.2, .23, .56), depotFrame * CFrame.new(x, .115, -14.9), STEEL, Enum.Material.Metal)
	local lightZ = if index % 2 == 0 then 8 else 1
	local fixture = lamp(parent, depotFrame * CFrame.new(x, 10.9, lightZ) * CFrame.Angles(0, math.pi / 2, 0), 4.4, 20, 1.15, AMBER)
	if index == 3 then
		local bounce = Instance.new("SurfaceLight")
		bounce.Face, bounce.Color = Enum.NormalId.Top, Color3.fromRGB(134, 155, 184)
		bounce.Range, bounce.Angle, bounce.Brightness, bounce.Shadows = 28, 156, .54, false
		bounce.Parent = fixture
	end
end

local function yard(parent: Instance, frame: CFrame, halfZ: number)
	local entry = frame * CFrame.new(0, 0, -halfZ)
	Building.part(parent, "SnowYard", Vector3.new(135, .55, 110), entry * CFrame.new(0, -.29, -55), SNOW, Enum.Material.Snow, true)
	Building.part(parent, "YardLane", Vector3.new(12, .028, 98), entry * CFrame.new(0, .017, -49), Color3.fromRGB(62, 77, 94), Enum.Material.Asphalt)
	for _, side in { -1, 1 } do
		for i = 1, 6 do
			local x = side * (8 + i % 3 * 3.2)
			local z = -6 - i * 12.5
			local bank = entry * CFrame.new(x, .02, z) * CFrame.Angles(0, math.rad(i * 17), 0)
			Building.part(parent, "SnowBank", Vector3.new(4 + i % 3, .35 + (i % 2) * .21, 5.8), bank,
				SNOW:Lerp(Color3.fromRGB(133, 163, 194), i % 3 * .12), Enum.Material.Snow).Shape = Enum.PartType.Ball
		end
		for i = 1, 2 do
			local x, z = side * (18 + i * 18), -35 - i * 22
			local height = 15 + i * 8
			local at = entry * CFrame.new(x, height / 2, z)
			Building.part(parent, "YardBlock", Vector3.new(13, height, 9.5), at, Color3.fromRGB(65, 82, 105), Enum.Material.Concrete)
			Building.part(parent, "RoofSnow", Vector3.new(13.25, .21, 9.7), at * CFrame.new(0, height / 2 + .10, 0), SNOW, Enum.Material.Snow)
			for row = 1, 3 do
				for col = -1, 1 do
					local lit = (row + col + i) % 3 == 0
					Building.part(parent, "YardWindow", Vector3.new(1.85, 1.4, .075), at * CFrame.new(col * 3.05, (row - 2) * 4.7, 4.79),
						if lit then Color3.fromRGB(136, 105, 68) else Color3.fromRGB(31, 44, 62),
						if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic)
				end
			end
		end
	end
	for _, z in { -16, -44 } do
		Building.part(parent, "YardLampPost", Vector3.new(.3, 10.3, .3), entry * CFrame.new(-8, 5.1, z), STEEL, Enum.Material.Metal)
		lamp(parent, entry * CFrame.new(-7, 10.1, z), 2, 24, .9, Color3.fromRGB(156, 188, 228))
	end
end

function Building.make(parent: Instance, frame: CFrame, floorSize: Vector3)
	local halfX, halfZ = floorSize.X / 2, floorSize.Z / 2
	local roof = 13.6
	local function block(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material?, solid: boolean?)
		return Building.part(parent, name, size, frame * CFrame.new(x, y, z), color, material or Enum.Material.Concrete, solid)
	end
	block("Roof", Vector3.new(floorSize.X + .8, .65, floorSize.Z), 0, roof, 0, Color3.fromRGB(82, 93, 100))
	for _, z in { -30, -15, 0, 15, 30 } do
		block("RoofBeam", Vector3.new(floorSize.X, .54, .42), 0, roof - .75, z, STEEL, Enum.Material.Metal)
	end
	for _, side in { -1, 1 } do
		local x = side * (halfX - .4)
		block("SideWall", Vector3.new(.72, 7.8, floorSize.Z), x, 3.9, 0, WALL, nil, true)
		block("SideWallTop", Vector3.new(.75, 2.7, floorSize.Z), x, 12.05, 0, WALL, nil, true)
		block("PaintedDado", Vector3.new(.12, 3.45, floorSize.Z - .6), x - side * .40, 1.73, 0, LOWER_WALL)
		for z = -32, 32, 8 do
			block("ClerestoryFrame", Vector3.new(.72, 3.0, 1.05), x, 9.21, z, STEEL, Enum.Material.Metal, true)
			if z < 32 then
				local pane = block("ClerestoryGlass", Vector3.new(.29, 2.75, 7.05), x, 9.22, z + 4,
					Color3.fromRGB(115, 153, 191), Enum.Material.Glass, true)
				pane.Transparency = .58
			end
		end
		for _, z in { -34, -13, 11, 32 } do
			block("SidePillar", Vector3.new(1.05, roof, 1.10), x - side * .57, roof / 2, z, WALL, nil, true)
		end
	end

	block("DispatchWall", Vector3.new(floorSize.X, roof, .68), 0, roof / 2, halfZ - .4, WALL, nil, true)
	block("DispatchDado", Vector3.new(floorSize.X - .6, 3.45, .12), 0, 1.73, halfZ - .8, LOWER_WALL)
	block("DispatchLedge", Vector3.new(floorSize.X - .6, .12, .30), 0, 3.47, halfZ - .92, STEEL, Enum.Material.Metal)
	for _, x in { -31, 0, 31 } do
		lamp(parent, frame * CFrame.new(x, 9.8, halfZ - 6), 4.7, 15.5, 1.15, AMBER)
	end
	for _, x in { -41, 42 } do
		block("WaitingBench", Vector3.new(7.8, .25, 2.4), x, 1.29, halfZ - 6, Color3.fromRGB(92, 77, 61), Enum.Material.Wood, true)
		for _, side in { -1, 1 } do
			block("BenchFoot", Vector3.new(.3, 1.25, 1.8), x + side * 2.8, .63, halfZ - 6, STEEL, Enum.Material.Metal)
		end
	end

	local gateHalfWidth = 15
	local pierLength = halfX - gateHalfWidth
	for _, side in { -1, 1 } do
		block("GateWing", Vector3.new(pierLength, roof, .84), side * (halfX + gateHalfWidth) / 2, roof / 2, -halfZ + .44, WALL, nil, true)
		block("GateWingDado", Vector3.new(pierLength, 3.45, .12), side * (halfX + gateHalfWidth) / 2, 1.73, -halfZ + .92, LOWER_WALL)
		block("GateJamb", Vector3.new(.82, 9.9, 1.07), side * gateHalfWidth, 4.95, -halfZ + .58, STEEL, Enum.Material.Metal, true)
		for y = 1, 5 do
			block("GateStripe", Vector3.new(.58, .33, .04), side * gateHalfWidth, y * .64, -halfZ + 1.13, MARKING, Enum.Material.SmoothPlastic)
		end
	end
	block("GateLintel", Vector3.new(31, 3.5, 1), 0, 11.85, -halfZ + .5, STEEL, Enum.Material.Metal, true)
	for row = 1, 6 do
		block("ShutterSlat", Vector3.new(29.6, .10, .12), 0, 9.9 + row * .28, -halfZ + 1.03, WALL, Enum.Material.Metal)
	end
	block("GateThreshold", Vector3.new(29.6, .065, .75), 0, .035, -halfZ + .3, STEEL, Enum.Material.DiamondPlate)
	lamp(parent, frame * CFrame.new(0, 11.45, -halfZ + 5), 5.8, 22, .87, AMBER)
	yard(parent, frame, halfZ)
end

return Building
