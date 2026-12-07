--!strict
-- Пассажиры. Появляются на остановке, когда она стала следующей (StopChanged Approaching). Когда на ней
-- открываются двери: сначала выходят те, кому сюда (или дальше), потом ждущие подходят к двери, заходят
-- в салон, идут по проходу к свободному месту и садятся через Seat:Sit(). За каждого севшего — FARE_PER_PASSENGER.

local HttpService = game:GetService("HttpService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Outfit = require(script.Parent.Parent:WaitForChild("Outfit"))

local WALK_ANIM_ID = "rbxassetid://507777826" -- стандартная R15 анимация ходьбы Roblox
local NPC_WALK_SPEED = 11 -- studs/сек снаружи автобуса
local CABIN_WALK_SPEED = 9 -- studs/сек внутри салона и на ступеньке двери
local BOARD_STAGGER = 0.45 -- сек между входящими, чтобы шли цепочкой, а не друг в друге
local EXIT_STAGGER = 0.35 -- сек между выходящими
local EXIT_BOARD_PAUSE = 0.5 -- сек паузы входящим, если на остановке кто-то выходит
local DOOR_STEP_OUT = 2.5 -- studs от проёма двери наружу (+X), с запасом от кузова ГАЗели
local DOOR_THRESHOLD_IN = 0.6 -- studs внутрь проёма двери на уровне пола салона
local SEAT_APPROACH_FACTOR = 0.85 -- доля шага от прохода к центру сиденья до Sit()
local EXIT_WALK_DIST = 12 -- studs от двери на тротуар перед исчезновением
local AISLE_BACK_Z = 11 -- studs назад от центра автобуса: где в проходе стоит Standing (V02)
local RUNNER_DISTANCE = 50 -- studs за краем остановки (позади автобуса): откуда из темноты бежит опоздавший (V12)
local STAND_STEP = 3
local TURN_SPEED = 14 -- скорость плавного поворота на углах маршрута
local WALK_COLLISION_GROUP = "PassengerWalk"
local SEAT_WAIT_TIMEOUT = 3 -- сек: максимум ждём, если выбранное место ещё освобождается
local SEAT_SIT_RETRIES = 5 -- попыток Seat:Sit после сброса PlatformStand

-- Цвета для простых пассажиров, если в ServerStorage.PassengerRigs пусто.
local SKIN = { Color3.fromRGB(234, 192, 158), Color3.fromRGB(198, 145, 105), Color3.fromRGB(141, 95, 64), Color3.fromRGB(255, 220, 190) }
local CLOTHES = {
	Color3.fromRGB(60, 70, 90), Color3.fromRGB(120, 40, 40), Color3.fromRGB(70, 90, 60), Color3.fromRGB(90, 90, 90),
	Color3.fromRGB(150, 120, 60), Color3.fromRGB(40, 40, 45), Color3.fromRGB(45, 70, 120), Color3.fromRGB(170, 150, 120),
	Color3.fromRGB(95, 60, 90),
}
local HAIR = {
	Color3.fromRGB(25, 22, 20), Color3.fromRGB(60, 40, 28), Color3.fromRGB(105, 72, 45), Color3.fromRGB(200, 170, 110),
	Color3.fromRGB(150, 150, 150), Color3.fromRGB(140, 60, 35),
}

-- Особый пассажир (контролёр, V03): kind — Id аномалии, которой он станет (nil — человек, на аномалию не проверяем).
type Special = { kind: string?, onBoarded: (id: string) -> () }
type Passenger = {
	id: string,
	model: Model,
	humanoid: Humanoid,
	exitStop: number,
	keptExit: number?,
	seat: Seat?,
	special: Special?,
	standing: boolean?,
	standOffset: CFrame?,
	boarding: boolean?,
	walkingToSeat: boolean?,
	runner: boolean?,
	walkToken: number,
	walkTrack: AnimationTrack?,
}

local PassengerService = {}

local registry: { [string]: any } = {}
local onboard: { [string]: Passenger } = {}
local exiting: { [string]: Passenger } = {} -- покидающие салон: тоже убираем в Clear()
local waiting: { [number]: { Passenger } } = {} -- [номер остановки] = ждущие там
local reserved: { [Seat]: boolean } = {} -- места, занятые севшими и идущими к ним
local vacating: { [Seat]: boolean } = {} -- места, с которых выходящие ещё не встали (EXIT_STAGGER)
local passengerLeft = Remotes.Event("PassengerLeft")
local walkAnimation = Instance.new("Animation")
walkAnimation.AnimationId = WALK_ANIM_ID
local walkGroupReady = false

local function pick<T>(list: { T }): T
	return list[math.random(#list)]
end

-- Для разбора в Studio: «никто не сел» отличается от «пассажир не создался».
local function log(text: string)
	if RunService:IsStudio() then
		print(`[Passenger] {text}`)
	end
end

-- Внешность из простых деталей (V11): причёска или шапка (иногда с козырьком), иногда сумка через плечо —
-- люди различаются, а «Близнецы» и «Не та голова» (козырёк смотрит назад) бросаются в глаза.
-- Всё в папке Look: двойник копирует её целиком, у бабушки и контролёра её убирают.
local function dressUp(model: Model)
	local head = model:FindFirstChild("Head")
	local torso = model:FindFirstChild("UpperTorso")
	if not (head and head:IsA("BasePart") and torso and torso:IsA("BasePart")) then
		return
	end
	local look = Instance.new("Folder")
	look.Name = "Look"
	look.Parent = model
	local function add(base: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3)
		Outfit.attach(base, name, size, offset, color).Parent = look
	end
	local s, roll = head.Size, math.random()
	if roll < 0.55 then
		add(head, "Hair", Vector3.new(s.X * 1.06, s.Y * 0.32, s.Z * 1.06), CFrame.new(0, s.Y * 0.4, 0.05), pick(HAIR))
	elseif roll < 0.85 then
		local color = pick(CLOTHES)
		add(head, "Hat", Vector3.new(s.X * 1.15, s.Y * 0.42, s.Z * 1.15), CFrame.new(0, s.Y * 0.48, 0), color)
		if math.random() < 0.5 then
			add(head, "HatVisor", Vector3.new(s.X * 0.9, 0.12, s.Z * 0.45), CFrame.new(0, s.Y * 0.3, -s.Z * 0.65), color)
		end
	end -- остальные — без головного убора
	if math.random() < 0.35 then
		local t = torso.Size
		add(torso, "ShoulderBag", Vector3.new(0.45, 1.1, 1), CFrame.new(t.X / 2 + 0.25, -t.Y * 0.35, 0), pick(CLOTHES))
	end
end

-- Модель пассажира: случайная из ServerStorage.PassengerRigs, иначе простой R15 случайных цветов и внешности.
local function makeModel(): Model?
	local rigs = ServerStorage:FindFirstChild("PassengerRigs")
	local options = if rigs then rigs:GetChildren() else {}
	if #options > 0 then
		local rig = pick(options)
		return if rig:IsA("Model") then rig:Clone() else nil
	end
	local description = Instance.new("HumanoidDescription")
	local skin, legs = pick(SKIN), pick(CLOTHES)
	description.HeadColor, description.LeftArmColor, description.RightArmColor = skin, skin, skin
	description.TorsoColor = pick(CLOTHES)
	description.LeftLegColor, description.RightLegColor = legs, legs
	local ok, model = pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, description, Enum.HumanoidRigType.R15)
	if not ok then
		warn(`[PassengerService] Не удалось создать пассажира: {model}`)
		return nil
	end
	dressUp(model)
	return model
end

local function startWalkAnim(p: Passenger, speed: number)
	if not p.humanoid.Parent then
		return
	end
	local track = p.walkTrack
	if not track then
		local animator = p.humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			local created = Instance.new("Animator")
			created.Parent = p.humanoid
			animator = created
		end
		if not animator then
			return
		end
		local ok, loaded = pcall(animator.LoadAnimation, animator, walkAnimation)
		if not ok or not loaded then
			return
		end
		loaded.Looped = true
		loaded.Priority = Enum.AnimationPriority.Action
		p.walkTrack = loaded
		track = loaded
	end
	if track then
		if not track.IsPlaying then
			pcall(track.Play, track, 0.15)
		end
		pcall(track.AdjustSpeed, track, math.clamp(speed / 14, 0.65, 1.8))
	end
end

local function stopWalkAnim(p: Passenger)
	local track = p.walkTrack
	if track and track.IsPlaying then
		pcall(track.Stop, track, 0.15)
	end
end

local function destroyBodyWeld(body: BasePart, name: string)
	local weld = body:FindFirstChild(name)
	if weld then
		weld:Destroy()
	end
end

local function setCollisionGroup(model: Model, group: string)
	if not walkGroupReady then
		return
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CollisionGroup = group
		end
	end
end

-- Снимает любые внешние сварки с автобусом до якорения/телепорта (иначе якорь остановит автобус).
local function detachFromBus(p: Passenger, body: BasePart)
	local seatPart = p.humanoid.SeatPart
	local seatWeld = if seatPart then seatPart:FindFirstChild("SeatWeld") else nil
	if seatWeld then
		seatWeld:Destroy()
	end
	destroyBodyWeld(body, "StandWeld")
	destroyBodyWeld(body, "WalkWeld")
	local function unlinkIfExternal(joint: Instance, part0: BasePart?, part1: BasePart?)
		if (part0 and not part0:IsDescendantOf(p.model)) or (part1 and not part1:IsDescendantOf(p.model)) then
			joint:Destroy()
		end
	end
	for _, joint in body:GetJoints() do
		if joint:IsA("Weld") then
			unlinkIfExternal(joint, joint.Part0, joint.Part1)
		elseif joint:IsA("WeldConstraint") then
			unlinkIfExternal(joint, joint.Part0, joint.Part1)
		end
	end
	p.humanoid.Sit = false
end

-- Во время шага пассажир не сталкивается с сиденьями/дверями и не толкает автобус; CanQuery оставляем (нужен фонарику).
local function setWalkingPhysics(p: Passenger, body: BasePart)
	for _, item in p.model:GetDescendants() do
		if item:IsA("BasePart") then
			item.CanCollide = false
			item.Massless = true
			if item ~= body then
				item.Anchored = false
			end
		end
	end
	setCollisionGroup(p.model, WALK_COLLISION_GROUP)
	p.humanoid.AutoRotate = false
	p.humanoid.PlatformStand = true
end

local function standHeight(p: Passenger, body: BasePart): number
	return if p.humanoid.HipHeight > 0 then p.humanoid.HipHeight + body.Size.Y / 2 else 3
end

local function stepFacing(current: Vector3, flatDelta: Vector3, dt: number): Vector3
	if flatDelta.Magnitude <= 1e-3 then
		return current
	end
	local desired = flatDelta.Unit
	if current:Dot(desired) < -0.95 then
		return desired -- резкий разворот без прохождения вектора через ноль
	end
	local blended = current:Lerp(desired, math.min(1, dt * TURN_SPEED))
	return if blended.Magnitude > 1e-3 then blended.Unit else desired
end

-- Снять с сиденья или сварки сразу (PivotTo сидящего/приваренного утащил бы автобус) и освободить место.
local function unseat(p: Passenger)
	stopWalkAnim(p)
	local body = p.model:FindFirstChild("HumanoidRootPart")
	if body and body:IsA("BasePart") then
		detachFromBus(p, body)
		body.Anchored = false
	else
		local seatPart = p.humanoid.SeatPart
		local seatWeld = if seatPart then seatPart:FindFirstChild("SeatWeld") else nil
		if seatWeld then
			seatWeld:Destroy()
		end
	end
	p.humanoid.PlatformStand = false
	p.humanoid.AutoRotate = true
	p.humanoid.Sit = false
	if p.seat then
		reserved[p.seat] = nil
		p.seat = nil
	end
end

-- Убрать всех пассажиров (конец рейса).
function PassengerService:Clear()
	for id, p in onboard do
		p.walkToken += 1
		unseat(p)
		passengerLeft:FireAllClients(id, "Vanished")
		p.model:Destroy()
	end
	table.clear(onboard)
	for _, p in exiting do
		p.walkToken += 1
		unseat(p)
		p.model:Destroy()
	end
	table.clear(exiting)
	table.clear(reserved)
	table.clear(vacating)
	for _, list in waiting do
		for _, p in list do
			p.walkToken += 1
			stopWalkAnim(p)
			if p.seat then
				reserved[p.seat] = nil
				p.seat = nil
			end
			p.model:Destroy()
		end
		table.clear(list)
	end
end

-- Модель севшего пассажира по PassengerId; nil — такого в салоне нет.
function PassengerService:GetModel(id: string): Model?
	local p = onboard[id]
	return if p then p.model else nil
end

-- Все севшие: [PassengerId] = модель (копия таблицы).
function PassengerService:GetOnboard(): { [string]: Model }
	local result: { [string]: Model } = {}
	for id, p in onboard do
		result[id] = p.model
	end
	return result
end

-- Не выпускать на его остановке (аномалия; оригинал двойника — без него двойника не вычислить).
function PassengerService:KeepAboard(id: string)
	local p = onboard[id]
	if p and not p.keptExit then
		p.keptExit = p.exitStop
		p.exitStop = math.huge
	end
end

-- Снова обычный пассажир: выйдет на своей остановке (или при следующем открытии дверей, если её уже проехали).
function PassengerService:ReleaseAboard(id: string)
	local p = onboard[id]
	if p and p.keptExit then
		p.exitStop = p.keptExit
		p.keptExit = nil
	end
end

-- Высадить (кондуктор): вылетает за дверь, PassengerLeft("Ejected"). false — такого в салоне нет.
local ejectNow = function(_id: string): boolean
	return false
end
function PassengerService:Eject(id: string): boolean
	return ejectNow(id)
end

-- Особый пассажир на остановке stop (зовите на её Approaching): садится первым, без платы за проезд,
-- выходит на следующей (если kind — аномалия, то только когда высадят). dress одевает модель. Возвращает PassengerId.
local spawnSpecialNow = function(_stop: number, _dress: (Model) -> (), _special: Special): string?
	return nil
end
function PassengerService:SpawnSpecial(stop: number, dress: (Model) -> (), kind: string?, onBoarded: (id: string) -> ()): string?
	return spawnSpecialNow(stop, dress, { kind = kind, onBoarded = onBoarded })
end

-- V12: опоздавший — из темноты бежит к дверям за LATE_RUNNER_RUN_TIME. Успел, пока двери открыты, — садится
-- (kind — аномалия, решена заранее, признаки на нём уже есть). Двери закрыли перед ним — onMissed (штраф решает вызвавший).
local runNow = function(_stop: number, _dress: ((Model) -> ())?, _kind: string?, _onMissed: () -> ()) end
function PassengerService:SpawnRunner(stop: number, dress: ((Model) -> ())?, kind: string?, onMissed: () -> ())
	task.spawn(runNow, stop, dress, kind, onMissed) -- ждёт открытия дверей — не держим вызвавшего
end

-- V13: сразу в салон — аномалия kind (вошла с фальшивой остановки). Место — свободное, нет мест — стоит в проходе.
local boardNow = function(_kind: string) end
function PassengerService:BoardNow(kind: string)
	boardNow(kind)
end

-- Встать в проходе в конце салона спиной ко всем (аномалия Standing, V02): место освобождается,
-- пассажир приварен к автобусу, чтобы на ходу не сносило.
local standNow = function(_id: string) end
function PassengerService:StandInAisle(id: string)
	standNow(id)
end

function PassengerService:Init(services: { [string]: any })
	registry = services
end

function PassengerService:Start()
	local route = registry.RouteService
	local map = Workspace:WaitForChild("Map")
	local bus = map:WaitForChild("Bus") :: Model
	local root = bus.PrimaryPart
	local seatsFolder = bus:FindFirstChild("Seats")
	if not (route and root and seatsFolder) then
		warn("[PassengerService] Нет RouteService, Bus.PrimaryPart или Bus.Seats — пассажиров не будет")
		return
	end
	local passengersFolder = bus:FindFirstChild("Passengers")
	if not passengersFolder then
		local created = Instance.new("Folder")
		created.Name = "Passengers"
		created.Parent = bus
		passengersFolder = created
	end

	local zones: { [number]: BasePart } = {}
	local lastStop = 0
	for _, zone in map:WaitForChild("Stops"):GetChildren() do
		local index = zone:GetAttribute("StopIndex")
		if zone:IsA("BasePart") and type(index) == "number" then
			zones[index] = zone
			lastStop = math.max(lastStop, index)
		end
	end

	local passengerBoarded = Remotes.Event("PassengerBoarded")
	local currentStop: number? = nil
	local doorsOpen = false
	local boardNowSeq = 0

	local groupOk = pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(WALK_COLLISION_GROUP) then
			PhysicsService:RegisterCollisionGroup(WALK_COLLISION_GROUP)
		end
		PhysicsService:CollisionGroupSetCollidable(WALK_COLLISION_GROUP, "Default", false)
		PhysicsService:CollisionGroupSetCollidable(WALK_COLLISION_GROUP, WALK_COLLISION_GROUP, false)
	end)
	walkGroupReady = groupOk

	-- Сварка пассажира к автобусу может сбросить NetworkOwner на «авто»: возвращаем серверу сразу, не ждя кадра RouteService.
	local function claimBusOwner()
		pcall(root.SetNetworkOwner, root, nil)
	end

	-- Точки дверных проёмов в координатах автобуса снимаем один раз при старте (пока двери закрыты:
	-- открытая дверь отъезжает назад на свою ширину).
	local doorOpenings: { Vector3 } = {}
	for _, name in { "DoorFront", "DoorBack" } do
		local door = bus:FindFirstChild(name)
		if door and door:IsA("PVInstance") then
			table.insert(doorOpenings, root.CFrame:PointToObjectSpace(door:GetPivot().Position))
		end
	end
	if #doorOpenings == 0 then
		table.insert(doorOpenings, Vector3.new(5.25, 5.5, -10))
	end

	local function nearestDoorLocal(worldPos: Vector3): Vector3
		local localPos = root.CFrame:PointToObjectSpace(worldPos)
		local best, bestGap = doorOpenings[1], math.huge
		for _, opening in doorOpenings do
			local gap = (opening - localPos).Magnitude
			if gap < bestGap then
				best, bestGap = opening, gap
			end
		end
		return best
	end

	local function freeSeat(): Seat?
		local taken = 0
		for _ in reserved do
			taken += 1
		end
		if taken >= Config.MAX_PASSENGERS_ON_BUS then
			return nil
		end
		-- Сначала полностью пустые места (без выходящего и SeatWeld), затем те, с которых выходящие ещё встают.
		local fallback: Seat? = nil
		for _, seat in seatsFolder:GetChildren() do
			if seat:IsA("Seat") and not reserved[seat] then
				if not vacating[seat] and not seat.Occupant and not seat:FindFirstChild("SeatWeld") then
					return seat
				elseif not fallback then
					fallback = seat
				end
			end
		end
		return fallback
	end

	local function payFare()
		local round, data = registry.RoundService, registry.DataService
		if not (round and data) then
			return
		end
		for _, player in round:GetRiders() do
			task.spawn(function() -- AddTenge может ждать загрузки профиля
				if not data:AddTenge(player, Config.FARE_PER_PASSENGER) and RunService:IsStudio() then
					warn(`[Passenger] Тенге не начислены {player.Name}: профиль недоступен (плейс не опубликован или выключен доступ к API)`)
				end
			end)
		end
	end

	local function spawnWaiter(stop: number, dress: ((Model) -> ())?, special: Special?): string?
		local zone = zones[stop]
		local spawnPart = if zone then zone:FindFirstChild("Spawn") else nil
		if not (zone and spawnPart and spawnPart:IsA("BasePart")) then
			return nil
		end
		local model = makeModel()
		local humanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil
		local body = if model then model:FindFirstChild("HumanoidRootPart") else nil
		if not (model and humanoid and body and body:IsA("BasePart")) then
			if model then
				model:Destroy()
			end
			return nil
		end
		if dress then
			dress(model)
		end
		local id = HttpService:GenerateGUID(false)
		model.Name = "Passenger"
		model:SetAttribute("PassengerId", id)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.WalkSpeed = NPC_WALK_SPEED
		-- Стоит вдоль тротуара лицом к дороге.
		local along = (math.random() - 0.5) * math.max(spawnPart.Size.Z - 2, 0)
		model:PivotTo(spawnPart.CFrame * CFrame.new(0, spawnPart.Size.Y / 2 + 3, along) * CFrame.Angles(0, math.pi / 2, 0))
		model.Parent = zone
		pcall(body.SetNetworkOwner, body, nil) -- ходит сервер, а не ближайший игрок
		waiting[stop] = waiting[stop] or {}
		local exitStop = if special then math.min(stop + 1, lastStop) else math.random(stop + 1, lastStop)
		local p: Passenger = {
			id = id,
			model = model,
			humanoid = humanoid,
			exitStop = exitStop,
			keptExit = nil,
			seat = nil,
			special = special,
			walkToken = 0,
		}
		table.insert(waiting[stop], if special then 1 else #waiting[stop] + 1, p) -- особый — первым, чтобы точно хватило места
		return id
	end
	spawnSpecialNow = function(stop: number, dress: (Model) -> (), special: Special): string?
		return spawnWaiter(stop, dress, special)
	end

	-- Пол салона и ось прохода — от сидений: работает и с настоящим автобусом.
	local floorY, minSeatX, maxSeatX = 0, math.huge, -math.huge
	for _, seat in seatsFolder:GetChildren() do
		if seat:IsA("BasePart") then
			local localPos = root.CFrame:PointToObjectSpace(seat.Position)
			if minSeatX == math.huge then
				floorY = localPos.Y - seat.Size.Y / 2
			end
			minSeatX = math.min(minSeatX, localPos.X)
			maxSeatX = math.max(maxSeatX, localPos.X)
		end
	end
	local aisleX = if minSeatX < maxSeatX then (minSeatX + maxSeatX) / 2 else 0

	-- Шаг по мировым точкам (остановка <-> дверь), с анимацией ходьбы.
	local function walkWorld(p: Passenger, waypoints: { Vector3 }, speed: number, token: number, shouldContinue: () -> boolean): boolean
		local body = p.model:FindFirstChild("HumanoidRootPart")
		if not (body and body:IsA("BasePart")) then
			return false
		end
		detachFromBus(p, body)
		setWalkingPhysics(p, body)
		body.Anchored = true
		startWalkAnim(p, speed)
		local pos = body.Position
		local flatLook = Vector3.new(body.CFrame.LookVector.X, 0, body.CFrame.LookVector.Z)
		local facing = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.new(0, 0, -1)
		for _, target in waypoints do
			while (target - pos).Magnitude > 0.05 do
				local dt = RunService.Heartbeat:Wait()
				if p.walkToken ~= token or not body.Parent or not p.model.Parent or not shouldContinue() then
					return false
				end
				local delta = target - pos
				local dist = delta.Magnitude
				if dist <= 0.05 then
					break
				end
				local step = math.min(dist, speed * math.min(dt, 0.1))
				pos += delta / dist * step
				facing = stepFacing(facing, Vector3.new(delta.X, 0, delta.Z), dt)
				body.CFrame = CFrame.lookAt(pos, pos + facing)
			end
			pos = target
			body.CFrame = CFrame.lookAt(pos, pos + facing)
		end
		return true
	end

	-- Шаг внутри автобуса через Weld к Root: если автобус поедет, пассажир идёт по салону вместе с ним.
	local function walkBusLocal(p: Passenger, waypoints: { Vector3 }, speed: number, token: number, shouldContinue: () -> boolean): boolean
		local body = p.model:FindFirstChild("HumanoidRootPart")
		if not (body and body:IsA("BasePart")) then
			return false
		end
		detachFromBus(p, body)
		setWalkingPhysics(p, body)
		body.Anchored = false -- важно до приварки к root, иначе якорь остановит автобус
		local pos = root.CFrame:PointToObjectSpace(body.Position)
		local localLook = root.CFrame:VectorToObjectSpace(body.CFrame.LookVector)
		local flatLook = Vector3.new(localLook.X, 0, localLook.Z)
		local facing = if flatLook.Magnitude > 1e-3 then flatLook.Unit else Vector3.new(0, 0, -1)
		local initialLocal = CFrame.lookAt(pos, pos + facing)
		body.CFrame = root.CFrame * initialLocal
		body.AssemblyLinearVelocity = root.AssemblyLinearVelocity
		body.AssemblyAngularVelocity = root.AssemblyAngularVelocity
		local weld = Instance.new("Weld")
		weld.Name = "WalkWeld"
		weld.Part0 = root
		weld.Part1 = body
		weld.C0 = initialLocal
		weld.C1 = CFrame.identity
		weld.Parent = body
		claimBusOwner()
		startWalkAnim(p, speed)
		local completed = true
		for _, target in waypoints do
			while (target - pos).Magnitude > 0.05 do
				local dt = RunService.Heartbeat:Wait()
				if p.walkToken ~= token or not weld.Parent or not body.Parent or not p.model.Parent or not shouldContinue() then
					completed = false
					break
				end
				local delta = target - pos
				local dist = delta.Magnitude
				if dist <= 0.05 then
					break
				end
				local step = math.min(dist, speed * math.min(dt, 0.1))
				pos += delta / dist * step
				facing = stepFacing(facing, Vector3.new(delta.X, 0, delta.Z), dt)
				weld.C0 = CFrame.lookAt(pos, pos + facing)
			end
			if not completed then
				break
			end
			pos = target
			weld.C0 = CFrame.lookAt(pos, pos + facing)
		end
		if weld.Parent then
			weld:Destroy()
		end
		return completed
	end

	local function attachStandWeld(p: Passenger, body: BasePart, offset: CFrame)
		detachFromBus(p, body)
		setWalkingPhysics(p, body)
		setCollisionGroup(p.model, "Default")
		body.Anchored = false
		p.model:PivotTo(root.CFrame * offset)
		body.AssemblyLinearVelocity = root.AssemblyLinearVelocity
		body.AssemblyAngularVelocity = root.AssemblyAngularVelocity
		p.humanoid.AutoRotate = false
		p.humanoid.PlatformStand = true -- иначе Humanoid держит равновесие силами и толкает автобус, к которому приварен
		local weld = Instance.new("WeldConstraint")
		weld.Name = "StandWeld"
		weld.Part0, weld.Part1 = root, body
		weld.Parent = body
		claimBusOwner()
	end

	local standing = 0
	standNow = function(id: string)
		local p = onboard[id]
		local body = if p then p.model:FindFirstChild("HumanoidRootPart") else nil
		if not (p and body and body:IsA("BasePart")) then
			return
		end
		p.standing = true
		standing += 1
		local back = AISLE_BACK_Z - STAND_STEP * ((standing - 1) % 3) -- не друг в друге, если стоящих несколько
		local height = floorY + standHeight(p, body)
		-- Вперёд у автобуса — −Z; поворот на 180° — лицом к задней стенке, спиной к салону.
		local targetCF = CFrame.new(aisleX, height, back) * CFrame.Angles(0, math.pi, 0)
		p.standOffset = targetCF
		if p.seat then
			reserved[p.seat] = nil
			p.seat = nil
		end
		if p.walkingToSeat then
			return -- сам дойдёт по проходу в walkToSeatOrStand
		end
		stopWalkAnim(p)
		attachStandWeld(p, body, targetCF)
	end

	-- Пройти от порога двери по проходу к забронированному месту (или в конец салона для Standing) и сесть.
	local function walkToSeatOrStand(p: Passenger, doorLocal: Vector3, token: number): boolean
		local body = p.model:FindFirstChild("HumanoidRootPart")
		if not (body and body:IsA("BasePart")) then
			return false
		end
		local cabinY = floorY + standHeight(p, body)
		local waypoints: { Vector3 } = {
			Vector3.new(doorLocal.X - DOOR_THRESHOLD_IN, cabinY, doorLocal.Z),
			Vector3.new(aisleX, cabinY, doorLocal.Z),
		}
		if p.standing and p.standOffset then
			table.insert(waypoints, p.standOffset.Position)
		elseif p.seat then
			local seatLocal = root.CFrame:PointToObjectSpace(p.seat.Position)
			if math.abs(seatLocal.Z - doorLocal.Z) > 0.35 then
				table.insert(waypoints, Vector3.new(aisleX, cabinY, seatLocal.Z))
			end
			table.insert(waypoints, Vector3.new(aisleX + (seatLocal.X - aisleX) * SEAT_APPROACH_FACTOR, cabinY, seatLocal.Z))
		else
			table.insert(waypoints, Vector3.new(aisleX, cabinY, 0))
		end

		local arrived = walkBusLocal(p, waypoints, CABIN_WALK_SPEED, token, function()
			return onboard[p.id] == p and p.model.Parent ~= nil
		end)
		if not arrived then
			return false
		end
		stopWalkAnim(p)

		local function fallbackStand()
			local z = math.clamp(root.CFrame:PointToObjectSpace(body.Position).Z, -10, AISLE_BACK_Z)
			attachStandWeld(p, body, CFrame.new(aisleX, cabinY, z))
		end

		local function trySit(seat: Seat): boolean
			if seat.Occupant ~= nil or seat:FindFirstChild("SeatWeld") ~= nil then
				-- Ждём, пока выходящий освободит сиденье, удерживая вошедшего в автобусе сваркой.
				detachFromBus(p, body)
				body.Anchored = false
				body.AssemblyLinearVelocity = root.AssemblyLinearVelocity
				body.AssemblyAngularVelocity = root.AssemblyAngularVelocity
				local hold = Instance.new("Weld")
				hold.Name = "WalkWeld"
				hold.Part0 = root
				hold.Part1 = body
				hold.C0 = root.CFrame:ToObjectSpace(body.CFrame)
				hold.C1 = CFrame.identity
				hold.Parent = body
				claimBusOwner()
				local deadline = os.clock() + SEAT_WAIT_TIMEOUT
				while (seat.Occupant ~= nil or seat:FindFirstChild("SeatWeld") ~= nil) and os.clock() < deadline do
					RunService.Heartbeat:Wait()
					if onboard[p.id] ~= p or p.walkToken ~= token or not p.model.Parent or not seat.Parent then
						if hold.Parent then
							hold:Destroy()
						end
						return false
					end
				end
				if hold.Parent then
					hold:Destroy()
				end
			end
			if seat.Occupant ~= nil or seat:FindFirstChild("SeatWeld") ~= nil then
				return false
			end
			detachFromBus(p, body)
			setCollisionGroup(p.model, "Default")
			body.Anchored = false
			p.humanoid.PlatformStand = false
			p.humanoid.AutoRotate = true
			for _ = 1, SEAT_SIT_RETRIES do
				if onboard[p.id] ~= p or p.walkToken ~= token or not p.model.Parent or not seat.Parent then
					return false
				end
				if seat.Occupant ~= nil and seat.Occupant ~= p.humanoid then
					return false
				end
				body.AssemblyLinearVelocity = root.AssemblyLinearVelocity
				body.AssemblyAngularVelocity = root.AssemblyAngularVelocity
				p.model:PivotTo(seat.CFrame * CFrame.new(0, 2, 0))
				seat:Sit(p.humanoid)
				claimBusOwner()
				if p.humanoid.SeatPart == seat then
					return true
				end
				RunService.Heartbeat:Wait()
			end
			return p.humanoid.SeatPart == seat
		end

		if p.standing and p.standOffset then
			attachStandWeld(p, body, p.standOffset)
		elseif p.seat and p.seat.Parent then
			local seated = trySit(p.seat)
			if not seated and onboard[p.id] == p and p.walkToken == token and p.model.Parent then
				reserved[p.seat] = nil
				p.seat = nil
				local alt = freeSeat()
				if alt and not vacating[alt] and not alt.Occupant and not alt:FindFirstChild("SeatWeld") then
					reserved[alt] = true
					p.seat = alt
					seated = trySit(alt)
				end
				if not seated and onboard[p.id] == p and p.walkToken == token and p.model.Parent then
					if p.seat then
						reserved[p.seat] = nil
						p.seat = nil
					end
					fallbackStand()
				end
			end
		else
			fallbackStand()
		end
		return onboard[p.id] == p and p.walkToken == token and p.model.Parent ~= nil
	end

	local function board(p: Passenger, stop: number, delaySec: number?)
		if p.boarding or p.seat or p.runner or onboard[p.id] or exiting[p.id] or not p.model.Parent then
			return
		end
		local seat = freeSeat()
		if not seat then
			return -- мест нет: остаётся на остановке
		end
		reserved[seat] = true
		p.seat = seat
		p.boarding = true
		p.walkToken += 1
		local token = p.walkToken
		task.spawn(function()
			if delaySec and delaySec > 0 then
				task.wait(delaySec)
			end
			if not (p.model.Parent and p.walkToken == token and doorsOpen and currentStop == stop and p.seat == seat) then
				if p.walkToken == token then
					if p.seat == seat then
						reserved[seat] = nil
						p.seat = nil
					end
					p.boarding = nil
				end
				return
			end
			local body = p.model:FindFirstChild("HumanoidRootPart")
			if not (body and body:IsA("BasePart")) then
				if p.walkToken == token then
					if p.seat == seat then
						reserved[seat] = nil
						p.seat = nil
					end
					p.boarding = nil
				end
				return
			end
			local doorLocal = nearestDoorLocal(body.Position)
			local outsideWorld = root.CFrame:PointToWorldSpace(Vector3.new(doorLocal.X + DOOR_STEP_OUT, standHeight(p, body), doorLocal.Z))
			local horizontal = Vector3.new(outsideWorld.X - body.Position.X, 0, outsideWorld.Z - body.Position.Z).Magnitude
			if horizontal > 1.5 then
				walkWorld(p, { outsideWorld }, NPC_WALK_SPEED, token, function()
					return doorsOpen and currentStop == stop and p.seat == seat
				end)
			end
			local list = waiting[stop]
			local index = if list then table.find(list, p) else nil
			if not (p.model.Parent and index and doorsOpen and currentStop == stop and p.seat == seat and p.walkToken == token) then
				if p.walkToken == token then
					stopWalkAnim(p)
					if p.seat == seat then
						reserved[seat] = nil -- не успел дойти: двери закрылись или рейс сброшен
						p.seat = nil
						log(`Остановка {stop}: пассажир не успел сесть`)
					end
					p.boarding = nil
				end
				return
			end
			table.remove(waiting[stop], index)
			p.boarding = nil
			p.model.Parent = passengersFolder
			onboard[p.id] = p
			-- Кем он будет, решаем у входа ДО пути к сиденью: Standing пойдёт сразу в хвост прохода.
			-- Аномалия сама не выходит: едет, пока её не высадят. Особый пассажир едет бесплатно, его тип задан заранее.
			p.walkingToSeat = true
			local anomalies = registry.AnomalyService
			local special = p.special
			if special then
				if special.kind and anomalies and anomalies:OnBoarded(p.id, p.model, special.kind) then
					PassengerService:KeepAboard(p.id)
				end
			elseif anomalies and anomalies:OnBoarded(p.id, p.model) then
				PassengerService:KeepAboard(p.id)
			end
			p.walkingToSeat = nil
			if not special then
				payFare()
			end
			if not walkToSeatOrStand(p, doorLocal, token) then
				return
			end
			passengerBoarded:FireAllClients(p.id)
			if special then
				special.onBoarded(p.id)
			end
			log(`Остановка {stop}: сел пассажир (выйдет на {p.exitStop})`)
		end)
	end

	boardNow = function(kind: string)
		local model = makeModel()
		local humanoid = if model then model:FindFirstChildOfClass("Humanoid") else nil
		local body = if model then model:FindFirstChild("HumanoidRootPart") else nil
		local anomalies = registry.AnomalyService
		if not (model and humanoid and body and body:IsA("BasePart") and anomalies) then
			if model then
				model:Destroy()
			end
			return
		end
		local seat = freeSeat()
		local id = HttpService:GenerateGUID(false)
		model.Name = "Passenger"
		model:SetAttribute("PassengerId", id)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.WalkSpeed = NPC_WALK_SPEED
		local p: Passenger = {
			id = id,
			model = model,
			humanoid = humanoid,
			exitStop = lastStop,
			keptExit = nil,
			seat = seat,
			special = { kind = kind, onBoarded = function(_id: string) end },
			walkToken = 0,
		}
		if seat then
			reserved[seat] = true
		end
		boardNowSeq += 1
		local doorLocal = doorOpenings[((boardNowSeq - 1) % #doorOpenings) + 1]
		local outsideLocal = CFrame.new(doorLocal.X + DOOR_STEP_OUT, standHeight(p, body), doorLocal.Z)
		model:PivotTo(root.CFrame * outsideLocal * CFrame.Angles(0, math.pi / 2, 0))
		model.Parent = passengersFolder
		pcall(body.SetNetworkOwner, body, nil)
		onboard[id] = p
		p.walkingToSeat = true
		if anomalies:OnBoarded(id, model, kind) then
			PassengerService:KeepAboard(id)
		end
		if not p.seat and not p.standing then
			standNow(id)
		end
		p.walkingToSeat = nil
		local token = p.walkToken
		task.spawn(function()
			if walkToSeatOrStand(p, doorLocal, token) then
				passengerBoarded:FireAllClients(id)
			end
		end)
		log(`вошёл с фальшивой остановки: {kind}`)
	end

	runNow = function(stop: number, dress: ((Model) -> ())?, kind: string?, onMissed: () -> ())
		-- Появляется, когда двери уже открыты: иначе попадёт в общую посадку и «сядет», не добежав (проверено в Studio).
		local waitedFor = 0
		while not doorsOpen and waitedFor < Config.STOP_DOOR_TIME do
			waitedFor += task.wait(0.1)
		end
		if not (doorsOpen and currentStop == stop) then
			return -- двери так и не открыли (водитель) или уже уехали
		end
		local id = spawnWaiter(stop, dress, { kind = kind, onBoarded = function(_id: string) end })
		local list = waiting[stop]
		local p = if list then list[1] else nil -- особого spawnWaiter ставит первым
		local zone = zones[stop]
		local spawnPart = if zone then zone:FindFirstChild("Spawn") else nil
		local body = if p then p.model:FindFirstChild("HumanoidRootPart") else nil
		if not (id and p and p.id == id and spawnPart and spawnPart:IsA("BasePart") and body and body:IsA("BasePart")) then
			return
		end
		p.runner = true
		local start = spawnPart.CFrame * CFrame.new(0, spawnPart.Size.Y / 2 + 3, spawnPart.Size.Z / 2 + RUNNER_DISTANCE)
		local doorLocal = nearestDoorLocal(start.Position)
		local outsideWorld = root.CFrame:PointToWorldSpace(Vector3.new(doorLocal.X + DOOR_STEP_OUT, standHeight(p, body), doorLocal.Z))
		p.model:PivotTo(CFrame.lookAt(start.Position, Vector3.new(outsideWorld.X, start.Position.Y, outsideWorld.Z)))
		local runnerSpeed = math.max((outsideWorld - start.Position).Magnitude / Config.LATE_RUNNER_RUN_TIME, NPC_WALK_SPEED)
		p.humanoid.WalkSpeed = runnerSpeed
		p.walkToken += 1
		local token = p.walkToken
		log(`Остановка {stop}: бежит опоздавший`)
		local reached = walkWorld(p, { outsideWorld }, runnerSpeed, token, function()
			return p.model.Parent ~= nil and not onboard[p.id] and not p.boarding
		end)
		p.runner = nil
		if reached and p.model.Parent and not onboard[p.id] and not p.boarding and doorsOpen and currentStop == stop then
			board(p, stop, 0) -- уже у двери: садится сразу, если двери открыты и есть место
		end
		if not onboard[p.id] then
			stopWalkAnim(p)
			if not doorsOpen then
				log(`Остановка {stop}: опоздавший не успел — двери закрыли`)
				onMissed()
			end
		end
	end

	local function exitBus(p: Passenger, reason: string, delaySec: number?)
		onboard[p.id] = nil
		exiting[p.id] = p
		passengerLeft:FireAllClients(p.id, reason)
		log(`{reason}: пассажир покинул автобус`)
		local prevSeat = p.seat
		if prevSeat then
			reserved[prevSeat] = nil
			p.seat = nil
		end
		p.model.Parent = map -- из папки Passengers: инструменты кондуктора на него больше не действуют
		p.walkToken += 1
		local token = p.walkToken

		if reason == "Ejected" then
			unseat(p)
			local body = p.model:FindFirstChild("HumanoidRootPart")
			if not (body and body:IsA("BasePart")) then
				exiting[p.id] = nil
				if p.model.Parent then
					p.model:Destroy()
				end
				return
			end
			local doorLocal = nearestDoorLocal(body.Position)
			local outsideWorld = root.CFrame:PointToWorldSpace(Vector3.new(doorLocal.X + DOOR_STEP_OUT, standHeight(p, body), doorLocal.Z))
			local awayWorld = outsideWorld + root.CFrame.RightVector * EXIT_WALK_DIST
			p.model:PivotTo(CFrame.lookAt(outsideWorld, awayWorld))
			task.spawn(function()
				walkWorld(p, { awayWorld }, NPC_WALK_SPEED, token, function()
					return p.model.Parent ~= nil
				end)
				stopWalkAnim(p)
				exiting[p.id] = nil
				if p.model.Parent then
					p.model:Destroy()
				end
			end)
			return
		end

		if prevSeat then
			vacating[prevSeat] = true
		end
		local stopAtExit = currentStop
		task.spawn(function()
			if delaySec and delaySec > 0 then
				task.wait(delaySec)
			end
			if prevSeat then
				vacating[prevSeat] = nil
			end
			if not p.model.Parent or p.walkToken ~= token then
				exiting[p.id] = nil
				return
			end
			unseat(p)
			local body = p.model:FindFirstChild("HumanoidRootPart")
			if not (body and body:IsA("BasePart")) then
				exiting[p.id] = nil
				if p.model.Parent then
					p.model:Destroy()
				end
				return
			end
			local doorLocal = nearestDoorLocal(body.Position)
			local sh = standHeight(p, body)
			local cabinY = floorY + sh
			local startLocal = root.CFrame:PointToObjectSpace(body.Position)
			local waypoints: { Vector3 } = {}
			if math.abs(startLocal.X - aisleX) > 0.35 then
				table.insert(waypoints, Vector3.new(aisleX, cabinY, startLocal.Z))
			end
			if math.abs(startLocal.Z - doorLocal.Z) > 0.35 then
				table.insert(waypoints, Vector3.new(aisleX, cabinY, doorLocal.Z))
			end
			table.insert(waypoints, Vector3.new(doorLocal.X - DOOR_THRESHOLD_IN, cabinY, doorLocal.Z))
			table.insert(waypoints, Vector3.new(doorLocal.X + DOOR_STEP_OUT, sh, doorLocal.Z))
			local steppedOut = walkBusLocal(p, waypoints, CABIN_WALK_SPEED, token, function()
				return p.model.Parent ~= nil
			end)
			if steppedOut and p.model.Parent and p.walkToken == token then
				local awayWorld = body.Position + root.CFrame.RightVector * EXIT_WALK_DIST
				if stopAtExit ~= nil and currentStop == stopAtExit then
					local zone = zones[stopAtExit]
					local spawnPart = if zone then zone:FindFirstChild("Spawn") else nil
					if spawnPart and spawnPart:IsA("BasePart") then
						awayWorld = Vector3.new(awayWorld.X, spawnPart.Position.Y + spawnPart.Size.Y / 2 + sh, awayWorld.Z)
					end
				end
				walkWorld(p, { awayWorld }, NPC_WALK_SPEED, token, function()
					return p.model.Parent ~= nil
				end)
			end
			stopWalkAnim(p)
			exiting[p.id] = nil
			if p.model.Parent then
				p.model:Destroy()
			end
		end)
	end
	ejectNow = function(id: string): boolean
		local p = onboard[id]
		if not p then
			return false
		end
		exitBus(p, "Ejected")
		return true
	end

	route.StopChanged:Connect(function(index: number, _name: string, phase: string)
		if phase == "Approaching" and index < lastStop then
			for _ = 1, math.random(Config.PASSENGERS_PER_STOP_MIN, Config.PASSENGERS_PER_STOP_MAX) do
				spawnWaiter(index)
			end
			log(`Остановка {index}: ждут {if waiting[index] then #waiting[index] else 0}`)
		elseif phase == "AtStop" then
			currentStop = index
		elseif phase == "Departed" then
			currentStop = nil
			local left = waiting[index]
			if left then
				for _, p in left do
					p.walkToken += 1
					stopWalkAnim(p)
					if p.seat then
						reserved[p.seat] = nil
						p.seat = nil
					end
					p.boarding = nil
					p.model:Destroy() -- автобус уехал без них
				end
			end
			waiting[index] = nil
		end
	end)

	route.DoorsChanged:Connect(function(open: boolean)
		doorsOpen = open
		local stop = currentStop
		if not open then
			local list = if stop then waiting[stop] else nil
			if list then
				for _, p in table.clone(list) do
					if p.boarding and not p.runner then
						p.walkToken += 1
						stopWalkAnim(p)
						if p.seat then
							reserved[p.seat] = nil
							p.seat = nil
						end
						p.boarding = nil
					end
				end
			end
			return
		end
		if not stop then
			return
		end
		-- Сначала выходят (освобождают места): кому сюда, и кто проехал свою остановку при закрытых дверях.
		local exitOrder = 0
		for _, p in table.clone(onboard) do
			if p.exitStop <= stop then
				exitBus(p, "Exited", exitOrder * EXIT_STAGGER)
				exitOrder += 1
			end
		end
		local list = waiting[stop]
		if list then
			local baseDelay = if exitOrder > 0 then EXIT_BOARD_PAUSE else 0
			for i, p in table.clone(list) do
				board(p, stop, baseDelay + (i - 1) * BOARD_STAGGER)
			end
		end
	end)
end

return PassengerService
