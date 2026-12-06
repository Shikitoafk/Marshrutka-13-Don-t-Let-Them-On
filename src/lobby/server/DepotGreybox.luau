--!strict
-- L01: заглушка депо в месте-лобби, если Workspace.Depot нет (как GreyboxService для игры). GX потом заменит вид,
-- контракт — точки: Depot.Spawn и Depot.Buses.Bus1..LOBBY_BUSES (Model с PrimaryPart «Body» и частью «Door»).

local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local DepotGreybox = {}

local GAP = 16 -- studs между маршрутками на стоянке
local ASPHALT = Color3.fromRGB(45, 45, 50)
local BODY = Color3.fromRGB(235, 200, 60)
local DOOR = Color3.fromRGB(60, 60, 70)

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Anchored = name, size, cframe, color, true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Строит депо синхронно в Init: PartyService в Start уже находит маршрутки.
function DepotGreybox:Init(_services: { [string]: any })
	if Workspace:FindFirstChild("Depot") then
		return
	end
	local depot = Instance.new("Folder")
	depot.Name = "Depot"
	local width = Config.LOBBY_BUSES * GAP + 20
	part(depot, "Floor", Vector3.new(width, 1, 80), CFrame.new(0, -0.5, 0), ASPHALT)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name, spawn.Size, spawn.CFrame, spawn.Anchored = "Spawn", Vector3.new(10, 1, 10), CFrame.new(0, 0.5, 28), true
	spawn.Neutral, spawn.Duration = true, 0
	spawn.Parent = depot
	local buses = Instance.new("Folder")
	buses.Name = "Buses"
	buses.Parent = depot
	for i = 1, Config.LOBBY_BUSES do
		local x = (i - (Config.LOBBY_BUSES + 1) / 2) * GAP
		local bus = Instance.new("Model")
		bus.Name = `Bus{i}`
		local body = part(bus, "Body", Vector3.new(7, 7, 18), CFrame.new(x, 3.5, -5), BODY)
		part(bus, "Door", Vector3.new(0.4, 5.5, 3), CFrame.new(x + 3.7, 3, -1), DOOR)
		bus.PrimaryPart = body
		bus.Parent = buses
	end
	depot.Parent = Workspace
end

return DepotGreybox
