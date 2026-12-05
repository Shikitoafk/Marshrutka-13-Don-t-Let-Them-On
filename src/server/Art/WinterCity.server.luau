--!strict

local Workspace = game:GetService("Workspace")

local PART_LIMIT = 6000
local SNOW = Color3.fromRGB(190, 210, 228)
local HARD_SNOW = Color3.fromRGB(160, 185, 207)
local METAL = Color3.fromRGB(66, 88, 95)
local CONCRETE = Color3.fromRGB(91, 108, 122)
local WINDOW = Color3.fromRGB(36, 52, 65)
local WARM_WINDOW = Color3.fromRGB(189, 153, 94)
local DECOR = "WinterScenery"

local map = Workspace:WaitForChild("Map", 30)
if not map or map:FindFirstChild(DECOR) or not map:FindFirstChild("DepotSpawn") then return end
local city = map:FindFirstChild("City")
local road = map:FindFirstChild("Road")
local stops = map:FindFirstChild("Stops")
if not (city and road and stops) then return end

local parts = 0
for _, item in map:GetDescendants() do
	if item:IsA("BasePart") then parts += 1 end
end
local decor = Instance.new("Folder")
decor.Name = DECOR
decor.Parent = map

local function part(name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material, wedge: boolean?)
	if parts >= PART_LIMIT then return end
	local piece = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	piece.Name, piece.Size, piece.CFrame = name, size, frame
	piece.Color, piece.Material = color, material
	piece.Anchored, piece.CastShadow = true, false
	piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
	piece.Parent = decor
	parts += 1
end

local roads: { BasePart } = {}
for _, item in road:GetChildren() do
	if item:IsA("BasePart") then table.insert(roads, item) end
end
table.sort(roads, function(a, b) return a.Position.X < b.Position.X end)

local function nearestRoad(position: Vector3): Vector3
	local best, distance = position, math.huge
	for _, segment in roads do
		local localPosition = segment.CFrame:PointToObjectSpace(position)
		local edge = math.clamp(localPosition.Z, -segment.Size.Z / 2, segment.Size.Z / 2)
		local center = segment.CFrame:PointToWorldSpace(Vector3.new(0, 0, edge))
		local delta = (center - position).Magnitude
		if delta < distance then best, distance = center, delta end
	end
	return best
end

local rng = Random.new(1313)
local function dressHouse(house: BasePart, detailed: boolean)
	local nearest = nearestRoad(house.Position)
	local side = if house.CFrame:PointToObjectSpace(nearest).X < 0 then -1 else 1
	local x, y, z = house.Size.X, house.Size.Y, house.Size.Z
	local face = house.CFrame * CFrame.new(side * (x / 2 + 0.22), 0, 0)
	house.Color, house.Material = CONCRETE, Enum.Material.Concrete
	local floors = math.clamp(math.floor(y / 7), 1, if detailed then 4 else 2)
	local columns = if detailed then { -1, 0, 1 } else { -0.8, 0.8 }
	for row = 1, floors do
		local height = -y / 2 + (row - 0.5) * y / floors
		for _, column in columns do
			local lit = rng:NextInteger(1, 8) == 1
			local window = face * CFrame.new(0, height, column * z * 0.29)
			part("PanelWindow", Vector3.new(0.12, math.min(2.1, y / floors * 0.43), z * 0.19), window,
				if lit then WARM_WINDOW else WINDOW, if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic)
		end
		if detailed and row < floors then
			part("PanelJoint", Vector3.new(0.055, 0.11, z), face * CFrame.new(-side * 0.10, height + y / floors / 2, 0),
				Color3.fromRGB(66, 80, 92), Enum.Material.Concrete)
		end
	end
	part("SnowParapet", Vector3.new(x + 0.12, 0.18, z + 0.12), house.CFrame * CFrame.new(0, y / 2 + 0.09, 0), SNOW, Enum.Material.Snow)
end

local function winterPine(frame: CFrame, scale: number)
	part("PineTrunk", Vector3.new(0.6, 4.4, 0.6) * scale, frame * CFrame.new(0, 2.2 * scale, 0),
		Color3.fromRGB(72, 63, 59), Enum.Material.Wood)
	for tier = 0, 2 do
		local width, height = (8 - 2 * tier) * scale, (5.2 - 0.8 * tier) * scale
		local center = frame * CFrame.new(0, (5.3 + tier * 2.8) * scale, 0)
		for _, side in { -1, 1 } do
			local crown = center * CFrame.new(0, 0, side * width / 4) * CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
			part("PineCrown", Vector3.new(width, height, width / 2), crown,
				if tier == 2 then HARD_SNOW else Color3.fromRGB(52, 84, 88), Enum.Material.SmoothPlastic, true)
		end
	end
