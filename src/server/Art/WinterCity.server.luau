--!strict

local Workspace = game:GetService("Workspace")

local PART_LIMIT = 6000
local SNOW = Color3.fromRGB(190, 210, 228)
local HARD_SNOW = Color3.fromRGB(160, 185, 207)
local METAL = Color3.fromRGB(66, 88, 95)
local CONCRETE = Color3.fromRGB(117, 130, 143)
local WINDOW = Color3.fromRGB(36, 52, 65)
local WARM_WINDOWS = {
	Color3.fromRGB(227, 166, 90),
	Color3.fromRGB(202, 148, 99),
	Color3.fromRGB(184, 179, 151),
}
local SODIUM = Color3.fromRGB(255, 172, 98)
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
	return piece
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
local function dressHouse(house: BasePart, detailed: boolean, tint: Color3?)
	local nearest = nearestRoad(house.Position)
	local side = if house.CFrame:PointToObjectSpace(nearest).X < 0 then -1 else 1
	local x, y, z = house.Size.X, house.Size.Y, house.Size.Z
	local face = house.CFrame * CFrame.new(side * (x / 2 + 0.22), 0, 0)
	house.Color, house.Material = tint or CONCRETE, Enum.Material.Concrete
	local floors = math.clamp(math.floor(y / 5.4), 1, if detailed then 10 else 3)
	local columns = if detailed then { -1.5, -.5, .5, 1.5 } else { -.82, .82 }
	for row = 1, floors do
		local height = -y / 2 + (row - 0.5) * y / floors
		for columnIndex, column in columns do
			local lit = (row == 1 and columnIndex == 1) or rng:NextInteger(1, 4) == 1
			local window = face * CFrame.new(0, height, column * z * 0.218)
			part("PanelWindow", Vector3.new(0.12, math.min(2.7, y / floors * 0.49), z * 0.155), window,
				if lit then WARM_WINDOWS[rng:NextInteger(1, #WARM_WINDOWS)] else WINDOW,
				if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic)
		end
		if detailed and row < floors then
			part("PanelJoint", Vector3.new(0.055, 0.11, z), face * CFrame.new(-side * 0.10, height + y / floors / 2, 0),
				Color3.fromRGB(66, 80, 92), Enum.Material.Concrete)
		end
	end
	part("SnowParapet", Vector3.new(x + 0.12, 0.18, z + 0.12), house.CFrame * CFrame.new(0, y / 2 + 0.09, 0), SNOW, Enum.Material.Snow)
end

local function streetLight(head: BasePart)
	head.Color, head.Material = SODIUM, Enum.Material.Neon
	local light = Instance.new("SpotLight")
	light.Face, light.Angle, light.Range = Enum.NormalId.Bottom, 118, 36
	light.Color, light.Brightness, light.Shadows = SODIUM, 1.05, false
	light.Parent = head
end

local function stopLamp(frame: CFrame)
	part("StopLampPost", Vector3.new(.36, 13, .36), frame * CFrame.new(0, 6.3, 0), METAL, Enum.Material.Metal)
	part("StopLampBracket", Vector3.new(3.5, .22, .36), frame * CFrame.new(1.55, 12.7, 0), METAL, Enum.Material.Metal)
	local lens = part("StopLampLens", Vector3.new(1.2, .25, .66), frame * CFrame.new(3.1, 12.53, 0), SODIUM, Enum.Material.Neon)
	if lens then streetLight(lens) end
end

local function frontage(name: string, frame: CFrame, size: Vector3, tint: Color3)
	local building = part(name, size, frame * CFrame.new(0, size.Y / 2 - .18, 0), tint, Enum.Material.Concrete)
	if building then dressHouse(building, true, tint) end
end

local function sign(name: string, message: string, frame: CFrame, size: Vector3, tint: Color3)
	local board = part(name, size, frame, tint, Enum.Material.SmoothPlastic)
	if not board then return end
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize = Enum.NormalId.Front, Vector2.new(400, 80)
	gui.LightInfluence, gui.MaxDistance = .15, 120
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size, label.Position = UDim2.fromScale(.94, .9), UDim2.fromScale(.03, .05)
	label.BackgroundTransparency, label.TextScaled = 1, true
	label.Text, label.Font = message, Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(246, 227, 193)
	label.Parent = gui
end

local SHELTER_COLORS = {
	Color3.fromRGB(103, 57, 49), Color3.fromRGB(70, 111, 113),
	Color3.fromRGB(137, 97, 59), Color3.fromRGB(62, 83, 105),
	Color3.fromRGB(101, 69, 55), Color3.fromRGB(77, 94, 86),
	Color3.fromRGB(111, 96, 49), Color3.fromRGB(87, 97, 127),
}

local function landmarks(frame: CFrame, index: number)
	local tint = SHELTER_COLORS[index]
	-- Every stop has a silhouette or a landmark in both the street view
	-- and the passenger view. Existing hospital, factory and cemetery stay in place.
	local opposite = frame * CFrame.new(-34, 0, 0)
	if index <= 3 then
		frontage("CourtyardBlock", opposite * CFrame.new(0, 0, 8), Vector3.new(15, if index == 1 then 29 else 48, 48), CONCRETE)
		frontage("CourtyardBlock", opposite * CFrame.new(-16, 0, -43), Vector3.new(20, 52, 42), Color3.fromRGB(93, 106, 125))
	end
	if index == 1 then
		frontage("MarketApartments", frame * CFrame.new(51, 0, -11), Vector3.new(17, 30, 43), Color3.fromRGB(127, 122, 115))
		for stall = -1, 1 do
			local kiosk = frame * CFrame.new(28, 0, stall * 7.8)
			part("MarketKiosk", Vector3.new(5.5, 5.1, 6.4), kiosk * CFrame.new(0, 2.4, 0), tint, Enum.Material.Metal)
			part("MarketAwning", Vector3.new(7, .22, 7.1), kiosk * CFrame.new(-.65, 5.1, 0), SNOW, Enum.Material.Snow)
			part("KioskServingWindow", Vector3.new(.10, 1.65, 3.3), kiosk * CFrame.new(-2.81, 3.2, 0), WARM_WINDOWS[1], Enum.Material.Neon)
		end
	elseif index == 2 then
		part("HospitalEntryCanopy", Vector3.new(6, .42, 10), frame * CFrame.new(38, 5.3, 0), tint, Enum.Material.Metal)
		for _, z in { -16, -10, 10, 16 } do
			part("HospitalWindow", Vector3.new(.2, 2.4, 3.1), frame * CFrame.new(39.85, 7.2, z), WARM_WINDOWS[3], Enum.Material.Neon)
		end
	elseif index == 3 then
		frontage("SchoolWing", frame * CFrame.new(38, 0, 3), Vector3.new(18, 16, 38), Color3.fromRGB(141, 113, 91))
		sign("SchoolPlaque", "ШКОЛА №13", frame * CFrame.new(28.8, 5.5, 3) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(8, 1.35, .12), tint)
	elseif index == 4 then
		for _, side in { -1, 1 } do
			for _, z in { -20, -10, 0, 10, 20 } do
				part("BridgePier", Vector3.new(.78, 2.8, .78), frame * CFrame.new(side * 10.8, 1.2, z), CONCRETE, Enum.Material.Concrete)
			end
			part("BridgeRail", Vector3.new(.26, .24, 42), frame * CFrame.new(side * 10.8, 2.25, 0), tint, Enum.Material.Metal)
		end
	elseif index == 5 then
		for _, z in { -16, -8, 0, 8, 16 } do
			part("FactoryClerestory", Vector3.new(.2, 2.2, 4), frame * CFrame.new(42.8, 13, z), WARM_WINDOWS[2], Enum.Material.Neon)
		end
		frontage("FactoryGatehouse", opposite, Vector3.new(8, 8.2, 14), tint)
	elseif index == 6 then
		part("CemeteryGateLintel", Vector3.new(.4, .65, 6.5), frame * CFrame.new(27.71, 5.05, 0), tint, Enum.Material.Metal)
		for _, z in { -3.1, 3.1 } do
			part("CemeteryGatePier", Vector3.new(.9, 5.1, .9), frame * CFrame.new(27.71, 2.32, z), CONCRETE, Enum.Material.Concrete)
		end
	elseif index == 7 then
		for _, z in { -12, 0, 12 } do
			local transformer = frame * CFrame.new(30, 0, z)
			part("TransformerTank", Vector3.new(6, 4.6, 6.8), transformer * CFrame.new(0, 2.3, 0), METAL, Enum.Material.Metal)
			for fin = -2, 2 do
				part("TransformerFin", Vector3.new(.65, 3.6, .21), transformer * CFrame.new(-3.2, 2.45, fin * .85), tint, Enum.Material.Metal)
			end
			part("TransformerBeacon", Vector3.new(.35, .35, .35), transformer * CFrame.new(0, 5.35, 0), Color3.fromRGB(239, 82, 43), Enum.Material.Neon)
		end
	else
		frontage("DepotGarage", frame * CFrame.new(36, 0, 0), Vector3.new(16, 12, 41), tint)
		for _, z in { -12, 0, 12 } do
			part("DepotGarageDoor", Vector3.new(.25, 6.3, 8.8), frame * CFrame.new(27.8, 2.9, z), METAL, Enum.Material.Metal)
		end
		sign("DepotPlaque", "ДЕПО", frame * CFrame.new(27.6, 8.1, 0) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(7, 1.4, .12), tint)
	end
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
	if not stop:IsA("BasePart") then continue end
	local index = stop:GetAttribute("StopIndex")
	local name = stop:GetAttribute("StopName")
	if typeof(index) ~= "number" or not SHELTER_COLORS[index] or typeof(name) ~= "string" then continue end
	local frame = stop.CFrame * CFrame.new(0, -0.20, 0)
	local first = index == 1
	if first then market, marketDressed = stop, placeMarketShelter(frame) end
	local roofWidth, roofLength = if first and marketDressed then 8.4 else 7.16, if first and marketDressed then 12.2 else 13.1
	local roofX = if first and marketDressed then 17.8 else 16.2
	local tint = SHELTER_COLORS[index]
	part("ShelterSnow", Vector3.new(roofWidth, 0.19, roofLength), frame * CFrame.new(roofX, 7.32, 0), SNOW, Enum.Material.Snow)
	part("ShelterApron", Vector3.new(7.7, 0.11, 15.0), frame * CFrame.new(18.9, 0.15, 0), HARD_SNOW, Enum.Material.Snow)
	part("ShelterFascia", Vector3.new(0.15, 0.47, roofLength), frame * CFrame.new(roofX - roofWidth / 2, 6.99, 0), tint, Enum.Material.Metal)
	sign("ShelterName", name, frame * CFrame.new(roofX - roofWidth / 2 - .12, 7.06, .2) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(math.min(roofLength - 1, 8.4), .78, .15), tint)
	if index % 2 == 0 then
		part("ShelterWindbreak", Vector3.new(4.5, 4.8, .18), frame * CFrame.new(17.12, 2.85, 6.06), tint, Enum.Material.Metal)
	elseif index ~= 1 then
		part("ShelterOverhang", Vector3.new(2.7, .20, 12.15), frame * CFrame.new(12.9, 6.61, 0), tint, Enum.Material.Metal)
	end
	part("ShelterTimetable", Vector3.new(0.17, 1.28, 1.70), frame * CFrame.new(19.2, 4.4, 2.4),
		Color3.fromRGB(177, 175, 146), Enum.Material.SmoothPlastic)
	for line = 1, 3 do
		part("TimetableLine", Vector3.new(0.035, 0.045, 1.15), frame * CFrame.new(19.10, 4.08 + 0.18 * line, 2.4),
			Color3.fromRGB(65, 79, 80), Enum.Material.SmoothPlastic)
	end
	part("LitterBin", Vector3.new(1.1, 1.64, 1.1), frame * CFrame.new(17.5, 0.82, 7.2), METAL, Enum.Material.Metal)
	part("LampFooting", Vector3.new(1.03, 1.48, 1.03), frame * CFrame.new(12, 0.74, -9), CONCRETE, Enum.Material.Concrete)
	stopLamp(frame * CFrame.new(-12, 0, 12))
	if index == 1 or index == 3 then
		stopLamp(frame * CFrame.new(-12, 0, -47))
	end
	landmarks(frame, index)
	if index == 6 then
		for _, z in { -18, 3, 23 } do winterPine(frame * CFrame.new(-34, 0, z), 1.35) end
	end
end

-- Fill the departure view as well as the eight stop views.
if #roads > 1 then
	local departure = roads[2].CFrame * CFrame.new(0, .2, roads[2].Size.Z / 2 - 21)
	frontage("DepartureBlock", departure * CFrame.new(-37, 0, 0), Vector3.new(14, 31, 37), CONCRETE)
	frontage("DepartureBlock", departure * CFrame.new(42, 0, -37), Vector3.new(15, 48, 42), Color3.fromRGB(100, 113, 132))
end

local marketPosition = if market then market.Position else nil
local houses = 0
for _, item in city:GetChildren() do
	if not item:IsA("BasePart") then continue end
	if item.Name == "House" then
		dressHouse(item, houses % 5 == 0)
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
	elseif item.Name == "LampHead" and not item:FindFirstChildWhichIsA("Light") then
		streetLight(item)
	end
end
