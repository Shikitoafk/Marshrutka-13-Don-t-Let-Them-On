--!strict

local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Cosmetics = require(Shared:WaitForChild("Cosmetics"))
local DailyRewards = require(Shared:WaitForChild("DailyRewards"))
local JournalEntries = require(Shared:WaitForChild("JournalEntries"))
local Nights = require(Shared:WaitForChild("Nights"))
local PlayerSettings = require(Shared:WaitForChild("PlayerSettings"))
local Quests = require(Shared:WaitForChild("Quests"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local RateLimit = require(script.Parent.Parent.RateLimit)

local AUTOSAVE_INTERVAL = 2 * 60
local LOAD_RETRY_INTERVAL = 30
local LEASE_DURATION = 3 * AUTOSAVE_INTERVAL
local MAX_ATTEMPTS = 4
local SHUTDOWN_TIMEOUT = 29 -- Roblox даёт серверу 30 секунд.
local MAX_SAFE_INTEGER = 2 ^ 53 - 1

type StatName = "Runs" | "Wins" | "Caught"
type JournalCategory = "Anomalies" | "Events" | "Endings"
type Found = { [string]: boolean }
type Journal = { Anomalies: Found, Events: Found, Endings: Found }
type Daily = { Day: number, Step: number, Amount: number }
type QuestProgress = { Period: number, Counts: { [Quests.Metric]: number } }
type QuestBook = { Day: QuestProgress, Week: QuestProgress }
export type Profile = {
	Tenge: number,
	Stats: { [StatName]: number },
	OwnedSkins: { string },
	UnlockedNight: number,
	BestStars: { [string]: number },
	OwnedCosmetics: { [string]: boolean },
	Equipped: { [Cosmetics.Category]: string },
	Settings: PlayerSettings.Values,
	Journal: Journal,
	Daily: Daily,
	Quests: QuestBook,
	FavoriteRewarded: boolean,
	DispatcherSeen: boolean,
}

type Session = {
	player: Player,
	key: string,
	id: string,
	profile: Profile?,
	lastFullRoute: number,
	expiresAt: number,
	loading: boolean,
	recovering: boolean,
	saving: boolean,
	closing: boolean,
	teleporting: ("Saving" | "Released")?,
	changed: BindableEvent,
}

type Transform = (any, DataStoreKeyInfo?) -> (any, { number }?, { [string]: any }?)

local DataService = {}
local store: GlobalDataStore? = nil
local memoryOnly = false
local currencyChanged = Remotes.Event("CurrencyChanged")
local notify = Remotes.Event("Notify")
local sessions: { [Player]: Session } = {}
local departed: { [Player]: boolean } = {}
setmetatable(departed, { __mode = "k" })
local shuttingDown = false
local monetization: { HasVIP: (any, Player) -> boolean }? = nil
local nightService: { GetNight: (any) -> number }? = nil
local rounds: { GetRiders: (any) -> { Player } }? = nil
local analytics: { Purchase: (any, Player, "tenge", string) -> () }? = nil
local cosmeticLastCall: { [Player]: number } = {}
local cosmeticBusy: { [Player]: boolean } = {}
setmetatable(cosmeticLastCall, { __mode = "k" })
setmetatable(cosmeticBusy, { __mode = "k" })

local function asInteger(value: any): number?
	if type(value) == "number" and math.abs(value) <= MAX_SAFE_INTEGER and value % 1 == 0 then
		return value
	end
	return nil
end

local function readDiscoveries(raw: any, ids: { string }): Found
	local found: Found = {}
	if type(raw) == "table" then
		for _, id in ids do
			if raw[id] == true then found[id] = true end
		end
	end
	return found
end

local function readQuestPeriod(raw: any, period: number, goals: { Quests.Goal }): QuestProgress
	local counts: { [Quests.Metric]: number } = {}
	if type(raw) == "table" and raw.Period == period and type(raw.Counts) == "table" then
		for _, goal in goals do
			counts[goal.Metric] = math.clamp(asInteger(raw.Counts[goal.Metric]) or 0, 0, goal.Target)
		end
	end
	return { Period = period, Counts = counts }
end

local function readProfile(raw: any): Profile
	local data = if type(raw) == "table" then raw else {}
	local stats = if type(data.Stats) == "table" then data.Stats else {}
	local skins: { string } = {}
	local bestStars: { [string]: number } = {}
	local owned: { [string]: boolean } = {}
	local equipped: { [Cosmetics.Category]: string } = {}
	local journal = if type(data.Journal) == "table" then data.Journal else {}
	local daily = if type(data.Daily) == "table" then data.Daily else {}
	local quests = if type(data.Quests) == "table" then data.Quests else {}
	local periods = Quests.periodsAt(os.time())
	for _, category: Cosmetics.Category in Cosmetics.Categories do
		for _, item in Cosmetics.list(category) do
			if item.Id == Cosmetics.Default[category] or (type(data.OwnedCosmetics) == "table" and data.OwnedCosmetics[item.Id] == true) then
				owned[item.Id] = true
			end
		end
		local id = if type(data.Equipped) == "table" then data.Equipped[category] else nil
		equipped[category] = if type(id) == "string" and owned[id] and Cosmetics.find(category, id) then id else Cosmetics.Default[category]
	end
	if type(data.BestStars) == "table" then
		for night = 1, #Nights do
			local key = tostring(night)
			local stars = asInteger(data.BestStars[key])
			if stars and stars >= 1 and stars <= 3 then
				bestStars[key] = stars
			end
		end
	end
	if type(data.OwnedSkins) == "table" then
		for _, skin in ipairs(data.OwnedSkins) do
			if type(skin) == "string" then
				table.insert(skins, skin)
			end
		end
	end
	local endings = readDiscoveries(journal.Endings, JournalEntries.Endings)
	local bestFinalStars = bestStars[tostring(#Nights)]
	if bestFinalStars then endings[if bestFinalStars >= 2 then "Good" else "Bad"] = true end
	return {
		Tenge = asInteger(data.Tenge) or 0,
		Stats = {
			Runs = math.max(0, asInteger(stats.Runs) or 0),
			Wins = math.max(0, asInteger(stats.Wins) or 0),
			Caught = math.max(0, asInteger(stats.Caught) or 0),
		},
		OwnedSkins = skins,
		UnlockedNight = math.clamp(asInteger(data.UnlockedNight) or 1, 1, #Nights),
		BestStars = bestStars,
		OwnedCosmetics = owned,
		Equipped = equipped,
		Settings = PlayerSettings.normalize(data.Settings) or table.clone(PlayerSettings.Default),
		Journal = {
			Anomalies = readDiscoveries(journal.Anomalies, JournalEntries.Anomalies),
			Events = readDiscoveries(journal.Events, JournalEntries.Events),
			Endings = endings,
		},
		Daily = {
			Day = math.max(-1, asInteger(daily.Day) or -1),
			Step = math.clamp(asInteger(daily.Step) or 0, 0, #DailyRewards.Amounts),
			Amount = math.max(0, asInteger(daily.Amount) or 0),
		},
		Quests = {
			Day = readQuestPeriod(quests.Day, periods.Day, Quests.Goals.Day),
			Week = readQuestPeriod(quests.Week, periods.Week, Quests.Goals.Week),
		},
		FavoriteRewarded = data.FavoriteRewarded == true,
		DispatcherSeen = data.DispatcherSeen == true,
	}
end

local function copyProfile(profile: Profile): Profile
	return {
		Tenge = profile.Tenge,
		Stats = table.clone(profile.Stats),
		OwnedSkins = table.clone(profile.OwnedSkins),
		UnlockedNight = profile.UnlockedNight,
		BestStars = table.clone(profile.BestStars),
		OwnedCosmetics = table.clone(profile.OwnedCosmetics),
		Equipped = table.clone(profile.Equipped),
		Settings = table.clone(profile.Settings),
		Journal = {
			Anomalies = table.clone(profile.Journal.Anomalies),
			Events = table.clone(profile.Journal.Events),
			Endings = table.clone(profile.Journal.Endings),
		},
		Daily = table.clone(profile.Daily),
		Quests = {
			Day = { Period = profile.Quests.Day.Period, Counts = table.clone(profile.Quests.Day.Counts) },
			Week = { Period = profile.Quests.Week.Period, Counts = table.clone(profile.Quests.Week.Counts) },
		},
		FavoriteRewarded = profile.FavoriteRewarded,
		DispatcherSeen = profile.DispatcherSeen,
	}
end

local function grantDaily(profile: Profile): boolean
	local daily = profile.Daily
	local today = DailyRewards.dayAt(os.time())
	local nextStep = DailyRewards.nextStep(daily.Day, daily.Step, today)
	if not nextStep then return false end
	local balance = asInteger(profile.Tenge + DailyRewards.Amounts[nextStep])
	if not balance then return false end
	daily.Day, daily.Step, daily.Amount = today, nextStep, balance - profile.Tenge
	profile.Tenge = balance
	return true
end

local function refreshQuests(profile: Profile)
	local periods = Quests.periodsAt(os.time())
	for _, period in Quests.Periods do
		local index = periods[period]
		if profile.Quests[period].Period < index then
			profile.Quests[period] = { Period = index, Counts = {} }
		end
	end
end

local function leaseExpiry(info: DataStoreKeyInfo?, sessionId: string): number?
	if not info then
		return nil
	end
	local metadata = info:GetMetadata()
	return if metadata.SessionId == sessionId then asInteger(metadata.SessionExpiresAt) else nil
end

local function updateWithRetry(key: string, transform: Transform, expectedOwner: string?): (any, DataStoreKeyInfo?, boolean)
	local reason: any = "профиль занят или повреждён"
	for attempt = 1, MAX_ATTEMPTS do
		if memoryOnly then
			return nil, nil, false
		end
		local ok, result, keyInfo = pcall(function()
			local currentStore = store or DataStoreService:GetDataStore(Config.DATASTORE_NAME)
			store = currentStore
			return currentStore:UpdateAsync(key, transform)
		end)
		if ok and (not expectedOwner or (result ~= nil and leaseExpiry(keyInfo, expectedOwner))) then
			return result, keyInfo, true
		end
		if not ok then
			local message = string.lower(tostring(result))
			local unpublished = string.find(message, "you must publish this place", 1, true)
			local studioApisDisabled = string.find(message, "studioaccesstoapisnotallowed", 1, true)
				or string.find(message, "studio access to apis is not enabled", 1, true)
			if RunService:IsStudio() and (unpublished or studioApisDisabled) then
				if not memoryOnly then
					memoryOnly = true
					local fallbackReason = if unpublished then "Плейс не опубликован." else "Доступ Studio к API выключен."
					warn(`[DataService] {fallbackReason} Профили доступны на время теста и не сохраняются.`)
				end
				return nil, nil, false
			end
			reason = result
		end
		if attempt < MAX_ATTEMPTS then
			task.wait(2 ^ (attempt - 1))
		end
	end
	warn(`[DataService] Не удалось обновить профиль {key}: {reason}`)
	return nil, nil, false
end

local function keyMetadata(info: DataStoreKeyInfo?): { [string]: any }
	return if info then table.clone(info:GetMetadata()) else {}
end

local function keyUsers(info: DataStoreKeyInfo?, userId: number): { number }
	local users = if info then info:GetUserIds() else {}
	if userId > 0 and not table.find(users, userId) then
		users = table.clone(users)
		table.insert(users, userId)
	end
	return users
end

local function publishTenge(player: Player, tenge: number)
	local existing = player:FindFirstChild("leaderstats")
	local folder: Instance
	if existing then
		folder = existing
	else
		local leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
		folder = leaderstats
	end
	local stat = folder:FindFirstChild("₸")
	if not stat then
		local balance = Instance.new("IntValue")
		balance.Name = "₸"
		balance.Value = tenge
		balance.Parent = folder
	elseif stat:IsA("IntValue") then
		stat.Value = tenge
	end
	currencyChanged:FireClient(player, tenge)
end

local function retryLoad(session: Session, load: (Session) -> ())
	if session.closing or shuttingDown or session.player.Parent ~= Players then
		return
	end
	if not session.recovering then
		session.recovering = true
		notify:FireClient(session.player, "notify.balance_unavailable", "Warn")
	end
	task.delay(LOAD_RETRY_INTERVAL, function()
		if not shuttingDown and not session.closing and not session.teleporting and not session.loading
			and session.recovering and sessions[session.player] == session and session.player.Parent == Players then
			session.loading = true
			load(session)
		end
	end)
end

local function loadSession(session: Session)
	local retainedProfile = session.profile
	local retainedLease = false
	local raw, info = updateWithRetry(session.key, function(current, currentInfo)
		local metadata = keyMetadata(currentInfo)
		local owner, expiresAt = metadata.SessionId, metadata.SessionExpiresAt
		if owner ~= session.id and type(owner) == "string" and type(expiresAt) == "number" and expiresAt > os.time() then
			return nil
		end
		if current ~= nil and type(current) ~= "table" then
			return nil
		end
		retainedLease = owner == session.id
		metadata.SessionId = session.id
		metadata.SessionExpiresAt = os.time() + LEASE_DURATION
		return current or readProfile(nil), keyUsers(currentInfo, session.player.UserId), metadata
	end, session.id)

	local expiresAt = leaseExpiry(info, session.id)
	if (raw and expiresAt) or memoryOnly then
		-- Keep unsaved changes after a failed handoff only if this server still owned the record.
		local profile = if retainedProfile and (retainedLease or memoryOnly) then retainedProfile else readProfile(raw)
		session.profile = profile
		session.expiresAt = expiresAt or math.huge
		if not session.closing and session.player.Parent == Players then
			grantDaily(profile)
			session.player:SetAttribute("ShowDispatcher", not profile.DispatcherSeen)
			session.player:SetAttribute("UnlockedNight", profile.UnlockedNight)
			for _, category: Cosmetics.Category in Cosmetics.Categories do
				session.player:SetAttribute("Equipped" .. category, profile.Equipped[category])
			end
			publishTenge(session.player, profile.Tenge)
			if session.recovering then
				notify:FireClient(session.player, "notify.balance_restored", "Good")
			end
		end
		session.recovering = false
	else
		retryLoad(session, loadSession)
	end
	session.loading = false
	session.changed:Fire()
end

local function openSession(player: Player): Session?
	if shuttingDown or departed[player] or player.Parent ~= Players then
		return nil
	end
	local existing = sessions[player]
	if existing then
		return existing
	end
	local session: Session = {
		player = player,
		key = tostring(player.UserId),
		id = HttpService:GenerateGUID(false),
		profile = nil,
		lastFullRoute = 0,
		expiresAt = 0,
		loading = true,
		recovering = false,
		saving = false,
		closing = false,
		teleporting = nil,
		changed = Instance.new("BindableEvent"),
	}
	sessions[player] = session
	task.spawn(loadSession, session)
	return session
end

local function saveSession(session: Session, final: boolean): boolean
	local profile = session.profile
	if not profile or memoryOnly or session.saving or (not final and (session.closing or session.teleporting)) then
		return false
	end
	session.saving = true
	local snapshot = copyProfile(profile)
	local written, info, ok = updateWithRetry(session.key, function(current, currentInfo)
		local metadata = keyMetadata(currentInfo)
		if metadata.SessionId ~= session.id or type(current) ~= "table" then
			return nil
		end
		-- Сохраняем только поля профиля, чтобы не потерять незнакомые поля записи.
		local record = table.clone(current)
		local stats = if type(record.Stats) == "table" then table.clone(record.Stats) else {}
		for name, value in snapshot.Stats do
			stats[name] = value
		end
		record.Tenge = snapshot.Tenge
		record.Stats = stats
		record.OwnedSkins = snapshot.OwnedSkins
		record.UnlockedNight = snapshot.UnlockedNight
		record.BestStars = snapshot.BestStars
		record.OwnedCosmetics = snapshot.OwnedCosmetics
		record.Equipped = snapshot.Equipped
		record.Settings = snapshot.Settings
		record.Journal = snapshot.Journal
		record.Daily = snapshot.Daily
		record.Quests = snapshot.Quests
		record.FavoriteRewarded = snapshot.FavoriteRewarded
		record.DispatcherSeen = snapshot.DispatcherSeen
		metadata.SessionId = if final then nil else session.id
		metadata.SessionExpiresAt = if final then nil else os.time() + LEASE_DURATION
		return record, keyUsers(currentInfo, session.player.UserId), metadata
	end, nil)

	local saved = ok and written ~= nil
	if memoryOnly then
		session.expiresAt = math.huge
	elseif saved and final then
		session.profile = nil
		session.expiresAt = 0
	elseif ok and not final then
		local expiresAt = leaseExpiry(info, session.id)
		if written and expiresAt then
			session.expiresAt = expiresAt
		else
			session.profile = nil
			session.expiresAt = 0
			retryLoad(session, loadSession)
		end
	end
	session.saving = false
	session.changed:Fire()
	return saved
end

local function closeSession(session: Session)
	if session.closing then
		return
	end
	session.closing = true
	session.changed:Fire()
	while session.loading or session.saving do
		session.changed.Event:Wait()
	end
	saveSession(session, true)
	sessions[session.player] = nil
end

local function resumeSession(session: Session)
	session.teleporting = nil
	if not session.loading then
		session.loading = true
		task.spawn(loadSession, session)
	end
end

-- Call after reserving the destination and before TeleportAsync. A false result cancels the trip.
function DataService:SaveAndReleaseForTeleport(player: Player): boolean
	local session = openSession(player)
	if not session or session.closing or session.teleporting or memoryOnly then
		return false
	end
	session.teleporting = "Saving"
	while not session.closing and (session.loading or session.saving) do
		session.changed.Event:Wait()
	end
	if not session.closing and not shuttingDown and player.Parent == Players and saveSession(session, true) then
		session.teleporting = "Released"
		return not session.closing and not shuttingDown and player.Parent == Players
	end
	if session.profile then
		-- An UpdateAsync error can leave an unknown result. Confirm ownership again before accepting writes.
		session.expiresAt = 0
	end
	if not session.closing and not shuttingDown and player.Parent == Players then
		resumeSession(session)
	end
	return false
end

-- Call for players who remain on this server after a failed teleport or a cancelled group departure.
function DataService:ResumeAfterTeleportFailure(player: Player)
	local session = sessions[player]
	if session and session.teleporting == "Released" and not session.closing and not shuttingDown and player.Parent == Players then
		resumeSession(session)
	end
end

local function mutableProfile(player: Player): Profile?
	local session = openSession(player)
	if not session then
		return nil
	end
	while session.loading and not session.closing and not session.teleporting and not shuttingDown do
		session.changed.Event:Wait()
	end
	if session.closing or session.teleporting or shuttingDown or session.expiresAt <= os.time() then
		return nil
	end
	return session.profile
end

function DataService:GetProfile(player: Player): Profile?
	local session = sessions[player]
	if shuttingDown or not session or session.closing or session.teleporting or session.expiresAt <= os.time() then
		return nil
	end
	local profile = session.profile
	return if profile then copyProfile(profile) else nil
end

function DataService:GetUnlockedNight(player: Player): number
	local profile = mutableProfile(player)
	return if profile then profile.UnlockedNight else 1
end

-- Сервер вызывает после того, как запись больше не раскрывает аномалию текущего рейса.
function DataService:RecordJournalEntry(player: Player, category: JournalCategory, id: string): boolean
	if (category ~= "Anomalies" and category ~= "Events" and category ~= "Endings")
		or not table.find(JournalEntries[category], id)
	then
		return false
	end
	local profile = mutableProfile(player)
	if not profile then return false end
	if profile.Journal[category][id] then return true end
	if category == "Anomalies" then
		local amount = JournalEntries.DiscoveryReward
		local balance = asInteger(profile.Tenge + amount)
		if not balance then return false end
		profile.Journal.Anomalies[id], profile.Tenge = true, balance
		publishTenge(player, balance)
		notify:FireClient(player, "notify.journal_discovered", "Good", { reward = amount })
		return true
	end
	profile.Journal[category][id] = true
	return true
end

local function awardBadge(player: Player, key: string)
	local badges: { [string]: number } = Config.BADGES
	local id = badges[key] or 0
	if id <= 0 or player.UserId <= 0 then return end
	task.spawn(function()
		local ok, awarded = pcall(function()
			return not BadgeService:UserHasBadgeAsync(player.UserId, id) and BadgeService:AwardBadgeAsync(player.UserId, id)
		end)
		if not ok then warn(`[DataService] Бейдж {id}: {awarded}`) end
		if ok and awarded and player.Parent == Players then
			notify:FireClient(player, "notify.badge_earned", "Good", { badge = key })
		end
	end)
end

function DataService:RecordNight(player: Player, night: number, stars: number): boolean
	if not asInteger(night) or not Nights[night] or not asInteger(stars) or stars < 1 or stars > 3 then
		return false
	end
	local profile = mutableProfile(player)
	if not profile then return false end

	local key = tostring(night)
	profile.BestStars[key] = math.max(profile.BestStars[key] or 0, stars)
	if night == #Nights then profile.Journal.Endings[if stars >= 2 then "Good" else "Bad"] = true end
	profile.UnlockedNight = math.max(profile.UnlockedNight, math.min(night + 1, #Nights))
	player:SetAttribute("UnlockedNight", profile.UnlockedNight)
	awardBadge(player, "Night" .. key)
	if stars == 3 then awardBadge(player, "PerfectNight") end
	return true
end

function DataService:AddTenge(player: Player, amount: number): boolean
	if asInteger(amount) == nil then
		return false
	end
	local profile = mutableProfile(player)
	if not profile then
		return false
	end
	local passes = monetization
	local multiplier = if amount > 0 and passes and passes:HasVIP(player) then 2 else 1
	local balance = asInteger(profile.Tenge + amount * multiplier)
	if balance == nil then
		return false
	end
	if balance ~= profile.Tenge then
		profile.Tenge = balance
		publishTenge(player, balance)
	end
	return true
end

local function advanceQuests(player: Player, profile: Profile, metric: Quests.Metric)
	refreshQuests(profile)
	local payout = 0
	local updated: { { Counts: { [Quests.Metric]: number }, Value: number } } = {}
	for _, period in Quests.Periods do
		local goals = Quests.Goals[period]
		local counts = profile.Quests[period].Counts
		for _, goal in goals do
			if goal.Metric ~= metric then continue end
			local count = counts[metric] or 0
			if count >= goal.Target then break end
			if count + 1 == goal.Target then payout += goal.Reward end
			table.insert(updated, { Counts = counts, Value = count + 1 })
			break
		end
	end
	local balance = asInteger(profile.Tenge + payout)
	if not balance then return end
	for _, update in updated do update.Counts[metric] = update.Value end
	if #updated > 0 then
		player:SetAttribute("QuestProgressRevision", (asInteger(player:GetAttribute("QuestProgressRevision")) or 0) + 1)
	end
	if payout > 0 then
		profile.Tenge = balance
		publishTenge(player, balance)
	end
end

function DataService:IncrementStat(player: Player, name: string): boolean
	if name ~= "Runs" and name ~= "Wins" and name ~= "Caught" then
		return false
	end
	local profile = mutableProfile(player)
	if not profile then
		return false
	end
	local value = asInteger(profile.Stats[name] + 1)
	if value == nil then
		return false
	end
	profile.Stats[name] = value
	if name == "Wins" or name == "Caught" then advanceQuests(player, profile, name) end
	return true
end

-- Номер рейса монотонно растёт в рамках сервера. Каждый бит соответствует обслуженной остановке.
function DataService:RecordFullRoute(player: Player, runNumber: number, stopMask: number): boolean
	if not asInteger(runNumber) or runNumber < 1 or stopMask ~= Quests.FullStopMask then return false end
	local profile = mutableProfile(player)
	local session = sessions[player]
	if not (profile and session) or runNumber <= session.lastFullRoute then return false end
	session.lastFullRoute = runNumber
	advanceQuests(player, profile, "FullRoute")
	return true
end

local function cosmeticAction(player: Player, action: unknown, category: unknown, id: unknown): (boolean, string)
	if (category ~= "Flashlight" and category ~= "TakenEffect") or type(id) ~= "string" or #id > 32
		or (action ~= "Buy" and action ~= "Equip")
	then
		return false, "shop.unavailable"
	end
	local item = Cosmetics.find(category, id)
	if not item or item.GamepassId == 0 then return false, "shop.unavailable" end
	local round = rounds
	if round and table.find(round:GetRiders(), player) then return false, "shop.unavailable" end
	local profile = mutableProfile(player)
	if not profile then return false, "cosmetics.profile_unavailable" end
	if not profile.OwnedCosmetics[id] then
		local pass = item.GamepassId
		if pass then
			local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass)
			if not ok or not owns or mutableProfile(player) ~= profile
				or (round and table.find(round:GetRiders(), player))
			then return false, "shop.unavailable" end
		elseif action ~= "Buy" then
			return false, "shop.unavailable"
		elseif profile.Tenge < item.Price then
			return false, "cosmetics.insufficient"
		else
			profile.Tenge -= item.Price
		end
		profile.OwnedCosmetics[id] = true
		if not pass then
			publishTenge(player, profile.Tenge)
			if analytics and item.Price > 0 then
				analytics:Purchase(player, "tenge", item.Id)
			end
		end
	end
	if action == "Equip" then
		profile.Equipped[category] = id
		player:SetAttribute("Equipped" .. category, id)
	end
	return true, if action == "Equip" then "cosmetics.equipped" else "shop.owned"
end

local function favoriteReward(player: Player): (boolean, string)
	local session = sessions[player]
	local profile = if session then session.profile else nil
	if not (session and profile) or session.closing or session.expiresAt <= os.time() or shuttingDown then
		return false, "favorite.unavailable"
	end
	if profile.FavoriteRewarded then return true, "favorite.received" end
	local round = rounds
	if round and table.find(round:GetRiders(), player) then return false, "favorite.unavailable" end
	local balance = asInteger(profile.Tenge + Config.FINISH_BONUS)
	if not balance then return false, "favorite.unavailable" end
	profile.Tenge, profile.FavoriteRewarded = balance, true
	publishTenge(player, balance)
	return true, "favorite.received"
end

function DataService:Init(services: { [string]: any })
	monetization = services.MonetizationService
	rounds = services.RoundService
	nightService = services.NightService
	analytics = services.AnalyticsService
	local allowFavorite = RateLimit.new(1)
	Remotes.Function("FavoriteReward").OnServerInvoke = function(player: Player, ...: unknown): (boolean, string)
		if not allowFavorite(player) then return false, "favorite.wait" end
		if select("#", ...) ~= 0 then return false, "favorite.unavailable" end
		return favoriteReward(player)
	end
	Remotes.Function("GetProfile").OnServerInvoke = function(player)
		local session = sessions[player]
		local profile = if session and not session.closing and not session.teleporting and session.expiresAt > os.time() and not shuttingDown then session.profile else nil
		if profile and grantDaily(profile) then publishTenge(player, profile.Tenge) end
		if profile then refreshQuests(profile) end
		return self:GetProfile(player)
	end
	local available, remote = pcall(Remotes.Function, "CosmeticAction")
	if available then
		remote.OnServerInvoke = function(player: Player, action: unknown, category: unknown, id: unknown)
			local now = os.clock()
			if cosmeticBusy[player] or now - (cosmeticLastCall[player] or -math.huge) < 0.4 then return false, "shop.purchasing" end
			cosmeticLastCall[player], cosmeticBusy[player] = now, true
			local ok, purchased, status = pcall(cosmeticAction, player, action, category, id)
			cosmeticBusy[player] = nil
			if not ok then return false, "shop.unavailable" end
			return purchased, status
		end
	end
	local settingsAvailable, settingsRemote = pcall(Remotes.Function, "UpdateSettings")
	if settingsAvailable then
		local nextUpdate: { [Player]: number } = {}
		setmetatable(nextUpdate, { __mode = "k" })
		settingsRemote.OnServerInvoke = function(player: Player, raw: unknown): boolean
			if type(raw) == "table" and (raw :: { [string]: unknown }).DispatcherSeen == true then
				local round, nights, session = rounds, nightService, sessions[player]
				if not (round and nights and session and session.profile) or session.closing or session.teleporting or shuttingDown
					or session.expiresAt <= os.time() or nights:GetNight() ~= 1 or not table.find(round:GetRiders(), player)
				then return false end
				session.profile.DispatcherSeen = true
				player:SetAttribute("ShowDispatcher", false)
				return true
			end
			local normalized = PlayerSettings.normalize(raw)
			local now = os.clock()
			if not normalized or now < (nextUpdate[player] or 0) then return false end
			nextUpdate[player] = now + 0.4
			local session = sessions[player]
			if not session or session.closing or session.teleporting or session.expiresAt <= os.time() then return false end
			local profile = session.profile
			if not profile then return false end
			profile.Settings = normalized
			return true
		end
	end
end

function DataService:Start()
	Players.PlayerRemoving:Connect(function(player)
		departed[player] = true
		local session = sessions[player]
		if session then
			closeSession(session)
		end
	end)

	game:BindToClose(function()
		shuttingDown = true
		local deadline = os.clock() + SHUTDOWN_TIMEOUT
		for _, session in sessions do
			task.spawn(closeSession, session)
		end
		while next(sessions) and os.clock() < deadline do
			task.wait()
		end
		if next(sessions) then
			warn("[DataService] Сервер закрылся не дождавшись сохранения всех профилей")
		end
	end)

	Players.PlayerAdded:Connect(openSession)
	for _, player in Players:GetPlayers() do
		openSession(player)
	end

	task.spawn(function()
		while not shuttingDown do
			task.wait(AUTOSAVE_INTERVAL)
			if not shuttingDown then
				for _, session in sessions do
					task.spawn(saveSession, session, false)
				end
			end
		end
	end)
end

return DataService
