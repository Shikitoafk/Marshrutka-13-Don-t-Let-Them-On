--!strict

local Building = {}
local STEEL = Color3.fromRGB(55, 67, 70)
local WALL = Color3.fromRGB(97, 110, 113)
local LOWER_WALL = Color3.fromRGB(47, 77, 76)
local MARKING = Color3.fromRGB(208, 167, 82)
local SNOW = Color3.fromRGB(184, 209, 231)
local AMBER = Color3.fromRGB(236, 186, 125)
local YARD_WIDTH, YARD_LENGTH = 135, 110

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

local function lamp(parent: Instance, frame: CFrame, length: number, range: number, brightness: number, tint: Color3): (BasePart, SurfaceLight)
	local housing = Building.part(parent, "LampHousing", Vector3.new(length + .34, .25, .64), frame, STEEL, Enum.Material.Metal)
	local lens = Building.part(parent, "LampTube", Vector3.new(length, .14, .34), frame * CFrame.new(0, -.18, 0),
		tint:Lerp(Color3.fromRGB(142, 114, 87), .25), Enum.Material.Neon)
	local light = Instance.new("SurfaceLight")
	light.Face, light.Brightness, light.Range = Enum.NormalId.Bottom, brightness, range
	light.Color, light.Angle, light.Shadows = tint, 145, false
	light.Parent = lens
	return housing, light
end

function Building.bay(parent: Instance, body: BasePart, door: BasePart, index: number): (Part, SurfaceLight)
	local frame = body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0)
	local halfWidth, halfLength = body.Size.X / 2, body.Size.Z / 2
	local stripeX, stripeLength = halfWidth + 1.65, body.Size.Z + 3
	for _, side in { -1, 1 } do
		Building.part(parent, "BayStripe", Vector3.new(.22, .018, stripeLength), frame * CFrame.new(side * stripeX, .025, 0),
			MARKING, Enum.Material.SmoothPlastic)
	end
	Building.part(parent, "BayBackStripe", Vector3.new(stripeX * 2, .018, .23),
		frame * CFrame.new(0, .026, stripeLength / 2), MARKING, Enum.Material.SmoothPlastic)
	Building.part(parent, "WheelStop", Vector3.new(body.Size.X * .74, .23, .56), frame * CFrame.new(0, .115, halfLength + .83),
		STEEL, Enum.Material.Metal)
	local sideDoor = frame:PointToObjectSpace(door.Position)
	local strip = Building.part(parent, "BoardingStrip", Vector3.new(.22, .045, 2.85),
		frame * CFrame.new(sideDoor.X + .76, .05, sideDoor.Z), STEEL, Enum.Material.SmoothPlastic)
	local fixture, light = lamp(parent, frame * CFrame.new(.65, 10.58, sideDoor.Z) * CFrame.Angles(0, math.pi / 2, 0), 4.4, 20, 1.01, AMBER)
	if index == 3 then
		local bounce = Instance.new("SurfaceLight")
		bounce.Face, bounce.Color = Enum.NormalId.Top, Color3.fromRGB(134, 155, 184)
		bounce.Range, bounce.Angle, bounce.Brightness, bounce.Shadows = 28, 156, .54, false
		bounce.Parent = fixture
	end
	return strip, light
end

