--!strict
-- Серверные события прогресса. В Studio видны в Output, в опубликованной игре — в Creator Hub.

local RobloxAnalytics = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Nights = require(Shared:WaitForChild("Nights"))

local AnalyticsService = {}
local STUDIO = RunService:IsStudio()
local LAST_STOP = #Config.STOP_NAMES
local MEASURED_STOP = 4
local FIELD_1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local FIELD_2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name
local TAKEN_REASONS: { [string]: boolean } = {
	breakdown = true,
	flashlight_standing = true,
	moved_in_blackout = true,
	shadow = true,
}

type FunnelSession = { id: string, step: number }
type NightSession = { id: string, step: number, night: number }
type Fields = { [string]: string }

local depot: { [Player]: FunnelSession } = {}
local runningNights: { [Player]: NightSession } = {}
local finishedNights: { [Player]: NightSession } = {}
local round: { GetRiders: (any) -> { Player } }? = nil
local route: { StopChanged: RBXScriptSignal }? = nil
local nights: { GetNight: (any) -> number }? = nil
local warned = false

local function dispatched(ok: boolean)
	if not ok and not warned then
		warned = true
		warn("[AnalyticsService] Не удалось отправить событие Roblox")
	end
end

local function funnel(player: Player, name: string, id: string, step: number, label: string, fields: Fields?)
	if player.Parent ~= Players then return end
	if STUDIO then
		print("[AnalyticsService]", name, step, label, if fields then fields[FIELD_1] else "")
	elseif game.GameId ~= 0 then
		local ok = pcall(RobloxAnalytics.LogFunnelStepEvent, RobloxAnalytics, player, name, id, step, label, fields)
		dispatched(ok)
	end
end

local function custom(player: Player, event: string, fields: Fields?)
	if player.Parent ~= Players then return end
	if STUDIO then
		print("[AnalyticsService]", event, if fields then fields[FIELD_1] else "", if fields then fields[FIELD_2] or "" else "")
	elseif game.GameId ~= 0 then
		local ok = pcall(RobloxAnalytics.LogCustomEvent, RobloxAnalytics, player, event, 1, fields)
		dispatched(ok)
	end
end

local function nightFields(night: number): Fields
	return { [FIELD_1] = tostring(night) }
end

function AnalyticsService:EnterDepot(player: Player)
	runningNights[player] = nil
	if depot[player] or player.Parent ~= Players then return end
	local id = HttpService:GenerateGUID(false)
	depot[player] = { id = id, step = 1 }
	funnel(player, "DepotToNight", id, 1, "Entered depot")
end

function AnalyticsService:Ready(player: Player)
	local session = depot[player]
	if not session or session.step ~= 1 then return end
	session.step = 2
	funnel(player, "DepotToNight", session.id, 2, "Pressed ready")
end

local function startNight(player: Player, night: number)
	local lobby = depot[player]
	local previous = finishedNights[player]
	depot[player], finishedNights[player] = nil, nil
	if lobby and lobby.step == 2 then
		funnel(player, "DepotToNight", lobby.id, 3, "Started night")
	end
	if previous and night == previous.night + 1 then
		funnel(player, "NightProgress", previous.id, 4, "Started next night", nightFields(previous.night))
	end
	local id = HttpService:GenerateGUID(false)
	runningNights[player] = { id = id, step = 1, night = night }
	-- Roblox сегментирует воронку по полям первого шага. Ночь известна только на старте.
	funnel(player, "NightProgress", id, 1, "Started night", nightFields(night))
end

function AnalyticsService:Taken(player: Player, reason: string)
	local session = runningNights[player]
	local fields: Fields = { [FIELD_1] = if TAKEN_REASONS[reason] then reason else "other" }
	if session then fields[FIELD_2] = tostring(session.night) end
	custom(player, "PlayerTaken", fields)
end

function AnalyticsService:GrandmaEjected(player: Player)
	local session = runningNights[player]
	custom(player, "GrandmaEjected", if session then nightFields(session.night) else nil)
end

function AnalyticsService:Purchase(player: Player, source: "developer_product" | "game_pass" | "tenge", sku: string)
	local fields: Fields = { [FIELD_1] = source, [FIELD_2] = sku }
	custom(player, "Purchase", fields)
end

function AnalyticsService:Init(services: { [string]: any })
	round = services.RoundService
	route = services.RouteService
	nights = services.NightService
end

function AnalyticsService:Start()
	Players.PlayerRemoving:Connect(function(player)
		depot[player], runningNights[player], finishedNights[player] = nil, nil, nil
	end)
	local roundService, routeService, nightService = round, route, nights
	if not (roundService and routeService and nightService) then return end
	routeService.StopChanged:Connect(function(index: number, _name: string, phase: string)
		if index == 1 and phase == "Approaching" then
			local night = nightService:GetNight()
			for _, player in roundService:GetRiders() do
				startNight(player, night)
			end
		elseif (index == MEASURED_STOP and (phase == "AtStop" or phase == "Departed"))
			or (index == LAST_STOP and phase == "AtStop")
		then
			for _, player in roundService:GetRiders() do
				local session = runningNights[player]
				if not session then continue end
				if index == MEASURED_STOP and session.step == 1 then
					session.step = 2
					funnel(player, "NightProgress", session.id, 2, "Reached stop 4", nightFields(session.night))
				elseif index == LAST_STOP and session.step == 2 then
					session.step = 3
					if session.night < #Nights then finishedNights[player] = session end
					funnel(player, "NightProgress", session.id, 3, "Reached terminus", nightFields(session.night))
				end
			end
		end
	end)
end

return AnalyticsService
