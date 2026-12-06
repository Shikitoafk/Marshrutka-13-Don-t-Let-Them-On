--!strict
-- L01, место-лобби: компании в маршрутках депо. «Сесть» — серверный ProximityPrompt у двери BusN; первый севший — хозяин.
-- Хозяин: ночь (NightSelect), открыто/только друзья, «Поехали» → PARTY_COUNTDOWN → вся компания телепортом на свой
-- приватный сервер места-игры (ReserveServer + TeleportAsync, TeleportData {Night, Host, Members}).
-- PLACE_IDS.Game = 0 или Studio — телепорта нет: отсчёт доходит до конца и компания остаётся (тест UI без публикации).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Nights = require(Shared:WaitForChild("Nights"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RateLimit = require(script.Parent.Parent:WaitForChild("RateLimit"))

local ACTION_RATE = 4 -- PartyAction/NightSelect в секунду на игрока

type Party = { bus: number, members: { Player }, open: boolean, night: number, startsAt: number?, token: number }

local PartyService = {}

local registry: { [string]: any } = {}
local parties: { [number]: Party } = {} -- [номер маршрутки] = компания
local partyOf: { [Player]: Party } = {}

local function log(text: string)
	if RunService:IsStudio() then
		print(`[Party] {text}`)
	end
end

local function notify(player: Player, key: string, kind: string)
	Remotes.Event("Notify"):FireClient(player, key, kind)
end

-- Сколько ночей открыто у игрока (как NightService: в Studio StudioAllNights открывает все).
local function unlockedNight(player: Player): number
	if RunService:IsStudio() and Workspace:GetAttribute("StudioAllNights") == true then
		return #Nights
	end
	local data = registry.DataService
	if data and data.GetUnlockedNight then
		local ok, night = pcall(data.GetUnlockedNight, data, player)
		return if ok and type(night) == "number" then math.clamp(math.floor(night), 1, #Nights) else 1
	end
	return 1
end

local function busModel(index: number): Model?
	local depot = Workspace:FindFirstChild("Depot")
	local buses = depot and depot:FindFirstChild("Buses")
	local bus = buses and buses:FindFirstChild(`Bus{index}`)
	return if bus and bus:IsA("Model") then bus else nil
end

-- Участникам — PartyState, всем — атрибуты занятости на маршрутке.
local function broadcast(index: number)
	local party = parties[index]
	local bus = busModel(index)
	if bus then
		bus:SetAttribute("Taken", if party then #party.members else 0)
		bus:SetAttribute("Open", if party then party.open else true)
		bus:SetAttribute("Night", if party then party.night else 0)
		bus:SetAttribute("StartsAt", if party and party.startsAt then party.startsAt else 0)
	end
	if not party then
		return
	end
	local ids = {}
	for _, member in party.members do
		table.insert(ids, member.UserId)
	end
	local state = { Bus = index, Host = party.members[1].UserId, Members = ids, Night = party.night, Open = party.open, StartsAt = party.startsAt }
	for _, member in party.members do
		Remotes.Event("PartyState"):FireClient(member, state)
	end
end

local function leave(player: Player)
	local party = partyOf[player]
	if not party then
		return
	end
	partyOf[player] = nil
	local i = table.find(party.members, player)
	if i then
		table.remove(party.members, i) -- ушёл хозяин — хозяином становится следующий
	end
	if player.Parent then
		Remotes.Event("PartyState"):FireClient(player, nil)
	end
	if #party.members == 0 then
		party.token += 1 -- отсчёт пустой компании не сработает
		parties[party.bus] = nil
	elseif i == 1 then
		party.night = math.min(party.night, unlockedNight(party.members[1]))
	end
	broadcast(party.bus)
end

-- L01b: вернуть профили тем, кто остался на этом сервере (отмена или ошибка телепорта).
local function resume(players: { Player })
	local data = registry.DataService
	if data and data.ResumeAfterTeleportFailure then
		for _, player in players do
			data:ResumeAfterTeleportFailure(player)
		end
	end
end

local function teleport(party: Party, token: number)
	local placeId = Config.PLACE_IDS.Game
	if placeId <= 0 or placeId == game.PlaceId or RunService:IsStudio() then
		local reason = if RunService:IsStudio()
			then "Studio"
			elseif placeId <= 0 then `PLACE_IDS.Game={placeId}`
			else `PLACE_IDS.Game совпадает с текущим PlaceId ({game.PlaceId})`
		if RunService:IsStudio() then
			log(`маршрутка {party.bus}: телепорт отключён ({reason})`)
		else
			warn(`[PartyService] Маршрутка {party.bus}: телепорт отключён ({reason})`)
		end
		party.startsAt = nil
		broadcast(party.bus)
		return
	end
	local function fail(released: { Player }, why: string)
		warn(`[PartyService] Телепорт маршрутки {party.bus} не удался: {why}`)
		resume(released)
		if party.token == token then
			party.startsAt = nil
		end
		for _, member in party.members do
			notify(member, "notify.teleport_failed", "Bad")
		end
		broadcast(party.bus)
	end
	local reserved, code = pcall(TeleportService.ReserveServer, TeleportService, placeId)
	if not reserved then
		fail({}, tostring(code))
		return
	end
	-- Профиль каждого сохраняем и отпускаем до TeleportAsync, иначе в игре он ещё занят этим сервером.
	-- Не вышло хоть у одного — едут все или никто: остальным профили возвращаем.
	local data = registry.DataService
	local released: { Player } = {}
	for _, member in table.clone(party.members) do
		table.insert(released, member)
		if data and data.SaveAndReleaseForTeleport then
			local ok, saved = pcall(data.SaveAndReleaseForTeleport, data, member)
			if not (ok and saved) then
				fail(released, `профиль {member.Name} не сохранился ({if ok then "false" else saved})`)
				return
			end
		end
	end
	if party.token ~= token then
		resume(released) -- пока сохраняли, хозяин отменил или все вышли
		return
	end
	local members: { Player } = {}
	local ids: { number } = {}
	for _, member in released do
		if partyOf[member] == party and member.Parent then
			table.insert(members, member)
			table.insert(ids, member.UserId)
		else
			resume({ member }) -- вышел из компании, пока сохраняли
		end
	end
	if #members == 0 then
		return
	end
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = code
	-- Игра этим данным не верит: ночь перепроверит по профилю хозяина, Members — только чтобы подождать всех
	options:SetTeleportData({ Night = party.night, Host = members[1].UserId, Members = ids })
	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, placeId, members, options)
	if not ok then
		fail(members, tostring(err))
	end
end

local function board(player: Player, index: number)
	if partyOf[player] then
		return
	end
	local party = parties[index]
	if party then
		local host = party.members[1]
		if party.startsAt and Workspace:GetServerTimeNow() >= party.startsAt then
			return -- уже отправляется: профили компании сохраняются
		end
		if #party.members >= Config.MAX_PLAYERS_PER_BUS then
			notify(player, "notify.party_full", "Warn")
			return
		end
		if not party.open then
			local ok, friends = pcall(player.IsFriendsWithAsync, player, host.UserId) -- ходит в сеть
			if not (ok and friends) then
				notify(player, "notify.party_closed", "Warn")
				return
			end
		end
		if partyOf[player] or parties[index] ~= party or #party.members >= Config.MAX_PLAYERS_PER_BUS then
			return -- пока ждали IsFriendsWith, всё могло поменяться
		end
		table.insert(party.members, player)
	else
		party = { bus = index, members = { player }, open = true, night = unlockedNight(player), startsAt = nil, token = 0 }
		parties[index] = party
	end
	partyOf[player] = party
	log(`{player.Name} сел в маршрутку {index}`)
	broadcast(index)
end

function PartyService:Init(services: { [string]: any })
	registry = services
end

function PartyService:Start()
	for i = 1, Config.LOBBY_BUSES do
		local bus = busModel(i)
		local door = bus and (bus:FindFirstChild("Door") or bus.PrimaryPart)
		if not (bus and door and door:IsA("BasePart")) then
			warn(`[PartyService] Нет Depot.Buses.Bus{i} с дверью — в неё не сесть`)
			continue
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Board"
		prompt.ActionText = "Board" -- shortcut: текст на сервере один — CX может перевести у себя, как «Start engine»
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = door
		prompt.Triggered:Connect(function(player: Player)
			board(player, i)
		end)
		broadcast(i)
	end

	local allow = RateLimit.new(ACTION_RATE)
	Remotes.Event("PartyAction").OnServerEvent:Connect(function(player: Player, action: unknown)
		if not allow(player) or type(action) ~= "string" then
			return
		end
		local party = partyOf[player]
		if not party then
			return
		end
		if action == "Leave" then
			leave(player)
			return
		end
		if party.members[1] ~= player then
			return -- остальное — только хозяин
		end
		if action == "Open" or action == "Close" then
			party.open = action == "Open"
		elseif action == "Start" and not party.startsAt then
			party.token += 1
			local token = party.token
			party.startsAt = Workspace:GetServerTimeNow() + Config.PARTY_COUNTDOWN
			local analytics = registry.AnalyticsService
			for _, member in party.members do
				if analytics then
					analytics:Ready(member) -- M01: «нажал Готов» = поехали
				end
			end
			task.delay(Config.PARTY_COUNTDOWN, function()
				if party.token == token and party.startsAt and #party.members > 0 then
					teleport(party, token)
				end
			end)
		elseif action == "Cancel" and party.startsAt then
			party.token += 1
			party.startsAt = nil
		else
			return
		end
		broadcast(party.bus)
	end)

	-- Ночь выбирает хозяин компании, не выше открытой у него (V2: тот же ремоут, что у лидера в игре).
	Remotes.Event("NightSelect").OnServerEvent:Connect(function(player: Player, night: unknown)
		if not allow(player) or type(night) ~= "number" or night ~= math.floor(night) or night < 1 or night > #Nights then
			return
		end
		local party = partyOf[player]
		if party and party.members[1] == player and night <= unlockedNight(player) then
			party.night = night
			broadcast(party.bus)
		end
	end)

	TeleportService.TeleportInitFailed:Connect(function(player: Player, _result, message: string)
		warn(`[PartyService] {player.Name} не улетел: {message}`)
		resume({ player })
		local party = partyOf[player]
		if party then
			party.startsAt = nil
			broadcast(party.bus)
		end
		notify(player, "notify.teleport_failed", "Bad")
	end)

	local function joined(player: Player)
		local analytics = registry.AnalyticsService
		if analytics then
			analytics:EnterDepot(player) -- M01
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
	Players.PlayerRemoving:Connect(leave) -- и после удачного телепорта: компания освобождает маршрутку
end

return PartyService
