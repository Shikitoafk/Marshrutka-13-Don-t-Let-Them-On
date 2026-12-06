--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Quests = require(Shared:WaitForChild("Quests"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))
local Style = require(script.Parent.Style)
local UI = Style.UI

local Page = { Id = "Quests", Title = "meta.quests" }

function Page.mount(body: Frame)
	local status = Style.label(body, Strings.get("meta.loading"), 14)
	status.Position = UDim2.fromOffset(0, UI.MinTouchSize.Y + 2)
	status.Size = UDim2.new(1, 0, 0, 27)
	status.TextColor3 = UI.MutedText
	local list = Style.scroll(body, UI.MinTouchSize.Y + 34)
	local selected: Quests.Period = "Day"
	local buttons: { [Quests.Period]: TextButton } = {}
	local book: any = nil
	local loading = true

	local function render()
		for _, item in list:GetChildren() do
			if item:IsA("Frame") then item:Destroy() end
		end
		list.CanvasPosition = Vector2.zero
		for period, button in buttons do
			button.BackgroundColor3 = if selected == period then UI.Primary else UI.Surface
			button.TextColor3 = if selected == period then UI.PrimaryText else UI.Text
		end
		if not book then
			status.Text = Strings.get(if loading then "meta.loading" else "meta.profile_unavailable")
			return
		end
		status.Text = Strings.get(`quests.reset.{selected}`)
		local counts = book[selected].Counts
		for index, goal in Quests.Goals[selected] do
			local count = math.clamp(counts[goal.Metric] or 0, 0, goal.Target)
			local row = Instance.new("Frame")
			row.Name = goal.Metric
			row.LayoutOrder = index
			row.Size = UDim2.new(1, -9, 0, 76)
			Style.surface(row, UI.Surface)
			row.Parent = list
			local name = Style.label(row, Strings.get(`quests.goal.{goal.Metric}`, { count = goal.Target }), 16, true)
			name.Position = UDim2.fromScale(0.035, 0.07)
			name.Size = UDim2.fromScale(0.93, 0.48)
			local progress = Style.label(row, Strings.get("quests.progress", { count = count, total = goal.Target }), 14, true)
			progress.Position = UDim2.fromScale(0.035, 0.58)
			progress.Size = UDim2.fromScale(0.25, 0.35)
			local award = Style.label(row, Strings.get(if count == goal.Target then "quests.paid" else "quests.reward", { amount = goal.Reward }), 14)
			award.Position = UDim2.fromScale(0.32, 0.58)
			award.Size = UDim2.fromScale(0.645, 0.35)
			award.TextColor3 = if count == goal.Target then UI.Success else UI.Primary
			award.TextXAlignment = Enum.TextXAlignment.Right
		end
	end

	for index, period: Quests.Period in Quests.Periods do
		local button = Style.button(body, Strings.get(`quests.tab.{period}`))
		button.Name = period
		button.Position = UDim2.fromScale((index - 1) / 2, 0)
		button.Size = UDim2.new(0.5, -5, 0, UI.MinTouchSize.Y)
		button.Activated:Connect(function()
			selected = period
			render()
		end)
		buttons[period] = button
	end
	render()
	task.spawn(function()
		local ok, profile = pcall(function() return Remotes.Function("GetProfile"):InvokeServer() end)
		if not body.Parent then return end
		loading = false
		book = if ok and type(profile) == "table" then profile.Quests else nil
		render()
	end)
end

return Page
