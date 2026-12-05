--!strict

local Config = require(script.Parent.Config)
local DailyRewards = require(script.Parent.DailyRewards)

export type Period = "Day" | "Week"
export type Metric = "Wins" | "Caught" | "FullRoute"
export type Goal = { Metric: Metric, Target: number, Reward: number }

local function goal(metric: Metric, target: number): Goal
	return table.freeze({ Metric = metric, Target = target, Reward = target * Config.FARE_PER_PASSENGER })
end

local goals = table.freeze({
	Day = table.freeze({ goal("Wins", 2), goal("Caught", 3), goal("FullRoute", 1) }),
	Week = table.freeze({ goal("Wins", 7), goal("Caught", 10), goal("FullRoute", 3) }),
})

local periods: { Period } = { "Day", "Week" }
local Quests = { Goals = goals, Periods = table.freeze(periods), FullStopMask = 2 ^ #Config.STOP_NAMES - 1 }

function Quests.periodsAt(timestamp: number): { Day: number, Week: number }
	local day = DailyRewards.dayAt(timestamp)
	-- 1 января 1970 был четверг, неделя начинается в понедельник UTC.
	return { Day = day, Week = math.floor((day + 3) / 7) }
end

return Quests
