--!strict
-- Раунд: Lobby → (кто-то «Готов») Countdown → Running → Results → Lobby.
-- В рейсе сажает игроков в автобус, держит водителя на DriverSeat, у всех в салоне отключает прыжок
-- (в прыжке Humanoid теряет скорость автобуса и улетает к задней стенке) и возвращает отставших.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RateLimit = require(script.Parent.Parent:WaitForChild("RateLimit"))

local READY_RATE = 5 -- LobbyReady в секунду на игрока: сверх — отбрасываем до проверок
local LEFT_BEHIND_DISTANCE = 25 -- studs от центра автобуса: дальше — игрок отстал, возвращаем в салон
local CHECK_INTERVAL = 0.5
local READY_COOLDOWN = 0.3 -- от спама «Готов» (каждое нажатие рассылается всем)
local AISLE_STEP = 4 -- studs между игроками в проходе

local RoundService = {}

local registry: { [string]: any } = {}
local riders: { Player } = {} -- кто едет в этом рейсе

-- Для разбора в Studio (B12): смены состояния и отказы «Готов» видно в Output.
local function log(text: string)
	if RunService:IsStudio() then
		print(`[Round] {text}`)
	end
end

function RoundService:Init(services: { [string]: any })
	registry = services
end

-- Игроки текущего рейса (копия); вне рейса — пусто.
function RoundService:GetRiders(): { Player }
	return table.clone(riders)
end

-- Закончить рейс победой или поражением (AnomalyService зовёт при прочности 0). Настоящая функция — в :Start().
local endRunNow = function(_won: boolean) end
function RoundService:EndRun(won: boolean)
	endRunNow(won)
end

-- Лидер лобби (V2): первый из готовых, выбирает ночь. Вне лобби и отсчёта — nil.
local leaderNow = function(): Player? return nil end
function RoundService:GetLeader(): Player?
	return leaderNow()
end

-- Разослать всем текущий RoundState (NightService: сменилась выбранная ночь).
local broadcastNow = function() end
function RoundService:Broadcast()
	broadcastNow()
end

