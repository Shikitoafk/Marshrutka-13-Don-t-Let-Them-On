--!strict

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Building = require(script.Building)
local Signs = require(script.Signs)

local Depot = {}
local PART_LIMIT = 3000
local TRIM = Color3.fromRGB(54, 58, 62)
local PAINT = Color3.fromRGB(228, 182, 89)
local WINDOW = Color3.fromRGB(145, 163, 173)

local function hideSpawnSurface(spawn: SpawnLocation)
	spawn.Transparency, spawn.CastShadow = 1, false
	for _, child in spawn:GetChildren() do
		if child:IsA("Decal") then child.Transparency = 1 end
	end
end

local function hideTemplateSpawn(floor: BasePart)
	local spawn = Workspace:FindFirstChild("SpawnLocation")
	if not (spawn and spawn:IsA("SpawnLocation") and spawn.Anchored and spawn.Neutral
		and spawn.Material == Enum.Material.Plastic and spawn.Color == Color3.fromRGB(163, 162, 165)
		and spawn.Shape == Enum.PartType.Block and spawn.Size.Y == 1) then return end
	local at = floor.CFrame:PointToObjectSpace(spawn.Position)
	-- The old template pad intersects the depot floor. Remove its raised
	-- surface once the real floor exists, while keeping the spawn available.
	if math.abs(at.X) + spawn.Size.X / 2 > floor.Size.X / 2
		or math.abs(at.Z) + spawn.Size.Z / 2 > floor.Size.Z / 2
		or math.abs(at.Y - floor.Size.Y / 2 - spawn.Size.Y / 2) > .1 then return end
	hideSpawnSurface(spawn)
	spawn.CanCollide, spawn.CanQuery = false, false
end

local function parkGazelle(template: Model, parent: Instance, body: BasePart, index: number)
	local visual = template:Clone()
	visual.Name = `Gazelle{index}`
	-- Keep the wheels on the Body's floor and fit the original bay. The
	-- rear door of the scaled shell lines up with the existing prompt point.
	local frame = body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0)
	local scale = body.Size / Vector3.new(10.55, 12.41, 34.22)
	for _, mesh in visual:GetChildren() do
		if not mesh:IsA("MeshPart") then continue end
		local localFrame = mesh.CFrame
		mesh.Size *= scale
		mesh.CFrame = frame * CFrame.new(localFrame.Position * scale) * localFrame.Rotation
		mesh.Anchored, mesh.CastShadow = true, false
		mesh.CanCollide, mesh.CanTouch, mesh.CanQuery = false, false, false
	end
	visual.Parent = parent
	local function doorPiece(name: string, size: Vector3, at: Vector3, color: Color3, alpha: number?)
		local piece = Building.part(visual, name, size * scale, frame * CFrame.new(at * scale), color, Enum.Material.SmoothPlastic)
		piece.Transparency = alpha or 0
	end
	for _, z in { -10, 8 } do
		doorPiece("DoorSkin", Vector3.new(.22, 3.45, 3.96), Vector3.new(5.34, 4.4, z), PAINT)
		doorPiece("DoorGlass", Vector3.new(.10, 3.21, 3.66), Vector3.new(5.26, 7.64, z), WINDOW, .86)
		for _, edge in { -1, 1 } do
			doorPiece("DoorJamb", Vector3.new(.22, 3.46, .16), Vector3.new(5.29, 7.63, z + edge * 1.92), TRIM)
		end
		doorPiece("DoorHeader", Vector3.new(.22, .24, 3.96), Vector3.new(5.24, 9.36, z), PAINT)
		doorPiece("DoorHandle", Vector3.new(.14, .13, .58), Vector3.new(5.51, 5.77, z + 1.16), TRIM)
	end
	for _, z in { -7, 2, 10 } do
		Building.part(visual, "CabinLamp", Vector3.new(1.5, .12, .65) * scale,
			frame * CFrame.new(Vector3.new(0, 9.7, z) * scale), Color3.fromRGB(199, 121, 58), Enum.Material.Neon)
	end
	Signs.routePlate(visual, frame * CFrame.new(Vector3.new(2.1, 8.18, -15.18) * scale) * CFrame.Angles(math.rad(18), 0, 0),
		Config.ROUTE_NUMBER)
end

function Depot:Start()
	local depot = Workspace:FindFirstChild("Depot")
	local template = script:FindFirstChild("GazelleV2")
	if not (depot and template and template:IsA("Model")) or depot:FindFirstChild("DepotArtwork") then return end
	local floor = depot:FindFirstChild("Floor")
	local spawn = depot:FindFirstChild("Spawn")
	local buses = depot:FindFirstChild("Buses")
	if not (floor and floor:IsA("BasePart") and spawn and spawn:IsA("SpawnLocation") and buses) then return end

	local bays: { Signs.Bay } = {}
	for index = 1, Config.LOBBY_BUSES do
		local bus = buses:FindFirstChild(`Bus{index}`)
		local body = if bus and bus:IsA("Model") then bus.PrimaryPart else nil
		local door = if bus then bus:FindFirstChild("Door") else nil
		if not (bus and bus:IsA("Model") and body and door and door:IsA("BasePart")) then return end
		table.insert(bays, { bus = bus, body = body, door = door })
	end
	local art = Instance.new("Folder")
	art.Name = "DepotArtwork"
	local frame = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)
	Building.make(art, frame, floor.Size)
	local first = bays[1].body
	Building.driveAisle(art, frame, floor.Size, first.Position + first.CFrame.LookVector * (first.Size.Z / 2))
	for index, bay in bays do
		parkGazelle(template, art, bay.body, index)
		local strip, light = Building.bay(art, bay.body, bay.door, index)
		Signs.bay(art, bay, index, Config.MAX_PLAYERS_PER_BUS, strip, light)
	end

	local count = 0
	for _, container in { depot, art } do
		for _, item in container:GetDescendants() do
			if item:IsA("BasePart") then count += 1 end
		end
	end
	-- The lobby has its own budget, independent of the route place.
	if count + Signs.PART_COUNT > PART_LIMIT then
		art:Destroy()
		warn("[DepotArt] Бюджет депо превышен")
		return
	end

	Signs.make(art, frame, floor.Size, bays, Config.ROUTE_NUMBER, Config.STOP_NAMES, Config.MAX_PLAYERS_PER_BUS)
	art.Parent = depot
	for _, bay in bays do
		bay.body.Transparency, bay.body.CastShadow = 1, false
		bay.door.Transparency, bay.door.CastShadow = 1, false
	end
	hideSpawnSurface(spawn)
	if floor.CanCollide then
		-- The depot floor supports players. Keep this pad enabled for spawning.
		spawn.CanCollide, spawn.CanQuery = false, false
		hideTemplateSpawn(floor)
	end
	floor.Color, floor.Material = Color3.fromRGB(105, 107, 106), Enum.Material.Concrete
end

return Depot
