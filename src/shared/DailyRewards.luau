--!strict

local Config = require(script.Parent.Config)

local DAY_SECONDS = 24 * 60 * 60
local rewards: { number } = {}
for day = 1, 7 do
	rewards[day] = day * Config.FARE_PER_PASSENGER
end

local DailyRewards = { Amounts = table.freeze(rewards) }

function DailyRewards.dayAt(timestamp: number): number
	return math.floor(timestamp / DAY_SECONDS)
end

function DailyRewards.nextStep(lastDay: number, step: number, today: number): number?
	if today <= lastDay then return nil end
	return if today == lastDay + 1 then (step % #rewards) + 1 else 1
end

return DailyRewards