local function concrete(parent: Instance, frame: CFrame, floorSize: Vector3)
	local halfX, halfZ = floorSize.X / 2, floorSize.Z / 2
	local joint = Color3.fromRGB(62, 67, 67)
	for z = -halfZ + 10, halfZ - 1, 10 do
		Building.part(parent, "SlabJoint", Vector3.new(floorSize.X - 1, .009, .055),
			frame * CFrame.new(0, .007, z), joint, Enum.Material.SmoothPlastic)
	end
	for x = -halfX + 10, halfX - 1, 10 do
		Building.part(parent, "SlabJoint", Vector3.new(.055, .009, floorSize.Z - 1),
			frame * CFrame.new(x, .006, 0), joint, Enum.Material.SmoothPlastic)
	end
	local rng = Random.new(1317)
	for _ = 1, 23 do
		local x = rng:NextNumber(-halfX + 5, halfX - 5)
		local z = rng:NextNumber(-halfZ + 4, halfZ - 4)
		local pose = frame * CFrame.new(x, .017, z) * CFrame.Angles(0, rng:NextNumber(-.6, .6), math.pi / 2)
		local stain = Building.part(parent, "ConcreteStain", Vector3.new(.008, rng:NextNumber(.28, 1.28), rng:NextNumber(1.4, 4.1)),
			pose, Color3.fromRGB(52, 51, 44), Enum.Material.SmoothPlastic)
		stain.Shape, stain.Transparency = Enum.PartType.Cylinder, .61
	end
end

function Building.driveAisle(parent: Instance, frame: CFrame, floorSize: Vector3, nose: Vector3)
	local firstEdge = frame:PointToObjectSpace(nose).Z - 4
	local length = floorSize.X - 5
	for _, z in { firstEdge, firstEdge - 11.5 } do
		Building.part(parent, "AisleEdge", Vector3.new(length, .018, .21),
			frame * CFrame.new(0, .024, z), MARKING, Enum.Material.SmoothPlastic)
	end
	for _, x in { -27, -14, 14, 27 } do
		Building.part(parent, "AisleDash", Vector3.new(4.4, .018, .16),
			frame * CFrame.new(x, .023, firstEdge - 5.75), Color3.fromRGB(160, 155, 130), Enum.Material.SmoothPlastic)
	end
	local arrow = frame * CFrame.new(0, .027, firstEdge - 6.45)
	Building.part(parent, "ExitArrow", Vector3.new(.34, .018, 3.75), arrow, MARKING, Enum.Material.SmoothPlastic)
	for _, side in { -1, 1 } do
		Building.part(parent, "ExitArrowWing", Vector3.new(.34, .018, 1.65),
			arrow * CFrame.new(side * .52, .002, -1.54) * CFrame.Angles(0, -side * math.rad(42), 0),
			MARKING, Enum.Material.SmoothPlastic)
	end
end

local function pitchedRoof(parent: Instance, frame: CFrame, floorSize: Vector3, eaves: number)
	local half = floorSize.X / 2
	local rise = 5.3
	local peak = eaves + rise
	local pitch = math.atan2(rise, half)
	local span = math.sqrt(half * half + rise * rise)
	for _, side in { -1, 1 } do
		local slope = frame * CFrame.new(side * half * .5, eaves + rise * .5, 0) * CFrame.Angles(0, 0, -side * pitch)
		Building.part(parent, "RoofSlope", Vector3.new(span + .62, .42, floorSize.Z + 1.1), slope,
			Color3.fromRGB(106, 114, 118), Enum.Material.Metal, true)
	end
	local beamColor = Color3.fromRGB(85, 100, 103)
	local function brace(a: Vector3, b: Vector3, size: number)
		Building.part(parent, "RoofBrace", Vector3.new(size, size, (b - a).Magnitude),
			frame * CFrame.lookAt((a + b) * .5, b), beamColor, Enum.Material.Metal)
	end
	for _, z in { -30, -15, 0, 15, 30 } do
		local bottom = eaves - .70
		brace(Vector3.new(-half, bottom, z), Vector3.new(half, bottom, z), .39)
		for _, side in { -1, 1 } do
			brace(Vector3.new(0, peak, z), Vector3.new(side * half, eaves, z), .35)
			for i = 0, 2 do
				local x0, x1 = side * half * i / 3, side * half * (i + 1) / 3
				local top = eaves + rise * (1 - i / 3)
				brace(Vector3.new(x0, top, z), Vector3.new(x1, bottom, z), .20)
				if i ~= 0 or side == 1 then
					brace(Vector3.new(x0, top, z), Vector3.new(x0, bottom, z), .20)
				end
			end
		end
	end
end

