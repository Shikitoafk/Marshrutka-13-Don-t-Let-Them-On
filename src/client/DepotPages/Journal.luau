--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Entries = require(Shared:WaitForChild("JournalEntries"))
local Nights = require(Shared:WaitForChild("Nights"))
local Strings = require(Shared:WaitForChild("Strings"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Art = require(script.Parent.JournalArt)
local Style = require(script.Parent.Style)
local StoryNotes = require(script.Parent.StoryNotes)
local UI = Style.UI

local GROUPS = { "Anomalies", "Events", "Endings", "Notes" } :: { "Anomalies" | "Events" | "Endings" | "Notes" }

local Journal = { Title = "meta.journal", Id = "Journal" }

function Journal.mount(body: Frame)
	local progress = Style.label(body, Strings.get("meta.loading"), 15, true)
	progress.Position = UDim2.fromOffset(0, UI.MinTouchSize.Y + 2)
	progress.Size = UDim2.new(1, 0, 0, 25)
	progress.TextColor3 = UI.MutedText
	local list = Style.scroll(body, UI.MinTouchSize.Y + 33)
	local tabs: { TextButton } = {}
	local selected = 1
	local found: any = nil
	local bestStars: { [string]: number } = {}
	local waiting = true

	local function render()
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then child:Destroy() end
		end
		list.CanvasPosition = Vector2.zero
		for index, button in tabs do
			button.BackgroundColor3 = if index == selected then UI.Primary else UI.Surface
			button.TextColor3 = if index == selected then UI.PrimaryText else UI.Text
		end
		if waiting or not found then
			progress.Text = Strings.get(if waiting then "meta.loading" else "meta.profile_unavailable")
			return
		end
		local group = GROUPS[selected]
		if group == "Notes" then
			local endings = found.Endings
			local hasEnding = type(endings) == "table" and (endings.Good == true or endings.Bad == true)
			local notes = StoryNotes.render(list, bestStars, hasEnding)
			progress.Text = Strings.get("journal.progress", { count = notes, total = #Nights })
			return
		end
		local ids = Entries[group]
		local known = if type(found[group]) == "table" then found[group] else {}
		local count = 0
		for index, id in ids do
			local opened = known[id] == true
			if opened then count += 1 end
			local row = Instance.new("Frame")
			row.Name = if opened then id else `Locked{index}`
			row.Size = UDim2.new(1, -9, 0, if opened then 94 else 58)
			row.LayoutOrder = index
			Style.surface(row, UI.Surface)
			row.Parent = list
			local art = Instance.new("Frame")
			art.Position = UDim2.fromOffset(8, 7)
			local edge = if opened then 64 else 44
			art.Size = UDim2.fromOffset(edge, edge)
			Style.surface(art, UI.Background)
			art.Parent = row
			Art.draw(art, if opened then id else nil, if opened then UI.Primary else UI.MutedText)

			local prefix = if group == "Anomalies" then "anomaly" else `journal.{group}`
			local title = Style.label(row, Strings.get(if opened then `{prefix}.{id}.name` else "journal.locked"), 16, true)
			title.Position = UDim2.fromOffset(edge + 18, 5)
			title.Size = UDim2.new(1, -(edge + 26), 0, if opened then 26 else 46)
			if opened then
				local description = Style.label(row, Strings.get(`{prefix}.{id}.hint`), 14)
				description.Position = UDim2.fromOffset(edge + 18, 30)
				description.Size = UDim2.new(1, -(edge + 26), 0, 57)
				description.TextColor3 = UI.MutedText
				description.TextYAlignment = Enum.TextYAlignment.Top
			end
		end
		progress.Text = Strings.get("journal.progress", { count = count, total = #ids })
	end

	for index, group in GROUPS do
		local button = Style.button(body, Strings.get(`journal.tab.{group}`))
		button.Name = group
		button.Position = UDim2.new((index - 1) / #GROUPS, 0, 0, 0)
		button.Size = UDim2.new(1 / #GROUPS, -5, 0, UI.MinTouchSize.Y)
		button.Activated:Connect(function()
			selected = index
			render()
		end)
		table.insert(tabs, button)
	end
	render()
	task.spawn(function()
		local ok, profile = pcall(function() return Remotes.Function("GetProfile"):InvokeServer() end)
		if not body.Parent then return end
		waiting = false
		if ok and type(profile) == "table" then
			found = profile.Journal or {}
			if type(profile.BestStars) == "table" then bestStars = profile.BestStars end
		end
		render()
	end)
end

return Journal
