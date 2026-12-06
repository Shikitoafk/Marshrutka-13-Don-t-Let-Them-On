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

local function surface(parent: Instance, name: string, frame: CFrame, size: Vector3, background: Color3, distance: number): SurfaceGui
	local board = Building.part(parent, name, size, frame, STEEL, Enum.Material.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(size.X * 80, size.Y * 80)
	gui.LightInfluence, gui.MaxDistance = .23, distance
	gui.Parent = board
	local inset = Instance.new("Frame")
	inset.Name = "Face"
	inset.Size, inset.Position = UDim2.fromScale(.975, .94), UDim2.fromScale(.0125, .03)
	inset.BackgroundColor3, inset.BorderSizePixel = background, 0
	inset.Parent = gui
	return gui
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

function Signs.bay(parent: Instance, frame: CFrame, index: number, route: string)
	local gui = surface(parent, "BayNumber", frame, Vector3.new(3.95, 1.34, .16), INK, 72)
	local face = gui:FindFirstChild("Face") :: Frame
	local label = text(face, "Number", string.format("%02d / %s", index, route), .08, .13, .84, .74, WHITE, Enum.Font.GothamBold)
	label.TextXAlignment = Enum.TextXAlignment.Center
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
		local function refresh()
			local taken = bay.bus:GetAttribute("Taken")
			local occupied = if typeof(taken) == "number" then math.clamp(taken, 0, seats) else 0
			local closed = bay.bus:GetAttribute("Open") == false
			local status = if occupied >= seats then "FULL" elseif closed then "PRIVATE" elseif occupied > 0 then "BOARDING" else "READY"
			row.Text = string.format("  %02d          %d/%d          %s", index, occupied, seats, status)
			row.TextColor3 = if occupied >= seats or closed then GOLD else GREEN
		end
		local takenChanged = bay.bus:GetAttributeChangedSignal("Taken"):Connect(refresh)
		local openChanged = bay.bus:GetAttributeChangedSignal("Open"):Connect(refresh)
		row.Destroying:Once(function()
			takenChanged:Disconnect()
			openChanged:Disconnect()
		end)
		refresh()
	end

	local schedule = title(surface(parent, "RouteSchedule", frame * CFrame.new(-25, 5.2, z - 1.16),
		Vector3.new(16.5, 7.3, .22), PAPER, 62), `РАСПИСАНИЕ · №{route}`, "NIGHT SERVICE  /  STOP ORDER", INK, INK)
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