end

for index, segment in roads do
	local width = segment.Size.X / 2
	for _, side in { -1, 1 } do
		local bank = segment.CFrame * CFrame.new(side * (width + 8.3), 0.12 + index % 2 * 0.035, 0)
		part("SnowShoulder", Vector3.new(15.2, 0.16, segment.Size.Z + 2), bank, SNOW, Enum.Material.Snow)
	end
	if index >= #roads * 0.55 and index % 2 == 0 then
		for _, side in { -1, 1 } do
			for tree = 1, 3 do
				local treeFrame = segment.CFrame * CFrame.new(side * rng:NextNumber(33, 49), 0, (tree - 2) * 17)
				winterPine(treeFrame, rng:NextNumber(0.73, 1.2))
			end
		end
	end
end

local shelterTemplate = script.Parent:FindFirstChild("SovietShelter")
local function placeMarketShelter(frame: CFrame): boolean
	if not (shelterTemplate and shelterTemplate:IsA("Model")) then return false end
	local shelter = shelterTemplate:Clone()
	local additions = 0
	for _, item in shelter:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			additions += 1
			item.Anchored, item.CastShadow = true, false
			item.CanCollide, item.CanTouch, item.CanQuery = false, false, false
		end
	end
	if parts + additions > PART_LIMIT then shelter:Destroy() return false end
	shelter:ScaleTo(0.86)
	shelter:PivotTo(frame * CFrame.new(17.8, 0, 0))
	shelter.Parent = decor
	parts += additions
	return true
end

local marketDressed = false
local market: BasePart? = nil
for _, stop in stops:GetChildren() do
	if not stop:IsA("BasePart") or typeof(stop:GetAttribute("StopIndex")) ~= "number" then continue end
	local frame = stop.CFrame * CFrame.new(0, -0.20, 0)
	local index = stop:GetAttribute("StopIndex")
	local first = index == 1
	if first then market, marketDressed = stop, placeMarketShelter(frame) end
	local roofWidth, roofLength = if first and marketDressed then 8.4 else 7.16, if first and marketDressed then 12.2 else 13.1
	local roofX = if first and marketDressed then 17.8 else 16.2
	part("ShelterSnow", Vector3.new(roofWidth, 0.19, roofLength), frame * CFrame.new(roofX, 7.32, 0), SNOW, Enum.Material.Snow)
	part("ShelterApron", Vector3.new(7.7, 0.11, 15.0), frame * CFrame.new(18.9, 0.15, 0), HARD_SNOW, Enum.Material.Snow)
	part("ShelterFascia", Vector3.new(0.15, 0.43, roofLength), frame * CFrame.new(roofX - roofWidth / 2, 6.99, 0), METAL, Enum.Material.Metal)
	part("ShelterTimetable", Vector3.new(0.17, 1.28, 1.70), frame * CFrame.new(19.2, 4.4, 2.4),
		Color3.fromRGB(177, 175, 146), Enum.Material.SmoothPlastic)
	for line = 1, 3 do
		part("TimetableLine", Vector3.new(0.035, 0.045, 1.15), frame * CFrame.new(19.10, 4.08 + 0.18 * line, 2.4),
			Color3.fromRGB(65, 79, 80), Enum.Material.SmoothPlastic)
	end
	part("LitterBin", Vector3.new(1.1, 1.64, 1.1), frame * CFrame.new(17.5, 0.82, 7.2), METAL, Enum.Material.Metal)
	part("LampFooting", Vector3.new(1.03, 1.48, 1.03), frame * CFrame.new(12, 0.74, -9), CONCRETE, Enum.Material.Concrete)
end

local marketPosition = if market then market.Position else nil
local houses = 0
for _, item in city:GetChildren() do
	if not item:IsA("BasePart") then continue end
	if item.Name == "House" then
		dressHouse(item, houses % 3 == 0)
		houses += 1
		if houses % 32 == 0 then task.wait() end
	elseif marketDressed and marketPosition and (item.Position - marketPosition).Magnitude < 25
		and (item.Name == "ShelterRoof" or item.Name == "ShelterWall" or item.Name == "ShelterPost" or item.Name == "Bench")
	then
		-- Навес из Creator Store закрывает исходный вид. Коллизии Greybox продолжают работать.
		item.Transparency = 1
	elseif item.Name == "ShelterRoof" then
		item.Material, item.Color = Enum.Material.Concrete, CONCRETE
	elseif item.Name == "LampPost" or item.Name == "LampArm" then
		item.Material, item.Color = Enum.Material.Metal, METAL
	end
end
