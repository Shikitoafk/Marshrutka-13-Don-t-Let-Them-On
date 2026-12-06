--!strict

local Building = require(script.Parent.Building)
local Signs = {}

export type Bay = { bus: Model, body: BasePart, door: BasePart }
Signs.PART_COUNT = 4

local INK = Color3.fromRGB(27, 34, 37)
local PAPER = Color3.fromRGB(222, 207, 168)
local WHITE = Color3.fromRGB(246, 227, 182)
local GOLD = Color3.fromRGB(238, 175, 88)
local GREEN = Color3.fromRGB(180, 203, 159)
local STEEL = Color3.fromRGB(39, 47, 48)
local BOARDING = Color3.fromRGB(175, 236, 187)
local AMBER_LIGHT = Color3.fromRGB(236, 186, 125)

local function faceOf(board: BasePart, face: Enum.NormalId, background: Color3, distance: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.CanvasSize = Vector2.new(board.Size.X * 80, board.Size.Y * 80)
	gui.LightInfluence, gui.MaxDistance = .23, distance
	gui.Parent = board
	local inset = Instance.new("Frame")
	inset.Name = "Face"
	inset.Size, inset.Position = UDim2.fromScale(.975, .94), UDim2.fromScale(.0125, .03)
	inset.BackgroundColor3, inset.BorderSizePixel = background, 0
	inset.Parent = gui
	return gui
end

local function surface(parent: Instance, name: string, frame: CFrame, size: Vector3, background: Color3, distance: number): SurfaceGui
	local board = Building.part(parent, name, size, frame, STEEL, Enum.Material.Metal)
	return faceOf(board, Enum.NormalId.Front, background, distance)
end

local function text(parent: Instance, name: string, content: string, x: number, y: number, width: number, height: number,
	color: Color3, font: Enum.Font): TextLabel
	local label = Instance.new("TextLabel")
	label.Name, label.Text, label.Font = name, content, font
	label.Position, label.Size = UDim2.fromScale(x, y), UDim2.fromScale(width, height)
	label.BackgroundTransparency, label.TextScaled = 1, true
	label.TextColor3, label.TextXAlignment = color, Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function title(gui: SurfaceGui, name: string, en: string, main: Color3, secondary: Color3)
	local face = gui:FindFirstChild("Face") :: Frame
	text(face, "Title", name, .055, .06, .90, .16, main, Enum.Font.GothamBold)
	text(face, "Subtitle", en, .055, .22, .90, .075, secondary, Enum.Font.GothamMedium)
	return face
end

local function availability(bus: Model, seats: number): (number, boolean, boolean)
	local taken, starts = bus:GetAttribute("Taken"), bus:GetAttribute("StartsAt")
	return if typeof(taken) == "number" then math.clamp(taken, 0, seats) else 0,
		bus:GetAttribute("Open") == false, typeof(starts) == "number" and starts > 0
end

local function observe(bus: Model, owner: Instance, refresh: () -> ())
	local connections: { RBXScriptConnection } = {}
	for _, attribute in { "Taken", "Open", "StartsAt" } do
		table.insert(connections, bus:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	owner.Destroying:Once(function()
		for _, connection in connections do connection:Disconnect() end
	end)
	refresh()
end

function Signs.bay(parent: Instance, bay: Bay, index: number, seats: number, strip: Part, lamp: SurfaceLight)
	local ground = bay.body.CFrame * CFrame.new(0, -bay.body.Size.Y / 2, 0)
	local door = ground:PointToObjectSpace(bay.door.Position)
	local frame = ground * CFrame.new(door.X - 1.1, 8.45, door.Z)
	local board = Building.part(parent, "BayNumber", Vector3.new(5.65, 1.58, .19), frame, STEEL, Enum.Material.Metal)
	for _, x in { -2.15, 2.15 } do
		Building.part(parent, "BaySignHanger", Vector3.new(.075, 4.2, .09), frame * CFrame.new(x, 2.88, 0), STEEL, Enum.Material.Metal)
	end
	local rows: { TextLabel } = {}
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = faceOf(board, side, INK, 63)
		local face = gui:FindFirstChild("Face") :: Frame
		local number = text(face, "Bay", string.format("БОКС %02d", index), .05, .065, .90, .25, WHITE, Enum.Font.GothamMedium)
		number.TextXAlignment = Enum.TextXAlignment.Center
		local row = text(face, "Availability", "", .04, .34, .92, .58, BOARDING, Enum.Font.GothamBold)
		row.TextXAlignment = Enum.TextXAlignment.Center
		table.insert(rows, row)
	end
	observe(bay.bus, board, function()
		local taken, closed, leaving = availability(bay.bus, seats)
		local canBoard = taken < seats and not closed and not leaving
		local action = if taken == seats then "Занято" elseif leaving then "В рейс" elseif closed then "Для друзей" else "Садись"
		for _, row in rows do
			row.Text = `{action} — {taken}/{seats}`
			row.TextColor3 = if canBoard then BOARDING else GOLD
		end
		strip.Color = if canBoard then Color3.fromRGB(98, 184, 132) else STEEL
		strip.Material = if canBoard then Enum.Material.Neon else Enum.Material.SmoothPlastic
		lamp.Color = if canBoard then AMBER_LIGHT:Lerp(BOARDING, .24) else AMBER_LIGHT
		lamp.Brightness = if canBoard then 1.34 else .84
	end)
end

function Signs.routePlate(parent: Instance, frame: CFrame, route: string)
	local gui = surface(parent, "RoutePlate", frame, Vector3.new(1.24, .65, .06), PAPER, 50)
	local face = gui:FindFirstChild("Face") :: Frame
	local label = text(face, "RouteNumber", route, .10, .08, .8, .84, INK, Enum.Font.GothamBold)
	label.TextXAlignment = Enum.TextXAlignment.Center
end

function Signs.make(parent: Instance, frame: CFrame, floorSize: Vector3, bays: { Bay }, route: string, stops: { string }, seats: number)
	local z = floorSize.Z / 2
	local face = surface(parent, "GateTitle", frame * CFrame.new(0, 11.91, -z + 1.14) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(24, 1.23, .14), INK, 96):FindFirstChild("Face") :: Frame
	local gateTitle = text(face, "Route", `НОЧНОЕ ДЕПО   /   МАРШРУТ {route}`, .06, .12, .88, .76, GOLD, Enum.Font.GothamBold)
	gateTitle.TextXAlignment = Enum.TextXAlignment.Center

	local departures = title(surface(parent, "Departures", frame * CFrame.new(26, 5.35, z - 1.16),
		Vector3.new(17.2, 7.9, .27), INK, 90), "ВЫПУСК НА ЛИНИЮ", "DEPARTURES  /  BAY  ·  SEATS  ·  STATUS", GOLD, WHITE)
	local rowHeight = .62 / #bays
	for index, bay in bays do
		local row = text(departures, `Bay{index}`, "", .065, .32 + (index - 1) * rowHeight, .875,
			rowHeight * .82, GREEN, Enum.Font.Code)
		observe(bay.bus, row, function()
			local occupied, closed, leaving = availability(bay.bus, seats)
			local status = if occupied >= seats then "FULL" elseif leaving then "DEPARTING" elseif closed then "PRIVATE" elseif occupied > 0 then "BOARDING" else "READY"
			row.Text = string.format("  %02d          %d/%d          %s", index, occupied, seats, status)
			row.TextColor3 = if occupied >= seats or closed or leaving then GOLD else GREEN
		end)
	end

	local schedule = title(surface(parent, "RouteSchedule", frame * CFrame.new(-22.5, 5.58, z - .82),
		Vector3.new(8.25, 4.0, .16), PAPER, 34), `РАСПИСАНИЕ №{route}`, "NIGHT SERVICE  /  STOP ORDER", INK, INK)
	local rows = math.ceil(#stops / 2)
	for index, stop in stops do
		local column = math.floor((index - 1) / rows)
		local row = (index - 1) % rows
		text(schedule, `Stop{index}`, string.format("%02d  %s", index, stop), .06 + column * .47, .34 + row * .53 / rows, .43, .37 / rows,
			INK, Enum.Font.GothamMedium)
	end
	text(schedule, "Departure", "ОТПРАВЛЕНИЕ ПО ГОТОВНОСТИ  /  ON DEMAND", .06, .87, .88, .072, INK, Enum.Font.GothamBold)

	local rules = title(surface(parent, "RulesBoard", frame * CFrame.new(0, 5.1, z - 1.16),
		Vector3.new(17, 6.8, .22), PAPER, 62), `ПРАВИЛА МАРШРУТА {route}`, "NIGHT SHIFT  /  CONDUCTOR'S NOTICE", INK, INK)
	local notices = {
		{ "Садитесь через боковую дверь.", "Board through the side door." },
		{ "Проверяйте пассажиров и билеты.", "Check passengers and their tickets." },
		{ "Высаживайте только аномалии.", "Eject anomalies only." },
	}
	for index, notice in notices do
		local y = .34 + (index - 1) * .19
		text(rules, `Rule{index}`, notice[1], .055, y, .89, .095, INK, Enum.Font.GothamBold)
		text(rules, `Translation{index}`, notice[2], .055, y + .095, .89, .07, INK, Enum.Font.Gotham)
	end
end

return Signs
