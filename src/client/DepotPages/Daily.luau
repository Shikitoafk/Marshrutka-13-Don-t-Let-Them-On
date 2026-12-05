--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Schedule = require(Shared:WaitForChild("DailyRewards"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))
local Style = require(script.Parent.Style)
local UI = Style.UI

local Daily = { Title = "meta.daily", Id = "Daily" }

function Daily.mount(body: Frame)
	local status = Style.label(body, Strings.get("meta.loading"), 15, true)
	status.Size = UDim2.new(1, 0, 0, 28)
	local list = Style.scroll(body, 32)
	task.spawn(function()
		local ok, profile = pcall(function() return Remotes.Function("GetProfile"):InvokeServer() end)
		if not body.Parent then return end
		local data = if ok and type(profile) == "table" then profile.Daily else nil
		if type(data) ~= "table" then
			status.Text = Strings.get("meta.profile_unavailable")
			return
		end
		status.Text = Strings.get("daily.today", { amount = data.Amount, step = data.Step })
		status.TextColor3 = UI.Success
		for step, amount in Schedule.Amounts do
			local row = Instance.new("Frame")
			row.Name = `Day{step}`
			row.Size = UDim2.new(1, -9, 0, UI.MinTouchSize.Y)
			row.LayoutOrder = step
			Style.surface(row, UI.Surface)
			row.Parent = list
			local left = Style.label(row, Strings.get("daily.day", { day = step, amount = amount }), 17, true)
			left.Position = UDim2.fromScale(0.03, 0)
			left.Size = UDim2.fromScale(0.55, 1)
			local key = if step < data.Step then "daily.received" elseif step == data.Step then "daily.current" else "daily.upcoming"
			local right = Style.label(row, Strings.get(key), 14)
			right.Position = UDim2.fromScale(0.58, 0)
			right.Size = UDim2.fromScale(0.39, 1)
			right.TextXAlignment = Enum.TextXAlignment.Right
			right.TextColor3 = if step <= data.Step then UI.Success else UI.MutedText
		end
		local note = Style.label(list, Strings.get("daily.reset"), 14)
		note.LayoutOrder = #Schedule.Amounts + 1
		note.TextColor3 = UI.MutedText
		note.Size = UDim2.new(1, -9, 0, 50)
	end)
end

return Daily
