--!strict
-- Ночи (V2, GDD §9). Какую ночь едем, её правила и пул аномалий (src/shared/Nights.luau), звёзды в конце рейса.
-- Ночь в лобби выбирает лидер рейса — первый нажавший «Готов» (его ведёт RoundService) — через NightSelect,
-- не выше своей открытой ночи. В рейсе ночь не меняется.

local BadgeService = game:GetService("BadgeService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Nights = require(Shared:WaitForChild("Nights"))
local AnomalyTypes = require(Shared:WaitForChild("AnomalyTypes"))
local RateLimit = require(script.Parent.Parent:WaitForChild("RateLimit"))
local Outfit = require(script.Parent.Parent:WaitForChild("Outfit"))

local SELECT_RATE = 5 -- NightSelect в секунду на игрока: сверх — отбрасываем до проверок
local STOP_WATCH_STEP = 0.25 -- как часто смотрим, не встал ли водитель, пока просьба в силе
local UNIFORM = Color3.fromRGB(30, 60, 150) -- синяя форма настоящего контролёра (правило ночи 5)
local FAKE_UNIFORM = Color3.fromRGB(38, 44, 42) -- у фальшивого: почти чёрная и без жетона
local BADGE = Color3.fromRGB(230, 185, 60)
local ENGINE = Color3.fromRGB(60, 60, 64) -- люк двигателя у задней стенки (поломка, V12)

local NightService = {}

local registry: { [string]: any } = {}
local selected = 1 -- выбранная ночь
local ruleBreaks = 0 -- нарушения правил ночи за рейс (V02/V04 зовут BreakRule): минус ★★
local runId = 0 -- растёт на старте и конце рейса: отложенные проверки старого рейса не срабатывают
local running = false
local breakdownLeg: number? = nil -- V12: после отъезда от этой остановки заглохнет мотор (раз за рейс)
local endBreakdown = function(_fixed: boolean) end -- настоящая — в :Start()
local shadowLegs: { [number]: boolean } = {} -- V13: после отъезда от этих остановок — блэкаут с Тенью
local fakeLeg: number? = nil -- V13: на этом перегоне — фальшивая остановка
local endShadow = function(_announce: boolean) end -- настоящие — в :Start()
local clearFakeStop = function() end

local function log(text: string)
	if RunService:IsStudio() then
		print(`[Night] {text}`)
	end
end

local function notifyRiders(key: string, kind: string, params: { [string]: any }?)
	local round = registry.RoundService
	for _, player in (if round then round:GetRiders() else {}) do
		Remotes.Event("Notify"):FireClient(player, key, kind, params)
	end
end

-- M02.2: событие случилось — открыть карточку «События» в журнале у всех в рейсе (профиль может подождать)
local function journalEvent(id: string)
	local round, data = registry.RoundService, registry.DataService
	if not (round and data and data.RecordJournalEntry) then
		return
	end
	for _, player in round:GetRiders() do
		task.spawn(data.RecordJournalEntry, data, player, "Events", id)
	end
end

local attach = Outfit.attach

-- Форма контролёра: одежда снята, тело в цвет формы, фуражка; у настоящего — золотой жетон на груди.
-- Случайной шапки/сумки пассажира (папка Look, V11) у контролёра нет.
local function uniform(model: Model, color: Color3, badge: boolean)
	local look = model:FindFirstChild("Look")
	if look then
		look:Destroy()
	end
	for _, item in model:GetDescendants() do
		if item:IsA("Clothing") or item:IsA("ShirtGraphic") or item:IsA("BodyColors") then
			item:Destroy()
		elseif item:IsA("BasePart") and (string.find(item.Name, "Torso") or string.find(item.Name, "Arm") or string.find(item.Name, "Leg") or string.find(item.Name, "Foot")) then
			item.Color = color
		end
	end
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		attach(head, "Cap", Vector3.new(head.Size.X * 1.1, 0.3, head.Size.Z * 1.15), CFrame.new(0, head.Size.Y / 2 + 0.1, 0), color)
		attach(head, "CapVisor", Vector3.new(head.Size.X * 0.9, 0.1, 0.4), CFrame.new(0, head.Size.Y / 2 - 0.02, -head.Size.Z / 2 - 0.15), Color3.new(0.05, 0.05, 0.05))
	end
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	if badge and torso and torso:IsA("BasePart") then
		attach(torso, "Badge", Vector3.new(0.35, 0.4, 0.08), CFrame.new(-torso.Size.X * 0.25, torso.Size.Y * 0.2, -torso.Size.Z / 2 - 0.04), BADGE)
	end
end

local function dressReal(model: Model)
	uniform(model, UNIFORM, true)
end

local function dressFake(model: Model)
	uniform(model, FAKE_UNIFORM, false)
end

-- Звёзды (Nights.luau): ★ доехали до «Конечной», ★★ ещё и без ошибок, ★★★ ещё и ни одна аномалия не нанесла урон.
function NightService.Stars(won: boolean, mistakes: number, anomalyHits: number): number
	if not won then
		return 0
	end
	if mistakes > 0 then
		return 1
	end
	return if anomalyHits > 0 then 2 else 3
end

function NightService:GetNight(): number
	return selected
end

function NightService:GetNightData(): Nights.Night
	return Nights[selected]
end

-- Нарушено правило ночи (посветил на стоящего, остановился по просьбе и т.п.): рейс уже не на ★★.
function NightService:BreakRule()
	ruleBreaks += 1
end

-- Сколько ночей открыто у игрока. Studio: Workspace.StudioAllNights = true — открыты все (профиль в Studio «в памяти»,
-- там открыта только ночь 1, а события ночей 2–5 надо проверять). Без DataService — в Studio все, в игре только первая.
local function unlockedNight(player: Player): number
	if RunService:IsStudio() and Workspace:GetAttribute("StudioAllNights") == true then
		return #Nights
	end
	local data = registry.DataService
	if data and data.GetUnlockedNight then
		local ok, night = pcall(data.GetUnlockedNight, data, player)
		return if ok and type(night) == "number" then math.clamp(math.floor(night), 1, #Nights) else 1
	end
	return if RunService:IsStudio() then #Nights else 1
end

-- RoundService: у лобби новый лидер. Выбор сохраняется между рейсами, но не выше открытой у нового лидера.
-- Синхронно (B08): GetUnlockedNight профиль не ждёт (не загружен — 1), поэтому отсчёт стартует уже с проверенной ночью.
-- RoundService сам разошлёт RoundState после смены лидера.
function NightService:OnLeaderChanged(leader: Player?)
	if leader then
		selected = math.min(selected, unlockedNight(leader))
	end
end

-- L01: ночь компании из TeleportData. Данным не верим — не выше открытой у хозяина (его профиль уже должен быть загружен).
function NightService:SetNight(night: number, host: Player)
	selected = math.clamp(math.floor(night), 1, unlockedNight(host))
end

local function sendInfo(player: Player)
	local night = Nights[selected]
	Remotes.Event("NightInfo"):FireClient(player, selected, night.Rules, { NameKey = night.NameKey, Events = night.Events })
end

-- RoundService: рейс начался (после RoundState «Running») — каждому ночь и правила.
function NightService:StartRun(riders: { Player })
	ruleBreaks = 0
	runId += 1
	running = true
	-- V12: поломка на случайном перегоне, не первом и не последнем
	breakdownLeg = if Nights[selected].Events.Breakdown then math.random(2, #Config.STOP_NAMES - 2) else nil
	-- V13: Тень — SHADOW_BLACKOUTS_PER_NIGHT разных перегонов; фальшивая остановка — один перегон, не последний
	table.clear(shadowLegs)
	if Nights[selected].Events.Shadow then
		local legs = {}
		for leg = 1, #Config.STOP_NAMES - 1 do
			-- не на перегоне поломки: они друг друга не пускают, и одно из событий молча пропадало (Q03)
			if leg ~= breakdownLeg then
				table.insert(legs, leg)
			end
		end
		for _ = 1, math.min(Config.SHADOW_BLACKOUTS_PER_NIGHT, #legs) do
			shadowLegs[table.remove(legs, math.random(#legs)) :: number] = true
		end
	end
	fakeLeg = if Nights[selected].Events.FakeStop then math.random(1, #Config.STOP_NAMES - 2) else nil
	for _, player in riders do
		sendInfo(player)
	end
end

-- Зашёл посреди рейса.
function NightService:SendInfo(player: Player)
	sendInfo(player)
end

-- Финал последней ночи (V10): доехали до «Конечной» — ★★ и больше «Good», ★ «Bad»; не доехали или не последняя — нет.
function NightService.Ending(night: number, stars: number): string?
	if night ~= #Nights or stars <= 0 then
		return nil
	end
	return if stars >= 2 then "Good" else "Bad"
end
assert(
	NightService.Ending(#Nights, 3) == "Good" and NightService.Ending(#Nights, 1) == "Bad"
		and NightService.Ending(#Nights, 0) == nil and NightService.Ending(1, 3) == nil,
	"[NightService] Ending: концовки считаются неверно"
)

-- Бейдж за концовку: Config.BADGES.EndingGood / EndingBad (0 — не выдавать).
local function awardEnding(player: Player, ending: string)
	local id = if ending == "Good" then Config.BADGES.EndingGood else Config.BADGES.EndingBad
	if id <= 0 or player.UserId <= 0 then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			if not BadgeService:UserHasBadgeAsync(player.UserId, id) then
				BadgeService:AwardBadgeAsync(player.UserId, id)
			end
		end)
		if not ok then
			warn(`[NightService] Бейдж концовки {id}: {err}`)
		end
	end)
end

-- AnomalyService: рейс окончен. Возвращает звёзды и концовку (V10); хотя бы одна звезда — записываем в профиль.
function NightService:FinishRun(won: boolean, mistakes: number, anomalyHits: number, riders: { Player }): (number, string?)
	runId += 1
	running = false
	endBreakdown(false)
	endShadow(false)
	clearFakeStop()
	local stars = NightService.Stars(won, mistakes + ruleBreaks, anomalyHits)
	local data = registry.DataService
	if stars > 0 and data and data.RecordNight then
		for _, player in riders do
			task.spawn(data.RecordNight, data, player, selected, stars) -- ходит в DataStore
		end
	end
	local ending = NightService.Ending(selected, stars)
	if ending then
		log(`концовка {ending}`)
		for _, player in riders do
			awardEnding(player, ending)
		end
		if ending == "Bad" then
			selected = 1 -- «Маршрут 13 не заканчивается»: снова депо ночи 1
		end
	end
	return stars, ending
end

function NightService:Init(services: { [string]: any })
	registry = services
end

function NightService:Start()
	local allowSelect = RateLimit.new(SELECT_RATE)
	Remotes.Event("NightSelect").OnServerEvent:Connect(function(player: Player, night: unknown)
		-- night == floor(night) отсекает дроби и NaN
		if not allowSelect(player) or type(night) ~= "number" or night ~= math.floor(night) or night < 1 or night > #Nights then
			return
		end
		local round = registry.RoundService
		if not round or round:GetLeader() ~= player or night > unlockedNight(player) then
			return
		end
		if round:GetLeader() == player and selected ~= night then -- пока ждали профиль, лидер мог смениться
			selected = night
			round:Broadcast()
		end
	end)

	-- Контролёр (V03): садится на остановке ControllerAtStop, через CONTROLLER_CHECK_TIME проверяет салон.
	-- В ночь 5 с шансом FakeControllerChance он фальшивый — аномалия FakeController, ничего не проверяет.
	local route, passengers, anomalies = registry.RouteService, registry.PassengerService, registry.AnomalyService
	if not (route and passengers and anomalies) then
		warn("[NightService] Нет RouteService, PassengerService или AnomalyService — контролёра не будет")
		return
	end
	local function check(id: string)
		local run = runId
		task.delay(Config.CONTROLLER_CHECK_TIME, function()
			if run ~= runId or not passengers:GetModel(id) then
				return -- рейс кончился, или контролёра уже высадили
			end
			local found = anomalies:CountAboard()
			log(`контролёр проверил салон: аномалий {found}`)
			if found > 0 then
				for _ = 1, found do
					anomalies:Damage(Config.CONTROLLER_PENALTY_PER_ANOMALY)
				end
				notifyRiders("notify.controller_found", "Bad", { count = found })
			else
				anomalies:Reward(Config.CONTROLLER_CLEAN_BONUS)
				notifyRiders("notify.controller_clean", "Good", { bonus = Config.CONTROLLER_CLEAN_BONUS })
			end
		end)
	end
	route.StopChanged:Connect(function(index: number, _name: string, phase: string)
		local events = Nights[selected].Events
		if not (running and phase == "Approaching" and index == events.ControllerAtStop) then
			return
		end
		local fake = math.random() < (events.FakeControllerChance or 0)
		passengers:SpawnSpecial(index, if fake then dressFake else dressReal, if fake then "FakeController" else nil, function(id: string)
			log(if fake then "сел фальшивый контролёр" else "сел контролёр")
			notifyRiders("notify.controller_boarded", "Info")
			if not fake then
				check(id)
			end
		end)
	end)

	-- V12 опоздавший (Events.LateRunner): на остановке с шансом LATE_RUNNER_CHANCE из темноты бежит пассажир.
	-- Человек или аномалия — решаем здесь (правда только на сервере); признаки аномалии видны уже на бегу.
	local function runnerKind(pool: { [string]: number })
		local options = {}
		for _, kind in AnomalyTypes do
			if pool[kind.Id] and kind.CueAttribute and kind.Id ~= "Twin" and (kind.Class or "Dangerous") == "Dangerous" then
				table.insert(options, kind)
			end
		end
		return if #options > 0 then options[math.random(#options)] else nil
	end
	route.StopChanged:Connect(function(index: number, _name: string, phase: string)
		local night = Nights[selected]
		if not (running and phase == "AtStop" and night.Events.LateRunner and index < #Config.STOP_NAMES) or math.random() >= Config.LATE_RUNNER_CHANCE then
			return
		end
		local kind = if math.random() < night.AnomalyChance then runnerKind(night.Anomalies) else nil
		route:HoldDoors(Config.LATE_RUNNER_RUN_TIME + 1) -- автопилот ждёт; водитель решает сам
		passengers:SpawnRunner(index, function(model: Model)
			if kind and kind.CueAttribute then
				model:SetAttribute(kind.CueAttribute, true)
			end
		end, if kind then kind.Id else nil, function()
			if not kind then -- закрыли двери перед обычным — штраф всем
				anomalies:Fine(Config.LATE_RUNNER_PENALTY)
				notifyRiders("notify.late_runner_missed", "Bad", { penalty = Config.LATE_RUNNER_PENALTY })
			end
		end)
		log(`опоздавший: {if kind then kind.Name else "человек"}`)
	end)

	-- V12 поломка (Events.Breakdown): раз за рейс посреди перегона мотор глохнет. «Завести» у двигателя в хвосте держат
	-- BREAKDOWN_FIX_HOLD (живые водитель/кондукторы); не завели за BREAKDOWN_TIMEOUT — забирают одного живого.
	local bus = Workspace:WaitForChild("Map"):WaitForChild("Bus") :: Model
	local root = bus.PrimaryPart :: BasePart
	local scareEvent = Remotes.Event("ScareEvent")
	local hatch: BasePart? = nil
	local shadowActive = false -- V13: идёт блэкаут с Тенью (с поломкой не совмещаем)
	local function living(): { Player }
		local round, ghosts = registry.RoundService, registry.GhostService
		local list = {}
		for _, player in (if round then round:GetRiders() else {}) do
			if not (ghosts and ghosts:IsGhost(player)) then
				table.insert(list, player)
			end
		end
		return list
	end
	local function sendBreakdown(active: boolean, endsAt: number)
		local round = registry.RoundService
		for _, player in (if round then round:GetRiders() else {}) do
			scareEvent:FireClient(player, "Breakdown", { Active = active, EndsAt = endsAt })
		end
	end
	endBreakdown = function(fixed: boolean)
		local part = hatch
		if not part then
			return
		end
		hatch = nil
		part:Destroy()
		route:SetStalled(false)
		sendBreakdown(false, 0)
		if fixed then
			notifyRiders("notify.breakdown_fixed", "Good")
		end
		log(if fixed then "мотор завели" else "поломка кончилась")
	end
	local function startBreakdown()
		if hatch or shadowActive then
			return
		end
		local run = runId
		route:SetStalled(true)
		-- Люк двигателя у задней стенки салона (от рамки автобуса — подойдёт и настоящая модель)
		local box, size = bus:GetBoundingBox()
		local spot = root.CFrame:ToObjectSpace(box * CFrame.new(0, -size.Y / 2 + 3.5, size.Z / 2 - 1.2))
		local part = Outfit.attach(root, "EngineHatch", Vector3.new(3, 1.6, 0.4), spot, ENGINE)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "EngineFix"
		-- shortcut: текст подсказки на сервере один для всех — CX может перевести его у себя на клиенте
		prompt.ActionText = "Start engine"
		prompt.HoldDuration = Config.BREAKDOWN_FIX_HOLD
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
		hatch = part
		prompt.Triggered:Connect(function(player: Player)
			if run == runId and hatch == part and table.find(living(), player) then
				endBreakdown(true)
			end
		end)
		sendBreakdown(true, Workspace:GetServerTimeNow() + Config.BREAKDOWN_TIMEOUT)
		notifyRiders("notify.breakdown", "Warn")
		log("поломка: мотор заглох")
		journalEvent("Breakdown")
		task.delay(Config.BREAKDOWN_TIMEOUT, function()
			if run ~= runId or hatch ~= part then
				return -- завели, или рейс кончился
			end
			local ghosts, roles = registry.GhostService, registry.RoleService
			local candidates = {}
			for _, player in living() do
				if not (roles and roles:GetDriver() == player) then -- водителя не забирают
					table.insert(candidates, player)
				end
			end
			local victim = if #candidates > 0 then candidates[math.random(#candidates)] else nil
			if victim and ghosts then
				ghosts:Take(victim, "breakdown")
				notifyRiders("notify.breakdown_taken", "Bad", { player = victim.DisplayName })
			end
			endBreakdown(false)
		end)
	end
	route.StopChanged:Connect(function(index: number, _name: string, phase: string)
		if not (running and phase == "Departed" and index == breakdownLeg) then
			return
		end
		breakdownLeg = nil
		local run = runId
		task.delay(math.random(4, 9), function() -- посреди перегона
			if run == runId and running then
				startBreakdown()
			end
		end)
	end)

	-- V13 «Тень» (Events.Shadow): после отъезда от выбранных остановок — блэкаут. Тень появляется в хвосте и идёт к ближайшему
	-- живому (не водителю) со скоростью SHADOW_SPEED, но стоит, пока на неё светит фонарь; дошла — забирает. Свет возвращает
	-- «Рубильник» у щитка рядом с водителем (SHADOW_FUSE_HOLD) или страховка SHADOW_BLACKOUT_MAX.
	local SHADOW_REACH = 2.5 -- studs: вплотную — забирает
	local SHADOW = Color3.fromRGB(4, 4, 6)
	-- shortcut: FlashlightService:IsLit добавляет CX — пока его нет, луч Тень не держит (false).
	local function isLit(position: Vector3): boolean
		local flashlight = registry.FlashlightService
		if flashlight and flashlight.IsLit then
			local ok, lit = pcall(flashlight.IsLit, flashlight, position)
			return ok and lit == true
		end
		return false
	end
	local driverSeat = bus:FindFirstChild("DriverSeat", true)
	local seatLocal = if driverSeat and driverSeat:IsA("BasePart") then root.CFrame:ToObjectSpace(driverSeat.CFrame) else CFrame.new(-3, 2.5, -12)
	local floorY = seatLocal.Y - 0.5
	local shadowParts: { BasePart } = {}
	local shadowStep: RBXScriptConnection? = nil
	endShadow = function(announce: boolean)
		if not shadowActive then
			return
		end
		shadowActive = false
		if shadowStep then
			shadowStep:Disconnect()
			shadowStep = nil
		end
		for _, part in shadowParts do
			part:Destroy()
		end
		table.clear(shadowParts)
		local round = registry.RoundService
		for _, player in (if round then round:GetRiders() else {}) do
			scareEvent:FireClient(player, "Shadow", { Active = false, EndsAt = 0 })
		end
		if announce then
			notifyRiders("notify.lights_restored", "Good")
		end
		log("Тень: свет вернули")
	end
	local function startShadow()
		if shadowActive or hatch then
			return -- с поломкой не совмещаем
		end
		shadowActive = true
		local run = runId
		-- Тень на Weld к автобусу (едет вместе с ним), шагаем, меняя C0 в осях автобуса
		local box, size = bus:GetBoundingBox()
		local tail = root.CFrame:PointToObjectSpace((box * CFrame.new(0, 0, size.Z / 2 - 2)).Position)
		local pos = Vector3.new(0, floorY + 3, tail.Z)
		local body = Instance.new("Part")
		body.Name = "Shadow"
		body.Size = Vector3.new(2, 5.6, 1.2)
		body.Color = SHADOW
		body.Material = Enum.Material.SmoothPlastic
		body.CanCollide, body.CanQuery, body.CanTouch, body.Massless, body.CastShadow = false, false, false, true, false
		body.CFrame = root.CFrame * CFrame.new(pos)
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = root, body, CFrame.new(pos)
		weld.Parent = body
		body.Parent = bus
		local head = Outfit.attach(body, "ShadowHead", Vector3.new(1.4, 1.4, 1.4), CFrame.new(0, 3.4, 0), SHADOW)
		head.Shape = Enum.PartType.Ball
		local panel = Outfit.attach(root, "FusePanel", Vector3.new(1.2, 1.8, 0.3), CFrame.new(seatLocal.X + 2.6, floorY + 4.5, seatLocal.Z + 1.5), Color3.fromRGB(120, 40, 30))
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Fuse"
		prompt.ActionText = "Lights" -- shortcut: текст на сервере один — CX может перевести у себя
		prompt.HoldDuration = Config.SHADOW_FUSE_HOLD
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = panel
		table.insert(shadowParts, body)
		table.insert(shadowParts, head)
		table.insert(shadowParts, panel)
		prompt.Triggered:Connect(function(player: Player)
			if run == runId and shadowActive and table.find(living(), player) then
				endShadow(true)
			end
		end)
		shadowStep = RunService.Heartbeat:Connect(function(dt: number)
			local roles, ghosts = registry.RoleService, registry.GhostService
			local driver = if roles then roles:GetDriver() else nil
			local best: Player?, bestGap, bestPos = nil, math.huge, Vector3.zero
			for _, player in living() do
				local character = player.Character
				local hrp = if character then character:FindFirstChild("HumanoidRootPart") else nil
				if player ~= driver and hrp and hrp:IsA("BasePart") then
					local p = root.CFrame:PointToObjectSpace(hrp.Position)
					local gap = Vector3.new(p.X - pos.X, 0, p.Z - pos.Z).Magnitude
					if gap < bestGap then
						best, bestGap, bestPos = player, gap, p
					end
				end
			end
			if not best or isLit(root.CFrame:PointToWorldSpace(pos)) then
				return -- некого ловить или стоит под лучом
			end
			if bestGap <= SHADOW_REACH then
				log(`Тень забрала {best.Name}`)
				if ghosts then
					ghosts:Take(best, "shadow")
				end
				return
			end
			local dir = Vector3.new(bestPos.X - pos.X, 0, bestPos.Z - pos.Z).Unit
			pos += dir * math.min(bestGap - SHADOW_REACH * 0.5, Config.SHADOW_SPEED * dt)
			weld.C0 = CFrame.lookAt(pos, pos + dir)
		end)
		local round = registry.RoundService
		for _, player in (if round then round:GetRiders() else {}) do
			scareEvent:FireClient(player, "Shadow", { Active = true, EndsAt = Workspace:GetServerTimeNow() + Config.SHADOW_BLACKOUT_MAX })
		end
		notifyRiders("notify.shadow", "Warn")
		log("Тень: блэкаут")
		task.delay(Config.SHADOW_BLACKOUT_MAX, function()
			if run == runId and shadowActive then
				endShadow(true) -- страховка: свет вернулся сам
			end
		end)
	end

	-- V13 «Фальшивая остановка» (Events.FakeStop): на перегоне — табличка без названия и силуэты. Автопилот постоит и уедет;
	-- открыли двери — входят FAKE_STOP_ANOMALIES опасных аномалий, ошибка ночи, notify.fake_stop_opened.
	local fakeVisual: Folder? = nil
	clearFakeStop = function()
		if fakeVisual then
			fakeVisual:Destroy()
			fakeVisual = nil
		end
	end
	local function fakeStop(leg: number)
		local run = runId
		local pose = route:AddFakeStop(leg, function()
			if run ~= runId then
				return
			end
			NightService:BreakRule()
			notifyRiders("notify.fake_stop_opened", "Bad")
			log("открыли двери на фальшивой остановке")
			for _ = 1, Config.FAKE_STOP_ANOMALIES do
				local kind = runnerKind(Nights[selected].Anomalies)
				if kind then
					passengers:BoardNow(kind.Id)
				end
			end
		end)
		if not pose then
			return
		end
		clearFakeStop()
		local folder = Instance.new("Folder")
		folder.Name = "FakeStop"
		local side = pose * CFrame.new(14, 0, 0) -- тротуар справа, где обычно ждут
		local function dark(name: string, partSize: Vector3, cframe: CFrame): Part
			local part = Instance.new("Part")
			part.Name = name
			part.Size, part.CFrame, part.Anchored = partSize, cframe, true
			part.Color = SHADOW
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			part.Parent = folder
			return part
		end
		local post = dark("SignPost", Vector3.new(0.4, 7, 0.4), side * CFrame.new(-2, 3.5, -6))
		local sign = Instance.new("BillboardGui")
		sign.Size = UDim2.fromScale(16, 4) -- как у настоящих табличек
		sign.StudsOffset = Vector3.new(0, 5, 0)
		sign.MaxDistance = 400
		sign.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(30, 60, 150)
		label.Text = "" -- без названия
		label.Parent = sign
		sign.Parent = post
		for i = 1, 3 do -- люди-силуэты
			local figure = dark("Silhouette", Vector3.new(1.8, 5.4, 1), side * CFrame.new(0.5, 2.9, -3 + i * 2.5))
			dark("SilhouetteHead", Vector3.new(1.3, 1.3, 1.3), figure.CFrame * CFrame.new(0, 3.3, 0)).Shape = Enum.PartType.Ball
		end
		folder.Parent = Workspace:FindFirstChild("Map") or Workspace
		fakeVisual = folder
		log(`фальшивая остановка на перегоне {leg}`)
		journalEvent("FakeStop")
	end

	route.StopChanged:Connect(function(index: number, _name: string, phase: string)
		if phase == "AtStop" then
			clearFakeStop() -- доехали до настоящей — табличку позади убираем
		end
		if not (running and phase == "Departed") then
			return
		end
		if shadowLegs[index] then
			shadowLegs[index] = nil
			local run = runId
			task.delay(math.random(3, 7), function()
				if run == runId and running then
					startShadow()
				end
			end)
		end
		if index == fakeLeg then
			fakeLeg = nil
			fakeStop(index)
		end
	end)

	-- Просьбы остановиться (Events.StopRequests): если в салоне аномалия StopRequest, посреди перегона она просит
	-- остановить. Встал вне зоны остановки, пока просьба в силе (до следующей остановки), — урон и нарушение правила.
	-- На автопилоте автобус между остановками не встаёт, поэтому без водителя урона не бывает.
	local leg = 0 -- растёт на каждой остановке: просьба с прошлого перегона больше не действует
	route.StopChanged:Connect(function(_index: number, _name: string, phase: string)
		if phase == "AtStop" then
			leg += 1
		end
		if not (running and phase == "Departed" and Nights[selected].Events.StopRequests) then
			return
		end
		local myLeg, run = leg, runId
		task.delay(math.random(Config.STOP_REQUEST_ASK_MIN, Config.STOP_REQUEST_ASK_MAX), function()
			if leg ~= myLeg or run ~= runId or not anomalies:HasAboard("StopRequest") then
				return
			end
			log("просят остановить между остановками")
			notifyRiders("notify.stop_request", "Warn")
			while leg == myLeg and run == runId do
				if route:IsStoppedBetweenStops() then
					log("остановились по просьбе — урон")
					anomalies:Damage(Config.STOP_REQUEST_DAMAGE)
					NightService:BreakRule()
					return
				end
				task.wait(STOP_WATCH_STEP)
			end
		end)
	end)
end

-- Самопроверка (только в Studio): звёзды по правилам и данные ночей без опечаток в Id аномалий.
if RunService:IsStudio() then
	local S = NightService.Stars
	assert(S(false, 0, 0) == 0 and S(true, 1, 0) == 1 and S(true, 0, 1) == 2 and S(true, 0, 0) == 3, "[NightService] звёзды считаются не так")
	assert(#Nights == Config.NIGHTS_COUNT, "[NightService] в Nights.luau не столько ночей, сколько Config.NIGHTS_COUNT")
	local known: { [string]: boolean } = {}
	for _, kind in AnomalyTypes do
		known[kind.Id] = true
	end
	for i, night in Nights do
		assert(night.Index == i, `[NightService] ночь {i}: Index {night.Index}`)
		for id in night.Anomalies do
			assert(known[id], `[NightService] ночь {i}: нет аномалии {id} в AnomalyTypes`)
		end
	end
end

return NightService