function RoundService:Start()
	local roles = registry.RoleService
	local route = registry.RouteService
	local bus = Workspace:WaitForChild("Map"):WaitForChild("Bus") :: Model
	local root = bus.PrimaryPart
	local driverSeat = bus:WaitForChild("DriverSeat") :: Seat
	if not (roles and route and root) then
		warn("[RoundService] Нет RoleService, RouteService или Bus.PrimaryPart — раунды не запустятся")
		return
	end
	-- Сиденья — только через Sit(): иначе задевший сиденье кондуктор сядет, а без прыжка уже не встанет.
	for _, seat in bus:GetDescendants() do
		if seat:IsA("BasePart") and (seat.ClassName == "Seat" or seat.ClassName == "VehicleSeat") then
			seat.CanTouch = false
		end
	end

	local roundState = Remotes.Event("RoundState")
	local notify = Remotes.Event("Notify")

	local state = "Lobby"
	local ready: { [string]: boolean } = {} -- [tostring(UserId)] = true
	local readyOrder: { Player } = {} -- готовые по порядку нажатия; первый — лидер
	local countdownEndsAt = 0
	local boarded: { [Player]: boolean } = {}
	local lastReadyAt: { [Player]: number } = {}
	local runNumber = 0 -- M02.4: растёт с каждым рейсом сервера (повтор записи того же рейса DataService отбросит)

	-- Высота пола — от сиденья водителя: так работает и с настоящим автобусом, не только с greybox.
	local floorY = root.CFrame:PointToObjectSpace(driverSeat.Position).Y - driverSeat.Size.Y / 2
	local function aisle(slot: number): CFrame
		return root.CFrame * CFrame.new(0, floorY + 3.5, -4 + (slot - 1) * AISLE_STEP)
	end

	local function snapshot(): { [string]: any }
		if state ~= "Lobby" and state ~= "Countdown" then
			return {}
		end
		local nights, leader = registry.NightService, readyOrder[1]
		return {
			Ready = ready,
			CountdownEndsAt = if state == "Countdown" then countdownEndsAt else nil,
			Night = if nights then nights:GetNight() else 1, -- V2: выбранная ночь
			Leader = if leader then leader.UserId else nil, -- V2: кто выбирает ночь
		}
	end

	local function broadcast()
		log(`состояние {state}`)
		roundState:FireAllClients(state, snapshot())
	end
	broadcastNow = broadcast
	leaderNow = function(): Player?
		return if state == "Lobby" or state == "Countdown" then readyOrder[1] else nil
	end

	-- Готовность игрока; сменился лидер — NightService проверит, открыта ли у него выбранная ночь.
	local function setReady(player: Player, isReady: boolean)
		local before = readyOrder[1]
		local index = table.find(readyOrder, player)
		if isReady then
			ready[tostring(player.UserId)] = true
			if not index then
				table.insert(readyOrder, player)
			end
		else
			ready[tostring(player.UserId)] = nil
			if index then
				table.remove(readyOrder, index)
			end
		end
		local nights = registry.NightService
		if readyOrder[1] ~= before and nights then
			nights:OnLeaderChanged(readyOrder[1]) -- синхронно: отсчёт после setReady стартует с уже проверенной ночью (B08)
		end
	end

	local function endRun(won: boolean)
		if state ~= "Running" then
			return
		end
		state = "Results"
		broadcast()
		if not won then
			route:StopRun() -- поражение посреди перегона: автобус плавно тормозит
			local scares = registry.ScareEventService
			if scares and #riders > 0 then
				scares:Jumpscare() -- проигрыш = скример (GDD «Страх»)
			end
		else
			for _, player in riders do
				notify:FireClient(player, "notify.trip_finished", "Good")
			end
			-- M02.4: «рейс без пропусков» — DataService сам проверит, что маска полная (до ResetRun флаги ещё целы)
			local data = registry.DataService
			if data and data.RecordFullRoute then
				local mask = route:GetOpenedMask()
				for _, player in riders do
					task.spawn(data.RecordFullRoute, data, player, runNumber, mask) -- ходит в профиль
				end
			end
		end
		local anomalies, ghosts = registry.AnomalyService, registry.GhostService
		if anomalies then
			anomalies:FinishRun(won) -- RunEnded с итогами (Taken — из GhostService), бонус и статистика
		end
		if ghosts then
			ghosts:FinishRun()
		end
		task.delay(Config.RESULTS_SCREEN_TIME, function()
			-- Уборка целиком под pcall (B12): упади любой шаг — раунд навсегда остался бы в Results и «Готов» не принимался.
			local cleaned, problem = pcall(function()
				roles:ClearRoles()
				for _, player in table.clone(riders) do -- копия: пока ждём персонажа, кто-то может выйти из игры
					if player.Parent then
						-- в депо; заодно вернёт прыжок и снимет с сиденья
						local ok, err = pcall(player.LoadCharacterAsync, player)
						if not ok then
							warn(`[RoundService] Не удалось вернуть {player.Name} в депо: {err}`)
						end
					end
				end
				table.clear(riders)
				local passengers = registry.PassengerService
				if passengers then
					passengers:Clear()
				end
				route:ResetRun() -- в автобусе никого — можно перенести его на старт
			end)
			if not cleaned then
				warn(`[RoundService] Уборка после рейса упала, всё равно возвращаемся в лобби: {problem}`)
				table.clear(riders)
			end
			state = "Lobby"
			broadcast()
			local analytics = registry.AnalyticsService
			if analytics then
				for _, player in Players:GetPlayers() do
					analytics:EnterDepot(player) -- M01: снова в депо после итогов
				end
			end
		end)
	end

	-- Каждые CHECK_INTERVAL: без прыжка, водитель на месте, отставшие (и только что начавшие рейс) — в салон.
	local function checkRiders()
		local driver = roles:GetDriver()
		for slot, player in riders do
			local character = player.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			local body = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if character and humanoid and body and body:IsA("BasePart") and humanoid.Health > 0 then
				humanoid.JumpHeight = 0
				humanoid.JumpPower = 0
				local seat = humanoid.SeatPart
				local mustMove = if player == driver
					then seat ~= driverSeat
					else not boarded[player] or (body.Position - root.Position).Magnitude > LEFT_BEHIND_DISTANCE
				if mustMove and seat then
					-- Сидящий приварен к сиденью: PivotTo утащил бы сиденье (и автобус). Сначала встаём, переносим на следующей проверке.
					humanoid.Sit = false
				elseif mustMove and player == driver then
					character:PivotTo(driverSeat.CFrame + Vector3.new(0, 3, 0))
					driverSeat:Sit(humanoid)
				elseif mustMove then
					character:PivotTo(aisle(slot))
					body.AssemblyLinearVelocity = root.AssemblyLinearVelocity -- иначе в едущем автобусе сразу снесёт назад
					if boarded[player] then
						notify:FireClient(player, "notify.returned_to_bus", "Warn")
					end
				end
				boarded[player] = true
			end
		end
		if route:IsFinished() then
			endRun(true) -- доехали до конечной
		end
	end
	endRunNow = endRun

	local function startRun()
		table.clear(riders)
		table.clear(boarded)
		table.clear(ready)
		table.clear(readyOrder)
		for _, player in Players:GetPlayers() do
			if #riders < Config.MAX_PLAYERS_PER_BUS then
				table.insert(riders, player)
			end
		end
		if #riders < Config.MIN_PLAYERS_TO_START then
			state = "Lobby"
			broadcast()
			return
		end
		runNumber += 1
		roles:AssignRoles(riders) -- сначала каждому RoleAssigned,
		state = "Running"
		broadcast() -- потом RoundState("Running"),
		local nights, ghosts = registry.NightService, registry.GhostService
		if nights then
			nights:StartRun(riders) -- потом NightInfo
		end
		if ghosts then
			ghosts:StartRun()
		end
		route:StartRun()
		checkRiders() -- сразу сажаем всех в автобус
	end

	local function startCountdown()
		state = "Countdown"
		countdownEndsAt = Workspace:GetServerTimeNow() + Config.LOBBY_COUNTDOWN
		local deadline = countdownEndsAt
		task.delay(Config.LOBBY_COUNTDOWN, function()
			if state == "Countdown" and countdownEndsAt == deadline then
				startRun()
			end
		end)
	end

	-- L01: место-игра на приватном сервере компании — ночь и состав из TeleportData, ждём всех и сразу в рейс; после
	-- итогов прежние Lobby/«Готов» = «Ещё рейс». PLACE_IDS = 0 или Studio — всё как раньше, в одном месте.
	local places = Config.PLACE_IDS
	local singlePlaceReason: string? = nil
	if RunService:IsStudio() then
		singlePlaceReason = "Studio"
	elseif places.Lobby <= 0 or places.Game <= 0 then
		singlePlaceReason = `PLACE_IDS не заданы (Lobby={places.Lobby}, Game={places.Game})`
	elseif places.Lobby == places.Game then
		singlePlaceReason = `PLACE_IDS.Lobby и PLACE_IDS.Game совпадают ({places.Lobby})`
	elseif places.Lobby == game.PlaceId then
		singlePlaceReason = `текущее место и есть лобби (PlaceId={game.PlaceId})`
	elseif game.PlaceId ~= places.Game then
		singlePlaceReason = `текущее место ({game.PlaceId}) не совпадает с PLACE_IDS.Game ({places.Game})`
	end
	local twoPlaces = singlePlaceReason == nil
	if singlePlaceReason then
		if RunService:IsStudio() then
			log(`режим одного места: {singlePlaceReason}`)
		else
			warn(`[RoundService] Режим одного места (без телепорта в лобби): {singlePlaceReason}`)
		end
	else
		print(`[RoundService] Режим двух мест: PlaceId={game.PlaceId}, Lobby={places.Lobby}, PrivateServer={game.PrivateServerId ~= ""}`)
	end
	local arrived = false
	local leaving: { [Player]: true } = {}
	Players.PlayerRemoving:Connect(function(player)
		leaving[player] = nil
	end)

	-- L01b: в депо — профиль сохраняем и отпускаем до TeleportAsync (иначе в депо он ещё занят этим сервером);
	-- не вышло — игрок остаётся здесь со своим профилем.
	local function sendToDepot(player: Player)
		if not twoPlaces or places.Lobby <= 0 or places.Lobby == game.PlaceId then
			warn(`[RoundService] Отмена телепорта {player.Name} в лобби: небезопасная цель (Lobby={places.Lobby}, PlaceId={game.PlaceId})`)
			return
		end
		if leaving[player] then
			return
		end
		leaving[player] = true
		local data = registry.DataService
		local ok, err: any = true, nil
		if data and data.SaveAndReleaseForTeleport then
			ok, err = pcall(data.SaveAndReleaseForTeleport, data, player)
			ok = ok and err == true
		end
		if ok and player.Parent then
			ok, err = pcall(TeleportService.TeleportAsync, TeleportService, places.Lobby, { player })
		end
		if not ok then
			warn(`[RoundService] {player.Name} не отправлен в депо: {err}`)
			if data and data.ResumeAfterTeleportFailure then
				data:ResumeAfterTeleportFailure(player)
			end
			leaving[player] = nil
			if player.Parent then
				notify:FireClient(player, "notify.teleport_failed", "Bad")
			end
		end
	end

	local function arrive(player: Player)
		if not twoPlaces then
			return
		end
		local joinData = player:GetJoinData()
		if game.PrivateServerId == "" then
			print(`[RoundService] {player.Name} на публичном сервере игры (PlaceId={game.PlaceId}, SourcePlaceId={tostring(joinData.SourcePlaceId)}) — отправляем в лобби ({places.Lobby})`)
			task.spawn(sendToDepot, player) -- публичный сервер игры: в депо
			return
		end
		local data: any = joinData.TeleportData -- приходит от клиента-телепорта: каждое поле проверяем ниже
		if arrived or type(data) ~= "table" or type(data.Night) ~= "number" or type(data.Host) ~= "number" or type(data.Members) ~= "table" then
			return
		end
		arrived = true
		local members: { number } = {}
		for _, id in data.Members do
			if type(id) == "number" and #members < Config.MAX_PLAYERS_PER_BUS then
				table.insert(members, id)
			end
		end
		local night, hostId = data.Night, data.Host
		task.spawn(function()
			local deadline = time() + Config.PARTY_ARRIVAL_TIMEOUT
			local function allHere(): boolean
				for _, id in members do
					if not Players:GetPlayerByUserId(id) then
						return false
					end
				end
				return true
			end
			while time() < deadline and not allHere() do
				task.wait(0.5)
			end
			local host = Players:GetPlayerByUserId(hostId) or Players:GetPlayers()[1]
			local profiles, nights = registry.DataService, registry.NightService
			-- ночь проверяем по профилю хозяина — ждём его загрузки (не дольше 10 с)
			local profileDeadline = time() + 10
			while host and host.Parent and profiles and profiles.GetProfile and not profiles:GetProfile(host) and time() < profileDeadline do
				task.wait(0.5)
			end
			if host and nights and nights.SetNight then
				nights:SetNight(night, host)
			end
			log(`компания прибыла: {#Players:GetPlayers()} из {#members}, ночь {if nights then nights:GetNight() else "?"}`)
			if state == "Lobby" and #Players:GetPlayers() > 0 then
				startRun()
			end
		end)
	end
	Players.PlayerAdded:Connect(arrive)
	for _, player in Players:GetPlayers() do
		arrive(player)
	end

	-- «В депо» на итогах (CX): PartyAction("ReturnToDepot"). Не посреди своего рейса — там награды ещё пишутся в профиль.
	local allowDepot = RateLimit.new(1)
	Remotes.Event("PartyAction").OnServerEvent:Connect(function(player: Player, action: unknown)
		if action ~= "ReturnToDepot" or not twoPlaces or not allowDepot(player) then
			return
		end
		if state == "Running" and table.find(riders, player) then
			return
		end
		sendToDepot(player)
	end)
	TeleportService.TeleportInitFailed:Connect(function(player: Player, _result, message: string)
		if leaving[player] then
			warn(`[RoundService] {player.Name} не улетел в депо: {message}`)
			leaving[player] = nil
			local data = registry.DataService
			if data and data.ResumeAfterTeleportFailure then
				data:ResumeAfterTeleportFailure(player)
			end
			notify:FireClient(player, "notify.teleport_failed", "Bad")
		end
	end)

	local allowReady = RateLimit.new(READY_RATE)
	Remotes.Event("LobbyReady").OnServerEvent:Connect(function(player: Player, isReady: unknown)
		if not allowReady(player) or type(isReady) ~= "boolean" or time() - (lastReadyAt[player] or 0) < READY_COOLDOWN then
			return
		end
		if state ~= "Lobby" and state ~= "Countdown" then
			log(`«Готов» от {player.Name} не принят: сейчас {state}`) -- B12: если залипнет, тут видно, в каком состоянии
			return
		end
		lastReadyAt[player] = time()
		setReady(player, isReady)
		local analytics = registry.AnalyticsService
		if isReady and analytics then
			analytics:Ready(player) -- M01: воронка депо → ночь
		end
		if next(ready) == nil then
			state = "Lobby" -- все передумали — отсчёт отменяется
		elseif state == "Lobby" then
			startCountdown()
		end
		broadcast()
	end)

	-- Новому игроку — снимок состояния; если рейс идёт и есть место — он кондуктор (роль раньше снимка, ночь после).
	local function welcome(player: Player)
		if state == "Running" and #riders < Config.MAX_PLAYERS_PER_BUS and not table.find(riders, player) then
			table.insert(riders, player)
			roles:AddConductor(player)
		end
		roundState:FireClient(player, state, snapshot())
		local analytics = registry.AnalyticsService
		if analytics and not table.find(riders, player) then
			analytics:EnterDepot(player) -- M01: зашёл в депо (не сразу в идущий рейс)
		end
		local nights = registry.NightService
		if state == "Running" and nights and table.find(riders, player) then
			nights:SendInfo(player)
		end
	end
	Players.PlayerAdded:Connect(welcome)
	for _, player in Players:GetPlayers() do
		welcome(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		lastReadyAt[player] = nil
		boarded[player] = nil
		local index = table.find(riders, player)
		if index then
			table.remove(riders, index)
		end
		local key = tostring(player.UserId)
		if ready[key] then
			setReady(player, false)
			if state == "Countdown" and next(ready) == nil then
				state = "Lobby"
			end
			broadcast()
		end
		if state == "Running" and #riders == 0 then
			endRun(false)
		end
	end)

	while true do
		task.wait(CHECK_INTERVAL)
		if state == "Running" then
			checkRiders()
		end
	end
end

return RoundService