local function yard(parent: Instance, frame: CFrame, halfZ: number)
	local entry = frame * CFrame.new(0, 0, -halfZ)
	Building.part(parent, "SnowYard", Vector3.new(YARD_WIDTH, .55, YARD_LENGTH),
		entry * CFrame.new(0, -.29, -YARD_LENGTH / 2), SNOW, Enum.Material.Snow, true)
	Building.part(parent, "YardLane", Vector3.new(12, .028, 98), entry * CFrame.new(0, .017, -49), Color3.fromRGB(62, 77, 94), Enum.Material.Asphalt)
	local wall = Color3.fromRGB(91, 102, 108)
	local coping = SNOW:Lerp(Color3.fromRGB(94, 118, 149), .29)
	local boundary = YARD_WIDTH / 2 - 2.5
	local function fence(pose: CFrame, width: number)
		Building.part(parent, "YardWall", Vector3.new(width, 5.4, .48), pose * CFrame.new(0, 2.7, 0), wall, Enum.Material.Concrete, true)
		Building.part(parent, "SnowCoping", Vector3.new(width + .08, .18, .72), pose * CFrame.new(0, 5.43, 0), coping, Enum.Material.Snow)
		local bays = math.ceil(width / 18)
		for i = 0, bays do
			local x = (i / bays - .5) * (width - .88)
			Building.part(parent, "YardPier", Vector3.new(.64, 5.64, .83), pose * CFrame.new(x, 2.82, .04), STEEL, Enum.Material.Concrete)
			Building.part(parent, "PierSnow", Vector3.new(.89, .14, .96), pose * CFrame.new(x, 5.70, .04), SNOW, Enum.Material.Snow)
		end
	end
	fence(entry * CFrame.new(0, 0, -YARD_LENGTH + 2), boundary * 2)
	local eastWest = YARD_LENGTH - 3
	for _, side in { -1, 1 } do
		fence(entry * CFrame.new(side * boundary, 0, -1 - eastWest / 2) * CFrame.Angles(0, math.pi / 2, 0), eastWest)
		local shoulder = boundary - 11
		fence(entry * CFrame.new(side * shoulder, 0, -1), (boundary - shoulder) * 2)
		local apron = entry * CFrame.new(side * 13.25, .45, -5.5)
		Building.part(parent, "DepotBollard", Vector3.new(.44, 1.85, .44), apron, Color3.fromRGB(89, 111, 115), Enum.Material.Metal, true)
		Building.part(parent, "BollardBand", Vector3.new(.46, .25, .46), apron * CFrame.new(0, .62, 0),
			Color3.fromRGB(179, 135, 67), Enum.Material.SmoothPlastic)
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
	lamp(parent, entry * CFrame.new(0, 10.5, -.30), 4.2, 24, .9, Color3.fromRGB(215, 177, 132))
end

function Building.make(parent: Instance, frame: CFrame, floorSize: Vector3)
	local halfX, halfZ = floorSize.X / 2, floorSize.Z / 2
	local roof = 13.6
	local function block(name: string, size: Vector3, x: number, y: number, z: number, color: Color3, material: Enum.Material?, solid: boolean?)
		return Building.part(parent, name, size, frame * CFrame.new(x, y, z), color, material or Enum.Material.Concrete, solid)
	end
	pitchedRoof(parent, frame, floorSize, roof)
	concrete(parent, frame, floorSize)
	for _, z in { -halfZ + .45, halfZ - .45 } do
		for _, side in { -1, 1 } do
			local gable = frame * CFrame.new(side * halfX * .5, roof + 2.65, z)
			local panel = Instance.new("WedgePart")
			panel.Name = "Gable"
			panel.Size = Vector3.new(.6, 5.3, halfX)
			panel.CFrame = gable * CFrame.Angles(0, -side * math.pi / 2, 0)
			panel.Color, panel.Material = WALL, Enum.Material.Metal
			panel.Anchored, panel.CastShadow = true, false
			panel.CanCollide, panel.CanQuery, panel.CanTouch = false, false, false
			panel.Parent = parent
		end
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
