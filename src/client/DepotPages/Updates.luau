--!strict

local AvatarEditorService = game:GetService("AvatarEditorService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Strings = require(Shared:WaitForChild("Strings"))
local Style = require(script.Parent.Style)
local UI = Style.UI

local favoritePending = false
local entries = { "progress", "winter", "nights" }
local Updates = { Id = "Updates", Title = "meta.updates", Count = #entries }

local function favoriteRow(list: ScrollingFrame)
	local row = Instance.new("Frame")
	row.Name = "FavoriteReward"
	row.LayoutOrder = 0
	row.Size = UDim2.new(1, -9, 0, 91)
	Style.surface(row, UI.Surface)
	row.Parent = list
	local heading = Style.label(row, Strings.get("favorite.title", { amount = Config.FINISH_BONUS }), 16, true)
	heading.Position = UDim2.fromScale(0.035, 0.06)
	heading.Size = UDim2.fromScale(0.93, 0.33)
	local status = Style.label(row, Strings.get("favorite.unavailable"), 14)
	status.Position = UDim2.fromScale(0.035, 0.43)
	status.Size = UDim2.fromScale(0.93, 0.48)
	status.TextColor3 = UI.MutedText
	local prompt = Style.button(row, Strings.get("favorite.add"))
	prompt.Name = "AddFavorite"
	prompt.Position = UDim2.new(0, 10, 0, 83)
	prompt.Size = UDim2.new(1, -20, 0, UI.MinTouchSize.Y)
	prompt.BackgroundColor3, prompt.TextColor3 = UI.Primary, UI.PrimaryText
	prompt.Visible = false

	local function received()
		status.Text, status.TextColor3 = Strings.get("favorite.received"), UI.Success
		prompt.Visible = false
		row.Size = UDim2.new(1, -9, 0, 91)
	end

	task.spawn(function()
		local ok, profile = pcall(function() return Remotes.Function("GetProfile"):InvokeServer() end)
		if not row.Parent or not ok or type(profile) ~= "table" then return end
		if profile.FavoriteRewarded == true then
			received()
			return
		end
		if game.PlaceId == 0 then return end
		status.Text = Strings.get("favorite.instructions")
		row.Size = UDim2.new(1, -9, 0, 142)
		heading.Position, heading.Size = UDim2.fromOffset(10, 4), UDim2.new(1, -20, 0, 31)
		status.Position, status.Size = UDim2.fromOffset(10, 36), UDim2.new(1, -20, 0, 44)
		prompt.Visible = true
	end)

	prompt.Activated:Connect(function()
		if favoritePending then return end
		favoritePending, prompt.Interactable = true, false
		local completed = AvatarEditorService.PromptSetFavoriteCompleted:Once(function(result)
			if result == Enum.AvatarPromptResult.Success then
				local called, awarded, statusKey = pcall(function()
					return Remotes.Function("FavoriteReward"):InvokeServer()
				end)
				if row.Parent then
					if called and awarded == true then received()
					else status.Text = Strings.get(if called and statusKey == "favorite.wait" then "favorite.wait" else "favorite.unavailable") end
				end
			elseif row.Parent and result == Enum.AvatarPromptResult.Failed then
				status.Text = Strings.get("favorite.unavailable")
			end
			favoritePending = false
			if row.Parent then prompt.Interactable = true end
		end)
		local shown = pcall(AvatarEditorService.PromptSetFavorite, AvatarEditorService, game.PlaceId, Enum.AvatarItemType.Asset, true)
		if not shown then
			completed:Disconnect()
			favoritePending, prompt.Interactable = false, true
			status.Text = Strings.get("favorite.unavailable")
		end
	end)
end

function Updates.mount(body: Frame)
	local list = Style.scroll(body, 0)
	for index, id in entries do
		local row = Instance.new("Frame")
		row.Name = id
		row.LayoutOrder = index
		row.Size = UDim2.new(1, -9, 0, 100)
		Style.surface(row, UI.Surface)
		row.Parent = list
		local title = Style.label(row, Strings.get(`updates.{id}.title`), 17, true)
		title.Position = UDim2.fromScale(0.035, 0.06)
		title.Size = UDim2.fromScale(0.93, 0.29)
		title.TextColor3 = UI.Primary
		local detail = Style.label(row, Strings.get(`updates.{id}.body`), 14)
		detail.Position = UDim2.fromScale(0.035, 0.38)
		detail.Size = UDim2.fromScale(0.93, 0.56)
		detail.TextColor3 = UI.MutedText
		detail.TextYAlignment = Enum.TextYAlignment.Top
	end
	favoriteRow(list)
end

return Updates
